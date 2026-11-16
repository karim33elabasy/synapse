-- Slice 007 review (Opus): expire_approvals uses the clinic-local date (null timezone falls back to
-- UTC, day-change hour defaults to 4 like the client), and one bad row no longer stops the sweep.

create or replace function public.expire_approvals()
returns integer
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
        else a.expires_on < public._clinic_date(a.org_id, now())
      end
    for update of a skip locked
  loop
    begin
      update public.approvals set status = 'expired', updated_at = now() where id = r.id;
      insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
      values (r.org_id, r.requested_by, 'approvals', r.id, 'approval_expired', '{}'::jsonb, r.requested_by, r.requested_by);
      v_n := v_n + 1;
    exception when others then
      raise warning 'expire_approvals: % skipped: %', r.id, sqlerrm;
    end;
  end loop;
  return v_n;
end;
$$;
