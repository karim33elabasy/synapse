-- Slice 010 / T023: policy resolver and booking conflict detection (specs/010 server-contract).

-- Internal resolver: no caller check, so triggers (no auth.uid()) can use it.
create or replace function public._resolve_booking_policy(p_org uuid, p_branch uuid, p_doctor uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with keys(key, def, ord) as (
    values ('policy', '"fixed_time"'::jsonb, 1), ('slot_minutes', '30'::jsonb, 2),
           ('period_max', 'null'::jsonb, 3), ('allow_over', 'false'::jsonb, 4),
           ('over_max', '3'::jsonb, 5), ('late_after_min', '15'::jsonb, 6),
           ('follow_up_days', '14'::jsonb, 7), ('queue_rule', '"first_due"'::jsonb, 8),
           ('walk_ins_between', 'true'::jsonb, 9), ('work_mode', '"reception_all"'::jsonb, 10),
           ('wait_limit_min', '30'::jsonb, 11)
  ),
  dept as (
    select d.department_id from public.doctors d where d.id = p_doctor and d.org_id = p_org
  )
  select jsonb_object_agg(k.key, jsonb_build_object('v', coalesce(r.v, k.def), 'from', coalesce(r.lvl, 'default')))
  from keys k
  left join lateral (
    select s.value -> 'v' as v, s.level as lvl
    from public.booking_policy_settings s
    where s.org_id = p_org and s.key = k.key and s.deleted_at is null
      and (
        (s.level = 'doctor' and s.doctor_id = p_doctor and k.key <> 'wait_limit_min')
        or (s.level = 'department' and k.key not in ('work_mode', 'wait_limit_min')
            and s.department_id = (select department_id from dept))
        or (s.level = 'branch' and s.branch_id = p_branch)
        or s.level = 'institution'
      )
    order by case s.level when 'doctor' then 1 when 'department' then 2 when 'branch' then 3 else 4 end
    limit 1
  ) r on true
$$;

revoke all on function public._resolve_booking_policy(uuid, uuid, uuid) from public, anon, authenticated;

create or replace function public.resolve_booking_policy(p_org uuid, p_branch uuid, p_doctor uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if p_org not in (select public.my_org_ids()) then
    raise exception using errcode = 'P0001', message = 'forbidden';
  end if;
  return public._resolve_booking_policy(p_org, p_branch, p_doctor);
end;
$$;

revoke all on function public.resolve_booking_policy(uuid, uuid, uuid) from public, anon;
grant execute on function public.resolve_booking_policy(uuid, uuid, uuid) to authenticated;

-- The conflicts that exist right now for one (org, doctor, branch, date), with deterministic ids.
create or replace function public._booking_conflicts_found(p_org uuid, p_doctor uuid, p_branch uuid, p_date date)
returns table (id uuid, kind text, period_id uuid, appointment_ids uuid[], detail jsonb)
language sql
stable
security definer
set search_path = ''
as $$
  with recursive active as (
    select a.id, a.booking_mode, a.starts, a.ends, a.period_id, a.booking_no, a.contact_id, a.is_extra
    from public.appointments a
    where a.org_id = p_org and a.doctor_id = p_doctor and a.branch_id = p_branch and a.date = p_date
      and a.deleted_at is null and a.status not in ('cancelled', 'no_show')
  ),
  timed as (
    select * from active
    where booking_mode = 'fixed_time' and not is_extra and starts is not null and ends is not null
  ),
  edges as (
    select a.id as x, b.id as y from timed a join timed b on a.starts < b.ends and b.starts < a.ends
  ),
  reach(x, y) as (
    select x, y from edges
    union
    select r.x, e.y from reach r join edges e on e.x = r.y
  ),
  comps as (
    select min(y::text)::uuid as root, array_agg(distinct x order by x) as ids from reach group by x
  ),
  clash as (
    select c.root, (array_agg(distinct i order by i)) as ids
    from comps c, unnest(c.ids) i group by c.root having count(distinct i) >= 2
  ),
  same_no as (
    select period_id as pid, booking_no as bno, array_agg(id order by id) as ids
    from active where booking_mode = 'booking_order' and period_id is not null and booking_no is not null
    group by period_id, booking_no having count(*) > 1
  ),
  lim as (
    select (public._resolve_booking_policy(p_org, p_branch, p_doctor) -> 'period_max' -> 'v') as pm
  ),
  over as (
    select a.period_id as pid, count(*) as cnt, array_agg(a.id order by a.id) as ids, (l.pm #>> '{}')::int as mx
    from active a, lim l
    where a.booking_mode in ('period', 'booking_order') and not a.is_extra and a.period_id is not null
      and jsonb_typeof(l.pm) = 'number'
    group by a.period_id, l.pm having count(*) > (l.pm #>> '{}')::int
  ),
  twice as (
    select contact_id, array_agg(id order by id) as ids
    from active where not is_extra and booking_mode <> 'walk_in'
    group by contact_id having count(*) > 1
  ),
  gone as (
    select array_agg(a.id order by a.id) as ids, a.period_id as pid
    from active a
    where a.period_id is not null and not exists (
      select 1 from public.doctor_periods p
      where p.id = a.period_id and p.org_id = p_org and p.deleted_at is null)
    group by a.period_id
  ),
  allc as (
    select 'time_clash'::text as k, null::uuid as pid, c.ids, '{}'::jsonb as d from clash c
    union all select 'same_number', s.pid, s.ids, jsonb_build_object('booking_no', s.bno) from same_no s
    union all select 'over_limit', o.pid, o.ids, jsonb_build_object('count', o.cnt, 'max', o.mx) from over o
    union all select 'patient_twice', null, t.ids, '{}'::jsonb from twice t
    union all select 'period_gone', g.pid, g.ids, '{}'::jsonb from gone g
  )
  select public._uuid_v5(p_org::text || a.k || p_doctor::text || p_branch::text || p_date::text
                         || array_to_string(a.ids, ',')),
         a.k, a.pid, a.ids, a.d
  from allc a
$$;

revoke all on function public._booking_conflicts_found(uuid, uuid, uuid, date) from public, anon, authenticated;

create or replace function public.detect_booking_conflicts(p_org uuid, p_doctor uuid, p_branch uuid, p_date date)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.booking_conflicts as bc
    (id, org_id, kind, branch_id, doctor_id, date, period_id, appointment_ids, detail, status, opened_at)
  select f.id, p_org, f.kind, p_branch, p_doctor, p_date, f.period_id, f.appointment_ids, f.detail, 'open', now()
  from public._booking_conflicts_found(p_org, p_doctor, p_branch, p_date) f
  on conflict (id) do update
    set status = 'open', closed_at = null, closed_reason = null, resolved_by = null,
        opened_at = now(), updated_at = now()
    where bc.status = 'closed';

  update public.booking_conflicts c
     set status = 'closed', closed_at = now(), closed_reason = 'resolved', updated_at = now()
   where c.org_id = p_org and c.doctor_id = p_doctor and c.branch_id = p_branch and c.date = p_date
     and c.status = 'open'
     and c.id not in (select f.id from public._booking_conflicts_found(p_org, p_doctor, p_branch, p_date) f);
end;
$$;

revoke all on function public.detect_booking_conflicts(uuid, uuid, uuid, date) from public, anon, authenticated;

-- Statement-level triggers: one detection per distinct key touched by the statement.
create or replace function public._appointments_detect_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  k record;
begin
  for k in select distinct org_id, doctor_id, branch_id, date from n where date >= current_date - 1 loop
    perform public.detect_booking_conflicts(k.org_id, k.doctor_id, k.branch_id, k.date);
  end loop;
  return null;
end;
$$;

create or replace function public._appointments_detect_update()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  k record;
begin
  for k in
    select org_id, doctor_id, branch_id, date from n
    union
    select org_id, doctor_id, branch_id, date from o
  loop
    if k.date >= current_date - 1 then
      perform public.detect_booking_conflicts(k.org_id, k.doctor_id, k.branch_id, k.date);
    end if;
  end loop;
  return null;
end;
$$;

create or replace function public._doctor_periods_detect()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  k record;
begin
  for k in
    select distinct a.org_id, a.doctor_id, a.branch_id, a.date
    from public.appointments a
    join (select distinct org_id, doctor_id, branch_id from n) p
      on p.org_id = a.org_id and p.doctor_id = a.doctor_id and p.branch_id = a.branch_id
    where a.date >= current_date and a.deleted_at is null
  loop
    perform public.detect_booking_conflicts(k.org_id, k.doctor_id, k.branch_id, k.date);
  end loop;
  return null;
end;
$$;

revoke all on function public._appointments_detect_insert() from public, anon, authenticated;
revoke all on function public._appointments_detect_update() from public, anon, authenticated;
revoke all on function public._doctor_periods_detect() from public, anon, authenticated;

create trigger appointments_detect_conflicts_ins
  after insert on public.appointments
  referencing new table as n
  for each statement execute function public._appointments_detect_insert();

create trigger appointments_detect_conflicts_upd
  after update on public.appointments
  referencing new table as n old table as o
  for each statement execute function public._appointments_detect_update();

create trigger doctor_periods_detect_conflicts
  after update on public.doctor_periods
  referencing new table as n old table as o
  for each statement execute function public._doctor_periods_detect();
