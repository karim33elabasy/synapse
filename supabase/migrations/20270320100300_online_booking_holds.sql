-- Spec 024 phase 3 (FR-034a, decision 6): a website request may hold a place.
--
-- * A hold is an appointment in status `requested` (allowed by 20270320100100, main session) with
--   `hold_counts` (capacity | online_share | outside: how it counts, copied from `online_hold_counts` when the hold is
--   made) and `hold_expires_at` (made + `online_hold_expire_min`). Both are synced (sync-config + local schema).
--   The public booking flow (phase 13, `site_book`) makes holds; this migration settles them.
-- * `site_request_confirm(appointment)`: the hold becomes a normal booking (status booked). `site_request_decline
--   (appointment, reason)`: the place is freed (status cancelled, cancel_reason_code request_declined); the person stays
--   a lead. Both need appointments.manage and close the request's `web_request` task.
-- * The desk's offline path: when a `web_request` task whose data names a held appointment is closed as `booked` or
--   `declined` (the existing task write), a trigger settles the hold the same way.
-- * `site_holds_expire()` every 5 minutes (pg_cron `site-holds-expire`): an unconfirmed hold past its time is
--   cancelled (cancel_reason_code request_expired), never deleted; its task stays open as «الطلب انتهى: كلّمه تاني».
-- * Every confirm, decline and expiry writes audit_log (web_request_confirmed / _declined / _expired).
-- Non-destructive.

alter table public.appointments
  add column if not exists hold_counts text
    check (hold_counts is null or hold_counts in ('capacity', 'online_share', 'outside')),
  add column if not exists hold_expires_at timestamptz;

create index if not exists appointments_hold_expires_idx
  on public.appointments (hold_expires_at) where hold_expires_at is not null;

-- One place to settle a hold. p_outcome: booked | declined | expired. Returns false when it is not a live hold.
create or replace function public._site_hold_settle(p_appt uuid, p_outcome text, p_member uuid, p_reason text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  a record;
  v_reason text := left(nullif(btrim(coalesce(p_reason, '')), ''), 200);
begin
  select x.id, x.org_id, x.status into a from public.appointments x where x.id = p_appt for update;
  if a.id is null or a.status <> 'requested' then
    return false;
  end if;

  if p_outcome = 'booked' then
    update public.appointments
       set status = 'booked', hold_expires_at = null, updated_at = now(), updated_by = coalesce(p_member, updated_by)
     where id = a.id;
  elsif p_outcome in ('declined', 'expired') then
    update public.appointments
       set status = 'cancelled', hold_expires_at = null,
           cancel_reason_code = case p_outcome when 'declined' then 'request_declined' else 'request_expired' end,
           cancel_reason_text = v_reason, updated_at = now(), updated_by = coalesce(p_member, updated_by)
     where id = a.id;
  else
    raise exception using errcode = 'P0001', message = 'invalid_value';
  end if;

  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
  values (a.org_id, p_member, 'appointments', a.id, case p_outcome when 'booked' then 'web_request_confirmed' else 'web_request_' || p_outcome end,
          jsonb_build_object('before', 'requested',
                             'after', case p_outcome when 'booked' then 'booked' else 'cancelled' end,
                             'reason', v_reason),
          p_member, p_member);

  -- The request's task: closed as booked / declined; kept open as a call-back when the hold expired.
  if p_outcome = 'expired' then
    update public.flow_tasks t
       set data = coalesce(t.data, '{}'::jsonb) || '{"hold": "expired"}'::jsonb,
           title_ar = 'الطلب انتهى: كلّمه تاني', title_en = 'Request expired: call back', updated_at = now()
     where t.org_id = a.org_id and t.kind = 'web_request' and t.status = 'open'
       and t.data ->> 'appointment_id' = a.id::text;
  else
    update public.flow_tasks t
       set status = 'done', outcome = case p_outcome when 'booked' then 'booked' else 'declined' end,
           outcome_note = coalesce(v_reason, t.outcome_note), done_by = p_member, done_at = now(),
           data = coalesce(t.data, '{}'::jsonb) || jsonb_build_object('hold', p_outcome),
           updated_at = now(), updated_by = p_member
     where t.org_id = a.org_id and t.kind = 'web_request' and t.status = 'open'
       and t.data ->> 'appointment_id' = a.id::text;
  end if;
  return true;
end;
$$;
revoke all on function public._site_hold_settle(uuid, text, uuid, text) from public, anon, authenticated;

create or replace function public.site_request_confirm(p_appointment uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org uuid;
begin
  select a.org_id into v_org from public.appointments a where a.id = p_appointment;
  if v_org is null or public.my_member_id(v_org) is null or not public.has_permission(v_org, 'appointments.manage') then
    raise exception using errcode = 'P0001', message = 'not_allowed';
  end if;
  perform public._licence_assert_write(v_org, now());
  if not public._site_hold_settle(p_appointment, 'booked', public.my_member_id(v_org), null) then
    raise exception using errcode = 'P0001', message = 'not_held';
  end if;
  return jsonb_build_object('ok', true);
end;
$$;
revoke all on function public.site_request_confirm(uuid) from public, anon;
grant execute on function public.site_request_confirm(uuid) to authenticated;

create or replace function public.site_request_decline(p_appointment uuid, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org uuid;
begin
  select a.org_id into v_org from public.appointments a where a.id = p_appointment;
  if v_org is null or public.my_member_id(v_org) is null or not public.has_permission(v_org, 'appointments.manage') then
    raise exception using errcode = 'P0001', message = 'not_allowed';
  end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 3 then
    raise exception using errcode = 'P0001', message = 'reason_required';
  end if;
  perform public._licence_assert_write(v_org, now());
  if not public._site_hold_settle(p_appointment, 'declined', public.my_member_id(v_org), p_reason) then
    raise exception using errcode = 'P0001', message = 'not_held';
  end if;
  return jsonb_build_object('ok', true);
end;
$$;
revoke all on function public.site_request_decline(uuid, text) from public, anon;
grant execute on function public.site_request_decline(uuid, text) to authenticated;

-- The desk closes the task (offline, through the normal task write): settle the hold it names.
create or replace function public._web_request_task_settle()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.kind = 'web_request' and new.status = 'done' and old.status is distinct from 'done'
     and new.outcome in ('booked', 'declined') and (new.data ->> 'appointment_id') is not null then
    perform public._site_hold_settle((new.data ->> 'appointment_id')::uuid, new.outcome, new.done_by,
                                     new.outcome_note);
  end if;
  return null;
end;
$$;
revoke all on function public._web_request_task_settle() from public, anon, authenticated;

create or replace trigger flow_tasks_web_request_settle
  after update of status on public.flow_tasks
  for each row
  when (new.kind = 'web_request' and new.status = 'done')
  execute function public._web_request_task_settle();

-- Expiry: unconfirmed holds past their time free their place (a state change, never a delete).
create or replace function public.site_holds_expire()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_n integer := 0;
  r record;
begin
  for r in
    select a.id from public.appointments a
     where a.status = 'requested' and a.hold_expires_at is not null and a.hold_expires_at <= now()
       and a.deleted_at is null
     order by a.hold_expires_at
     limit 500
     for update skip locked
  loop
    if public._site_hold_settle(r.id, 'expired', null, null) then
      v_n := v_n + 1;
    end if;
  end loop;
  return v_n;
end;
$$;
revoke all on function public.site_holds_expire() from public, anon, authenticated;

select cron.schedule('site-holds-expire', '*/5 * * * *', 'select public.site_holds_expire()')
where exists (select 1 from pg_extension where extname = 'pg_cron')
  and not exists (select 1 from cron.job where jobname = 'site-holds-expire');
