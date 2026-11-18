-- Doctor absence, second slice (specs/011): "Coming late" and offline bookings made before a closure.
--
-- 1. doctor_day_status.late_min (1–600): the doctor comes that many minutes late today. It sits beside
--    status (a late doctor can also be closed or limited), is cleared by "Back today" and by absent,
--    and never refuses a booking. merge_row whitelists the column; the app writes it with the usual
--    `doctor_day_status_set` audit row.
-- 2. The booking guard accepts a NEW appointment that was made on its PC BEFORE the override was set
--    (a PC that was offline when reception closed the doctor). "Made" is the earliest field time
--    merge_row stamped on the insert (least(device time of the change, server now)); "set" is the
--    field time of the override's status (else its updated_at). A row inserted without field times
--    (not through merge_row) counts as made now, so it is refused as before. Bookings made after the
--    closure are still refused.

alter table public.doctor_day_status
  add column if not exists late_min integer
  check (late_min is null or late_min between 1 and 600);

-- merge_row: add late_min to the doctor_day_status whitelist, patched on the live definition by its
-- exact anchor (raises if the anchor moved, so a changed function is never half-patched).
do $do$
declare
  v_def text;
  v_anchor text := E'''max_bookings'', ''leaves_at'', ''reason_code'', ''reason_text'', ''deleted_at'', ''updated_at'', ''device_id'']';
begin
  select pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure) into v_def;
  if position('''late_min''' in v_def) > 0 then
    return;
  end if;
  if position(v_anchor in v_def) = 0 then
    raise exception 'merge_row anchor not found (doctor_day_status late_min)';
  end if;
  execute replace(v_def, v_anchor,
    E'''max_bookings'', ''leaves_at'', ''reason_code'', ''reason_text'', ''late_min'', ''deleted_at'', ''updated_at'', ''device_id'']');
end
$do$;

create or replace function public._appointment_doctor_day_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_s public.doctor_day_status;
  v_count integer;
  v_tz text;
  v_local timestamp;
  v_made timestamptz;
  v_set timestamptz;
begin
  if new.status in ('cancelled', 'no_show') then
    return new;
  end if;
  select * into v_s from public.doctor_day_status s
  where s.org_id = new.org_id and s.branch_id = new.branch_id and s.doctor_id = new.doctor_id
    and s.date = new.date and s.deleted_at is null
  limit 1;
  if v_s.id is null or v_s.status = 'available' then
    return new;
  end if;
  -- Made on a PC before the override was set (offline at the time): accepted, so reception sees it
  -- in the doctor's "Still to come" and decides for it.
  select min(e.value::timestamptz) into v_made
  from jsonb_each_text(coalesce(new.field_times, '{}'::jsonb)) as e;
  v_made := coalesce(v_made, now());
  v_set := coalesce(nullif(v_s.field_times ->> 'status', '')::timestamptz, v_s.updated_at);
  if v_made < v_set then
    return new;
  end if;
  if v_s.status = 'absent' then
    raise exception 'doctor_day_closed' using errcode = 'P0001';
  end if;
  -- An urgent patient is still seen while the doctor is in.
  if new.kind = 'urgent' then
    return new;
  end if;
  if v_s.status = 'closed' then
    raise exception 'doctor_day_closed' using errcode = 'P0001';
  end if;
  if v_s.status = 'limited' then
    select count(*) into v_count from public.appointments a
    where a.org_id = new.org_id and a.branch_id = new.branch_id and a.doctor_id = new.doctor_id
      and a.date = new.date and a.id <> new.id and a.deleted_at is null
      and a.status not in ('cancelled', 'no_show');
    if v_count >= v_s.max_bookings then
      raise exception 'doctor_day_full' using errcode = 'P0001';
    end if;
  end if;
  if v_s.status = 'leaves_at' then
    if new.starts is not null and (new.starts >= v_s.leaves_at or new.ends > v_s.leaves_at) then
      raise exception 'doctor_leaves_early' using errcode = 'P0001';
    end if;
    if new.booking_mode = 'walk_in' then
      select coalesce(o.timezone, 'Africa/Cairo') into v_tz from public.organizations o where o.id = new.org_id;
      v_local := now() at time zone v_tz;
      if v_local::date = new.date and to_char(v_local, 'HH24:MI') >= v_s.leaves_at then
        raise exception 'doctor_leaves_early' using errcode = 'P0001';
      end if;
    end if;
  end if;
  return new;
end;
$$;

revoke all on function public._appointment_doctor_day_guard() from public, anon, authenticated;
