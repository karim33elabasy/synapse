-- Expire pending approvals (specs/007 T047). Runs every 15 minutes from pg_cron.
-- Deadline: end of the clinic's working day (day_change_hour, clinic timezone), or N hours after the request
-- when the policy says expiry = after_hours.

create or replace function public.expire_approvals()
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_n int := 0;
  r record;
begin
  for r in
    select a.id, a.org_id, a.requested_by
    from public.approvals a
    join public.organizations o on o.id = a.org_id
    where a.status = 'pending'
      and a.deleted_at is null
      and case
        when coalesce(o.settings -> 'approval' ->> 'expiry', 'day_change') = 'after_hours'
          then a.created_at + make_interval(hours => coalesce((o.settings -> 'approval' ->> 'expiry_hours')::int, 24)) <= now()
        else a.expires_on
             < ((now() at time zone o.timezone)
                - make_interval(hours => coalesce((o.settings -> 'cash' ->> 'day_change_hour')::int, 0)))::date
      end
    for update of a skip locked
  loop
    update public.approvals set status = 'expired', updated_at = now() where id = r.id;
    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
    values (r.org_id, r.requested_by, 'approvals', r.id, 'approval_expired', '{}'::jsonb, r.requested_by, r.requested_by);
    v_n := v_n + 1;
  end loop;
  return v_n;
end;
$$;

revoke all on function public.expire_approvals() from public, anon, authenticated;

create extension if not exists pg_cron;

select cron.schedule('expire-approvals', '*/15 * * * *', 'select public.expire_approvals()');
