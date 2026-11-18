-- Clinic rule "when bookings are closed" (settings.when_closed, 20261125300000), now also on the
-- server: with `finish_waiting` or `stop`, a booked patient of a doctor whose bookings are closed for
-- the day is not marked Arrived. Until now only the app applied it (DayStatusRules.canAddArrival).
--
--  * appointments, before update of status: booked/confirmed -> arrived (or straight to in_room)
--    is refused with P0001 `arrivals_stopped`.
--  * queue_tickets, before insert: the ticket an arrival creates for a booking still booked or
--    confirmed on the server is refused the same way (the PC sends the ticket before the booking's
--    status), so neither half of the arrival lands.
--  Passes: urgent visits (appointment kind 'urgent' or an urgent ticket, like the booking guard);
--  `keep_booked` (the default); a day that is not closed; and an arrival made on its PC BEFORE the
--  day was closed (an offline PC: the arrival's field time is earlier than doctor_day_status
--  blocked_since, else its status field time). Walk-ins are refused by the booking guard already.

create or replace function public._arrivals_stopped(
  p_org uuid, p_branch uuid, p_doctor uuid, p_date date, p_made timestamptz)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_rule text;
  v_s public.doctor_day_status;
  v_set timestamptz;
begin
  select o.settings ->> 'when_closed' into v_rule from public.organizations o where o.id = p_org;
  if coalesce(v_rule, 'keep_booked') not in ('finish_waiting', 'stop') then
    return false;
  end if;
  select * into v_s from public.doctor_day_status s
  where s.org_id = p_org and s.branch_id = p_branch and s.doctor_id = p_doctor
    and s.date = p_date and s.deleted_at is null
  limit 1;
  if v_s.id is null or v_s.status <> 'closed' then
    return false;
  end if;
  v_set := coalesce(v_s.blocked_since, nullif(v_s.field_times ->> 'status', '')::timestamptz, v_s.updated_at);
  return coalesce(p_made, now()) >= v_set;
end;
$$;

revoke all on function public._arrivals_stopped(uuid, uuid, uuid, date, timestamptz)
  from public, anon, authenticated;

create or replace function public._appointment_arrival_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if old.status in ('booked', 'confirmed') and new.status in ('arrived', 'in_room')
     and new.kind is distinct from 'urgent'
     and public._arrivals_stopped(new.org_id, new.branch_id, new.doctor_id, new.date,
           least(nullif(new.field_times ->> 'status', '')::timestamptz, now())) then
    raise exception 'arrivals_stopped' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

revoke all on function public._appointment_arrival_guard() from public, anon, authenticated;

drop trigger if exists appointments_arrival_guard on public.appointments;
create trigger appointments_arrival_guard before update of status on public.appointments
  for each row execute function public._appointment_arrival_guard();

create or replace function public._ticket_arrival_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_a public.appointments;
  v_made timestamptz;
begin
  if new.appointment_id is null or coalesce(new.urgent, false) then
    return new;
  end if;
  select * into v_a from public.appointments a where a.id = new.appointment_id and a.org_id = new.org_id;
  if v_a.id is null or v_a.status not in ('booked', 'confirmed') or v_a.kind = 'urgent' then
    return new;
  end if;
  select min(e.value::timestamptz) into v_made
  from jsonb_each_text(coalesce(new.field_times, '{}'::jsonb)) as e;
  if public._arrivals_stopped(v_a.org_id, v_a.branch_id, v_a.doctor_id, v_a.date, v_made) then
    raise exception 'arrivals_stopped' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

revoke all on function public._ticket_arrival_guard() from public, anon, authenticated;

drop trigger if exists queue_tickets_arrival_guard on public.queue_tickets;
create trigger queue_tickets_arrival_guard before insert on public.queue_tickets
  for each row execute function public._ticket_arrival_guard();
