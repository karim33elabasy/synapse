-- Beta fix (2026-11-18): a doctor whose booking system is "first come, first served" (policy walk_in)
-- takes no booking ahead. The app refuses it; the server now refuses it too, so a PC with old rules
-- cannot add one. Walk-ins (kind 'walk_in', or booking mode 'walk_in' for a walk-in follow-up) and urgent
-- visits are always accepted.
--
-- The policy is resolved like the app does: doctor > department > branch > institution, and when no
-- level sets it, the clinic's older `settings.booking.mode` is the institution value.
create or replace function public._appointment_walk_in_only_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_policy jsonb;
  v_value text;
begin
  if new.kind in ('walk_in', 'urgent') or new.booking_mode = 'walk_in' or new.status in ('cancelled', 'no_show') then
    return new;
  end if;
  v_policy := public._resolve_booking_policy(new.org_id, new.branch_id, new.doctor_id) -> 'policy';
  v_value := v_policy ->> 'v';
  if coalesce(v_policy ->> 'from', 'default') = 'default' then
    select coalesce(o.settings -> 'booking' ->> 'mode', v_value) into v_value
    from public.organizations o where o.id = new.org_id;
  end if;
  if v_value = 'walk_in' then
    raise exception 'walk_in_only' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

revoke all on function public._appointment_walk_in_only_guard() from public, anon, authenticated;

drop trigger if exists appointments_walk_in_only on public.appointments;
create trigger appointments_walk_in_only
  before insert on public.appointments
  for each row execute function public._appointment_walk_in_only_guard();
