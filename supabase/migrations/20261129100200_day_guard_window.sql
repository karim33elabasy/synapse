-- Doctor absence (specs/011, US1, M3): the booking guard knows part-of-a-day absences, the shift
-- start (`start_min`) and end (`ends_min`), and says when the doctor works next.
--
-- `_appointment_doctor_day_guard` (trigger `appointments_doctor_day`, before insert) now:
-- - refuses a NEW appointment for an `absent` doctor only when it falls inside the day row's window
--   (whole day when there is no window): a clock time overlapping it, a period booking whose period
--   overlaps it, or a walk-in made while it lasts. The refusal is P0001 `doctor_away` with the detail
--   `{"doctor_id", "date", "next_working_date"}` (null when none in the next 60 days);
-- - refuses a clock time before `start_min` (`doctor_starts_late`) or ending after `ends_min`, a
--   period starting at or after `ends_min`, and a walk-in after it (`doctor_leaves_early`);
-- - keeps everything else as it was: offline bookings made before the override, urgent visits
--   (except while absent), closed, limited and the old `leaves_at` rows.
--
-- `_next_working_date(org, branch, doctor, after)`: the first day after [after], within 60 days,
-- with one of the doctor's live periods at the branch (schedule valid that day) and no whole-day
-- absent or closed row. Definer, not callable by clients.

create or replace function public._next_working_date(p_org uuid, p_branch uuid, p_doctor uuid, p_after date)
returns date
language sql
stable
security definer
set search_path = ''
as $$
  select g.d::date
  from generate_series(p_after + 1, p_after + 60, interval '1 day') as g(d)
  where exists (
      select 1 from public.doctor_periods p
      join public.doctor_schedules s on s.id = p.schedule_id and s.org_id = p.org_id
      where p.org_id = p_org and p.doctor_id = p_doctor and p.branch_id = p_branch
        and p.deleted_at is null and s.deleted_at is null
        and p.weekday = extract(isodow from g.d)::int
        and (s.valid_from is null or s.valid_from <= g.d::date)
        and (s.valid_to is null or s.valid_to >= g.d::date))
    and not exists (
      select 1 from public.doctor_day_status x
      where x.org_id = p_org and x.branch_id = p_branch and x.doctor_id = p_doctor
        and x.date = g.d::date and x.deleted_at is null
        and x.status in ('absent', 'closed') and x.from_min is null)
  order by g.d
  limit 1
$$;

revoke all on function public._next_working_date(uuid, uuid, uuid, date) from public, anon, authenticated;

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
  v_now_min integer;
  v_made timestamptz;
  v_set timestamptz;
  v_from integer;
  v_to integer;
  v_inside boolean;
begin
  if new.status in ('cancelled', 'no_show') then
    return new;
  end if;
  select * into v_s from public.doctor_day_status s
  where s.org_id = new.org_id and s.branch_id = new.branch_id and s.doctor_id = new.doctor_id
    and s.date = new.date and s.deleted_at is null
  limit 1;
  if v_s.id is null or (v_s.status = 'available' and v_s.start_min is null and v_s.ends_min is null) then
    return new;
  end if;
  select min(e.value::timestamptz) into v_made
  from jsonb_each_text(coalesce(new.field_times, '{}'::jsonb)) as e;
  v_made := coalesce(v_made, now());
  v_set := coalesce(nullif(v_s.field_times ->> 'status', '')::timestamptz, v_s.updated_at);
  if v_s.status in ('closed', 'absent') and v_s.blocked_since is not null then
    v_set := least(v_set, v_s.blocked_since);
  end if;
  if v_s.status = 'available' then
    v_set := coalesce(nullif(v_s.field_times ->> 'ends_min', '')::timestamptz,
                      nullif(v_s.field_times ->> 'start_min', '')::timestamptz, v_s.updated_at);
  end if;
  if v_made < v_set then
    return new;
  end if;

  -- The booking's minutes: a walk-in today is now; else its clock time; else its period.
  if new.booking_mode = 'walk_in' then
    select coalesce(o.timezone, 'Africa/Cairo') into v_tz from public.organizations o where o.id = new.org_id;
    v_local := now() at time zone v_tz;
    if v_local::date = new.date then
      v_now_min := extract(hour from v_local)::int * 60 + extract(minute from v_local)::int;
      v_from := v_now_min;
      v_to := v_now_min + 1;
    end if;
  end if;
  if v_from is null and new.starts is not null then
    v_from := split_part(new.starts, ':', 1)::int * 60 + split_part(new.starts, ':', 2)::int;
    v_to := coalesce(split_part(new.ends, ':', 1)::int * 60 + split_part(new.ends, ':', 2)::int, v_from + 1);
  elsif v_from is null and new.period_id is not null then
    select split_part(p.starts, ':', 1)::int * 60 + split_part(p.starts, ':', 2)::int,
           split_part(p.ends, ':', 1)::int * 60 + split_part(p.ends, ':', 2)::int
    into v_from, v_to
    from public.doctor_periods p where p.id = new.period_id;
    if v_to is not null and v_to <= v_from then
      v_to := 1440;
    end if;
  end if;

  if v_s.status = 'absent' then
    v_inside := v_s.from_min is null or v_from is null
                or (v_from < v_s.to_min and coalesce(v_to, v_from + 1) > v_s.from_min);
    if v_inside then
      raise exception 'doctor_away' using errcode = 'P0001',
        detail = jsonb_build_object(
          'doctor_id', new.doctor_id,
          'date', new.date,
          'next_working_date', public._next_working_date(new.org_id, new.branch_id, new.doctor_id, new.date))::text;
    end if;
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
  if v_s.ends_min is not null and v_from is not null then
    if (new.starts is not null and coalesce(v_to, v_from) > v_s.ends_min)
       or v_from >= v_s.ends_min then
      raise exception 'doctor_leaves_early' using errcode = 'P0001';
    end if;
  end if;
  if v_s.start_min is not null and new.starts is not null and v_from < v_s.start_min then
    raise exception 'doctor_starts_late' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

revoke all on function public._appointment_doctor_day_guard() from public, anon, authenticated;
