-- Spec 024 (T055, FR-034a, Clarification 4): `requested` is a first-class appointment state. ONE rule, server and app:
--
-- * A website request (status `requested`) whose `hold_counts` is `capacity` (the default) takes a real place for
--   everyone: free times, capacity, conflicts, the doctor's day maximum and the period maximum count it
--   (`_appt_takes_place`). `online_share` holds count only against the online share (the public booking flow,
--   phase 13) and `outside` holds against nothing, so neither takes a place here.
-- * It is NOT a booking (`_appt_is_booking`): never called, queued, reminded or confirmed as a booking; not counted
--   in attendance, no-shows, follow-ups, growth, AI rules, ads results or reports; it cannot arrive (no ticket, no
--   status change) until reception confirms it; it does not make a lead a patient. A request that was declined or
--   expired (cancelled with request_declined / request_expired) was never a booking either.
-- * Only `_site_hold_settle` (confirm / decline / expiry) moves a row out of `requested`; confirming it makes the
--   person a patient, counts it as an ad booking and records `appointment_booked` (so care / reminder flows start).
--
-- Live functions are patched by exact anchors on their current definitions (each anchor must be found the stated
-- number of times; a pair whose new text is already there is skipped, so the file can run again). Non-destructive:
-- nothing is removed, in this file or in any patched body.

-- 1. The rule, once ------------------------------------------------------------------------------------------------
create or replace function public._appt_takes_place(p_status text, p_hold_counts text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p_status not in ('cancelled', 'no_show')
     and (p_status <> 'requested' or coalesce(p_hold_counts, 'capacity') = 'capacity')
$$;
comment on function public._appt_takes_place(text, text) is
  'specs/024 FR-034a: the row takes a place (capacity, free times, conflicts, day and period maximum).';

create or replace function public._appt_is_booking(p_status text, p_cancel_reason text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p_status <> 'requested'
     and coalesce(p_cancel_reason, '') not in ('request_declined', 'request_expired')
$$;
comment on function public._appt_is_booking(text, text) is
  'specs/024 FR-034a: the row is or was a booking (not a waiting, declined or expired website request).';

-- 2. Anchor patches ---------------------------------------------------------------------------------------------------
-- p_pairs: array of array[old, new, times]; every old must be found exactly `times` times.
create or replace function pg_temp.requested_patch(p_fn regprocedure, p_pairs text[][])
returns void
language plpgsql
as $f$
declare
  v_def text := pg_get_functiondef(p_fn);
  v_n int;
  i int;
begin
  for i in 1 .. array_length(p_pairs, 1) loop
    if position(p_pairs[i][2] in v_def) > 0 then
      continue;
    end if;
    v_n := (length(v_def) - length(replace(v_def, p_pairs[i][1], ''))) / length(p_pairs[i][1]);
    if v_n <> p_pairs[i][3]::int then
      raise exception '% anchor % found % times, expected % (requested status)', p_fn, i, v_n, p_pairs[i][3];
    end if;
    v_def := replace(v_def, p_pairs[i][1], p_pairs[i][2]);
  end loop;
  execute v_def;
end;
$f$;

-- 2a. Places: a capacity hold counts, other holds do not.
select pg_temp.requested_patch('public._booking_conflicts_found(uuid,uuid,uuid,date)'::regprocedure, array[
  array[$a$and a.deleted_at is null and a.status not in ('cancelled', 'no_show')$a$,
        $a$and a.deleted_at is null and public._appt_takes_place(a.status, a.hold_counts)$a$, '1']]);

select pg_temp.requested_patch('public._appointment_doctor_day_guard()'::regprocedure, array[
  array[$a$  if v_s.status = 'limited' then$a$,
        $a$  if v_s.status = 'limited' and public._appt_takes_place(new.status, new.hold_counts) then$a$, '1'],
  array[$a$      and a.status not in ('cancelled', 'no_show');$a$,
        $a$      and public._appt_takes_place(a.status, a.hold_counts);$a$, '1']]);

-- A held place is live: its doctor changes like a booking's (in place only through covered_for).
select pg_temp.requested_patch('public._covered_for_guard(text,uuid,jsonb)'::regprocedure, array[
  array[$a$(v_old ->> 'status') in ('booked', 'confirmed');$a$,
        $a$(v_old ->> 'status') in ('requested', 'booked', 'confirmed');$a$, '1']]);

-- 2b. Not a visit until confirmed: no ticket, no status change but through the settle.
select pg_temp.requested_patch('public._ticket_arrival_guard()'::regprocedure, array[
  array[$a$  if v_a.id is null or v_a.status not in ('booked', 'confirmed') or v_a.kind = 'urgent' then$a$,
        $a$  if v_a.status = 'requested' then
    raise exception 'request_not_confirmed' using errcode = 'P0001';
  end if;
  if v_a.id is null or v_a.status not in ('booked', 'confirmed') or v_a.kind = 'urgent' then$a$, '1']]);

select pg_temp.requested_patch('public._appointment_arrival_guard()'::regprocedure, array[
  array[$a$begin
  if old.status in ('booked', 'confirmed') and new.status in ('arrived', 'in_room')$a$,
        $a$begin
  -- specs/024 FR-034a: a website request leaves `requested` only through _site_hold_settle (confirm, decline,
  -- expiry), and nothing goes back to it.
  if (old.status = 'requested' or new.status = 'requested') and new.status is distinct from old.status
     and coalesce(current_setting('synapse.hold_settle', true), '') <> 'on' then
    raise exception 'request_not_confirmed' using errcode = 'P0001';
  end if;
  if old.status in ('booked', 'confirmed') and new.status in ('arrived', 'in_room')$a$, '1']]);

select pg_temp.requested_patch('public._site_hold_settle(uuid,text,uuid,text)'::regprocedure, array[
  array[$a$  if p_outcome = 'booked' then
    update public.appointments$a$,
        $a$  perform set_config('synapse.hold_settle', 'on', true);
  if p_outcome = 'booked' then
    update public.appointments$a$, '1'],
  array[$a$       set status = 'booked', hold_expires_at = null, updated_at = now(), updated_by = coalesce(p_member, updated_by)
     where id = a.id;$a$,
        $a$       set status = 'booked', hold_expires_at = null, updated_at = now(), updated_by = coalesce(p_member, updated_by)
     where id = a.id;
    -- Now it is a booking: the flows that start at a booking (reminders, care) see it.
    insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, branch_id, actor_member_id, data,
                               created_by, updated_by)
    select gen_random_uuid(), x.org_id, x.contact_id, 'appointment_booked', now(), x.branch_id, p_member,
           jsonb_build_object('appointment_id', x.id, 'doctor_id', x.doctor_id, 'from_request', true),
           p_member, p_member
      from public.appointments x where x.id = a.id and x.contact_id is not null;$a$, '1'],
  array[$a$    raise exception using errcode = 'P0001', message = 'invalid_value';
  end if;
$a$,
        $a$    raise exception using errcode = 'P0001', message = 'invalid_value';
  end if;
  perform set_config('synapse.hold_settle', 'off', true);
$a$, '1']]);

-- 2c. A request does not make a lead a patient, nor count as an ad booking, until it is confirmed.
select pg_temp.requested_patch('public._grow_lead_to_patient()'::regprocedure, array[
  array[$a$  if new.contact_id is null then return null; end if;$a$,
        $a$  if new.contact_id is null then return null; end if;
  if tg_table_name = 'appointments' then
    if new.status = 'requested' then
      return null;
    end if;
  end if;$a$, '1']]);

select pg_temp.requested_patch('public._ads_appointments_booked()'::regprocedure, array[
  array[$a$begin
  begin
    perform public._ads_outcome_make$a$,
        $a$begin
  if new.status = 'requested' then
    return null;
  end if;
  begin
    perform public._ads_outcome_make$a$, '1']]);

create or replace trigger appointments_grow_lead_confirmed
  after update of status on public.appointments
  for each row
  when (old.status = 'requested' and new.status = 'booked')
  execute function public._grow_lead_to_patient();

create or replace trigger appointments_ads_booked_confirmed
  after update of status on public.appointments
  for each row
  when (old.status = 'requested' and new.status = 'booked' and new.contact_id is not null)
  execute function public._ads_appointments_booked();

select pg_temp.requested_patch('public._ads_outcome_make(uuid,uuid,text,uuid,timestamptz,bigint,text,uuid)'::regprocedure, array[
  array[$a$a.contact_id = p_contact and a.id <> p_source_id$a$,
        $a$a.contact_id = p_contact and a.id <> p_source_id
                    and public._appt_is_booking(a.status, a.cancel_reason_code)$a$, '1']]);

-- 2d. Engine, temperature and AI: a request is not "booked".
select pg_temp.requested_patch('public._temperature_join(uuid,uuid,text)'::regprocedure, array[
  array[$a$a.status not in ('cancelled', 'no_show'))$a$,
        $a$a.status not in ('cancelled', 'no_show', 'requested'))$a$, '1']]);

select pg_temp.requested_patch('public.engine_condition(uuid,jsonb,jsonb)'::regprocedure, array[
  array[$a$a.created_at > v_since and a.status <> 'cancelled' and a.deleted_at is null)$a$,
        $a$a.created_at > v_since and a.status not in ('cancelled', 'requested') and a.deleted_at is null)$a$, '1']]);

select pg_temp.requested_patch('public._engine_computed_tag(uuid,text)'::regprocedure, array[
  array[$a$a.status not in ('cancelled', 'no_show')$a$,
        $a$a.status not in ('cancelled', 'no_show', 'requested')$a$, '1']]);

-- _ai_excluded already lists only booked / confirmed / arrived / in_room: a request is not "booked" there.

-- 2e. Growth, attribution and ads results.
select pg_temp.requested_patch('public._growth_suggestions(uuid,timestamptz,boolean,boolean)'::regprocedure, array[
  array[$a$ap.status <> 'cancelled'$a$, $a$ap.status not in ('cancelled', 'requested')$a$, '1'],
  array[$a$a.status not in ('cancelled', 'no_show')$a$, $a$a.status not in ('cancelled', 'no_show', 'requested')$a$, '1'],
  array[$a$and a.deleted_at is null and a.created_at >=$a$,
        $a$and a.deleted_at is null and public._appt_is_booking(a.status, a.cancel_reason_code) and a.created_at >=$a$, '3'],
  array[$a$ap.deleted_at is null and ap.created_at < p_now$a$,
        $a$ap.deleted_at is null and public._appt_is_booking(ap.status, ap.cancel_reason_code) and ap.created_at < p_now$a$, '1']]);

select pg_temp.requested_patch('public.growth_checks(uuid,date)'::regprocedure, array[
  array[$a$ap.status <> 'cancelled'$a$, $a$ap.status not in ('cancelled', 'requested')$a$, '2'],
  array[$a$ap.deleted_at is null and ap.created_at >= v_from_n$a$,
        $a$ap.deleted_at is null and public._appt_is_booking(ap.status, ap.cancel_reason_code) and ap.created_at >= v_from_n$a$, '2']]);

select pg_temp.requested_patch('public.growth_weekly_prepare(uuid,date)'::regprocedure, array[
  array[$a$ap.status <> 'cancelled'$a$, $a$ap.status not in ('cancelled', 'requested')$a$, '2']]);

select pg_temp.requested_patch('public._growth_flows(uuid,date,date,boolean)'::regprocedure, array[
  array[$a$and a.deleted_at is null and a.created_at >= fr.entered_at$a$,
        $a$and a.deleted_at is null and public._appt_is_booking(a.status, a.cancel_reason_code) and a.created_at >= fr.entered_at$a$, '1']]);

select pg_temp.requested_patch('public._growth_funnel(uuid,date,date,uuid,text,text,timestamptz)'::regprocedure, array[
  array[$a$and a.deleted_at is null and a.created_at >=$a$,
        $a$and a.deleted_at is null and public._appt_is_booking(a.status, a.cancel_reason_code) and a.created_at >=$a$, '2']]);

select pg_temp.requested_patch('public._growth_period_figures(uuid,date,date,uuid,boolean,timestamptz)'::regprocedure, array[
  array[$a$a.deleted_at is null and a.created_at >=$a$,
        $a$a.deleted_at is null and public._appt_is_booking(a.status, a.cancel_reason_code) and a.created_at >=$a$, '2']]);

select pg_temp.requested_patch('public.ads_report(uuid,date,date,boolean)'::regprocedure, array[
  array[$a$and a.deleted_at is null and a.created_at >= p1.anchor$a$,
        $a$and a.deleted_at is null and public._appt_is_booking(a.status, a.cancel_reason_code) and a.created_at >= p1.anchor$a$, '1']]);

select pg_temp.requested_patch('public.growth_attributed_payments(uuid,date,date)'::regprocedure, array[
  array[$a$ap.contact_id = x.base_contact and ap.deleted_at is null$a$,
        $a$ap.contact_id = x.base_contact and ap.deleted_at is null
                 and public._appt_is_booking(ap.status, ap.cancel_reason_code)$a$, '1']]);
