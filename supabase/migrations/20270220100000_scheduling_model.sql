-- Phase 2 / review B items 2–5 and A item 16: one scheduling model.
--
-- * A doctor's slot grid is `slot_minutes` (already a policy key): every bookable start is a multiple of it from the
--   period's start. A service takes 1–4 consecutive slots: `catalog_items.slots` (null = worked out from
--   `duration_min`, rounded up to whole slots, at most 4).
-- * A period may book differently from the doctor: `doctor_periods.policy` (null = the doctor's policy). "Morning by
--   appointment, evening first come" is one doctor with two periods.
-- * New policy keys (whitelist, resolver, set_booking_policy): `estimate_times` (tell a period / numbered patient
--   «دورك تقريبًا 7:40»), `walk_in_cutoff_min` (no walk-ins in the last N minutes of the doctor's day),
--   `confirm_bookings` (none | day_before | same_day: reception phones the doctor's bookings to confirm them) and
--   `attendance_check` (a morning desk card per doctor: reception confirms the doctor arrived).
-- * Specialty and doctor values per branch (spec 010 FR-002): set_booking_policy takes a branch with the department
--   and doctor levels and the resolver reads them first (doctor@branch > doctor > specialty@branch > specialty >
--   branch > clinic). The table's CHECKs that still forbid it are rebuilt by 20270220100100 (drops constraints: main
--   session); until it is applied such a write is refused by the old CHECK and nothing changes.
-- * `doctor_day_status.arrived_at / arrived_by`: the desk's "the doctor arrived" (punctuality and the attendance card).
-- * `visit_charge_rules`: services a visit is charged automatically besides its opening service (per specialty or per
--   doctor; every visit, new visits only, or the patient's first visit only); the price stays with the existing
--   resolver (doctor → branch → clinic). No rule exists until the owner ticks one, so nothing changes for a clinic.
-- * The walk-in-only guard lets a booking through when the doctor has a period that day that books ahead.
-- * A visit recorded for a past day («تسجيل زيارة فاتت», permission visits.record_past): the server notes it in the
--   audit log from the row's own device times (never refuses it: its invoice is money, constitution III).
-- * Permission visits.record_past (owner, branch_manager) in the catalogue, presets and live owner roles.
-- No rows are removed. Sync: catalog_items.slots, doctor_periods.policy, doctor_day_status.arrived_at/arrived_by and
-- visit_charge_rules are added to powersync/sync-config.yaml (the owner redeploys it).

-- 1. Columns ------------------------------------------------------------------------------------------------------
alter table public.catalog_items
  add column if not exists slots smallint check (slots is null or slots between 1 and 4);

alter table public.doctor_periods
  add column if not exists policy text
    check (policy is null or policy in ('fixed_time', 'mixed', 'period', 'booking_order', 'walk_in'));

alter table public.doctor_day_status
  add column if not exists arrived_at timestamptz,
  add column if not exists arrived_by uuid references public.members (id);
create index if not exists doctor_day_status_arrived_by_idx on public.doctor_day_status (arrived_by);

-- One live value per (level, branch, specialty, doctor, key). The old index (level, coalesce(branch, dept, doctor))
-- is dropped by 20270220100100.
create unique index if not exists booking_policy_settings_live_scope
  on public.booking_policy_settings (
    org_id, level,
    coalesce(branch_id, '00000000-0000-0000-0000-000000000000'::uuid),
    coalesce(department_id, '00000000-0000-0000-0000-000000000000'::uuid),
    coalesce(doctor_id, '00000000-0000-0000-0000-000000000000'::uuid),
    key)
  where deleted_at is null;

-- 2. Values of the new keys -----------------------------------------------------------------------------------------
create or replace function public._booking_policy_value_ok(p_key text, p_value jsonb)
returns boolean
language plpgsql
immutable
set search_path = ''
as $$
declare
  v jsonb;
  t text;
  n numeric;
begin
  if p_value is null or jsonb_typeof(p_value) <> 'object' or not (p_value ? 'v') then
    return false;
  end if;
  v := p_value -> 'v';
  t := jsonb_typeof(v);
  if t = 'number' then
    n := (v #>> '{}')::numeric;
  end if;

  return case p_key
    when 'policy' then t = 'string' and (v #>> '{}') in ('fixed_time', 'mixed', 'period', 'booking_order', 'walk_in')
    when 'slot_minutes' then t = 'number' and n = trunc(n) and n between 5 and 480 and n % 5 = 0
    when 'period_max' then t = 'null' or (t = 'number' and n = trunc(n) and n between 1 and 500)
    when 'allow_over' then t = 'boolean'
    when 'walk_ins_between' then t = 'boolean'
    when 'over_max' then t = 'number' and n = trunc(n) and n between 1 and 50
    when 'late_after_min' then t = 'number' and n = trunc(n) and n between 0 and 240
    when 'follow_up_days' then t = 'number' and n = trunc(n) and n between 0 and 365
    when 'queue_rule' then t = 'string' and (v #>> '{}') in ('first_due', 'booked_when_due', 'booked_always')
    when 'work_mode' then t = 'string' and (v #>> '{}') in ('reception_all', 'doctor_records')
    when 'wait_limit_min' then t = 'number' and n = trunc(n) and n between 5 and 180
    when 'estimate_times' then t = 'boolean'
    when 'walk_in_cutoff_min' then t = 'number' and n = trunc(n) and n between 0 and 240 and n % 5 = 0
    when 'confirm_bookings' then t = 'string' and (v #>> '{}') in ('none', 'day_before', 'same_day')
    when 'attendance_check' then t = 'boolean'
    else false
  end;
end;
$$;
revoke all on function public._booking_policy_value_ok(text, jsonb) from public, anon, authenticated;

-- 3. The resolver: branch-scoped specialty and doctor values first -------------------------------------------------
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
           ('wait_limit_min', '30'::jsonb, 11), ('estimate_times', 'false'::jsonb, 12),
           ('walk_in_cutoff_min', '0'::jsonb, 13), ('confirm_bookings', '"day_before"'::jsonb, 14),
           ('attendance_check', 'false'::jsonb, 15)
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
        (s.level = 'doctor' and s.doctor_id = p_doctor and k.key <> 'wait_limit_min'
         and (s.branch_id is null or s.branch_id = p_branch))
        or (s.level = 'department' and k.key not in ('work_mode', 'wait_limit_min')
            and s.department_id = (select department_id from dept)
            and (s.branch_id is null or s.branch_id = p_branch))
        or (s.level = 'branch' and s.branch_id = p_branch)
        or s.level = 'institution'
      )
    order by case s.level when 'doctor' then 1 when 'department' then 3 when 'branch' then 5 else 6 end
             - case when s.level in ('doctor', 'department') and s.branch_id is not null then 1 else 0 end
    limit 1
  ) r on true
$$;
revoke all on function public._resolve_booking_policy(uuid, uuid, uuid) from public, anon, authenticated;

-- 4. set_booking_policy: new keys, a branch with the specialty and doctor levels ----------------------------------
create or replace function public.set_booking_policy(
  p_org uuid, p_level text, p_branch uuid, p_department uuid, p_doctor uuid, p_key text, p_value jsonb,
  p_apply_down text default 'none', p_apply_ids uuid[] default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_member uuid;
  v_scope uuid;
  v_id uuid;
  v_old jsonb;
  v_live boolean;
  v_ids uuid[] := '{}';
  v_branches jsonb;
  v_scoped boolean;
  r record;
begin
  v_member := public.my_member_id(p_org);
  if v_member is null or not public.has_permission(p_org, 'booking.settings') then
    raise exception using errcode = 'P0001', message = 'forbidden';
  end if;
  v_branches := public.my_role_limits(p_org) -> 'branch_ids';
  v_scoped := jsonb_typeof(v_branches) = 'array';

  if p_key not in ('policy', 'slot_minutes', 'period_max', 'allow_over', 'over_max', 'late_after_min',
                   'follow_up_days', 'queue_rule', 'walk_ins_between', 'work_mode', 'wait_limit_min',
                   'estimate_times', 'walk_in_cutoff_min', 'confirm_bookings', 'attendance_check')
     or (p_key = 'work_mode' and p_level = 'department')
     or (p_key = 'wait_limit_min' and p_level not in ('institution', 'branch')) then
    raise exception using errcode = 'P0001', message = 'bad_key';
  end if;

  if p_branch is not null
     and not exists (select 1 from public.branches b where b.id = p_branch and b.org_id = p_org) then
    raise exception using errcode = 'P0001', message = 'bad_scope';
  end if;
  if p_level = 'institution' and (p_branch is not null or p_department is not null or p_doctor is not null) then
    raise exception using errcode = 'P0001', message = 'bad_scope';
  elsif p_level = 'branch' and (p_branch is null or p_department is not null or p_doctor is not null) then
    raise exception using errcode = 'P0001', message = 'bad_scope';
  elsif p_level = 'department' and (p_department is null or p_doctor is not null
        or not exists (select 1 from public.departments d where d.id = p_department and d.org_id = p_org)) then
    raise exception using errcode = 'P0001', message = 'bad_scope';
  elsif p_level = 'doctor' and (p_doctor is null or p_department is not null
        or not exists (select 1 from public.doctors d where d.id = p_doctor and d.org_id = p_org)) then
    raise exception using errcode = 'P0001', message = 'bad_scope';
  elsif p_level not in ('institution', 'branch', 'department', 'doctor') then
    raise exception using errcode = 'P0001', message = 'bad_scope';
  end if;

  -- Branch scope of the member's role: their own branches only. A specialty or doctor value for all branches stays
  -- with members who cover all branches, unless the doctor works only in theirs.
  if v_scoped then
    if p_level = 'institution'
       or (p_branch is not null and not (v_branches ? p_branch::text))
       or (p_level = 'department' and p_branch is null)
       or (p_level = 'doctor' and p_branch is null and not exists (
             select 1 from public.doctors d
              where d.id = p_doctor and jsonb_typeof(d.branch_ids) = 'array'
                and jsonb_array_length(d.branch_ids) > 0 and d.branch_ids <@ v_branches)) then
      raise exception using errcode = 'P0001', message = 'out_of_scope';
    end if;
  end if;

  if p_value is not null
     and not public._booking_policy_value_ok(p_key, jsonb_build_object('v', p_value)) then
    raise exception using errcode = 'P0001', message = 'bad_value';
  end if;
  if p_apply_down not in ('none', 'all', 'choose') then
    raise exception using errcode = 'P0001', message = 'bad_value';
  end if;

  -- The id of an all-branches value is unchanged (so existing rows keep theirs); a branch's specialty or doctor
  -- value adds the branch.
  v_scope := coalesce(p_department, p_doctor, p_branch);
  v_id := public._uuid_v5(p_org::text || ':' || p_level || ':' || coalesce(v_scope::text, '') ||
          case when p_level in ('department', 'doctor') and p_branch is not null then '@' || p_branch::text else '' end
          || ':' || p_key);

  select s.value, (s.deleted_at is null) into v_old, v_live
    from public.booking_policy_settings s where s.id = v_id;

  if p_value is null then
    if v_live then
      update public.booking_policy_settings
         set deleted_at = now(), updated_at = now(), updated_by = v_member
       where id = v_id;
      insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
      values (p_org, v_member, 'booking_policy_settings', v_id, 'booking_policy.follow',
              jsonb_build_object('key', p_key, 'level', p_level, 'branch_id', p_branch,
                                 'before', v_old -> 'v', 'after', null),
              v_member, v_member);
      v_ids := array_append(v_ids, v_id);
    end if;
  elsif v_live is null then
    insert into public.booking_policy_settings
      (id, org_id, level, branch_id, department_id, doctor_id, key, value, created_by, updated_by)
    values (v_id, p_org, p_level, p_branch, p_department, p_doctor, p_key,
            jsonb_build_object('v', p_value), v_member, v_member);
    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
    values (p_org, v_member, 'booking_policy_settings', v_id, 'booking_policy.set',
            jsonb_build_object('key', p_key, 'level', p_level, 'branch_id', p_branch, 'before', null, 'after', p_value),
            v_member, v_member);
    v_ids := array_append(v_ids, v_id);
  elsif not v_live or (v_old -> 'v') is distinct from p_value then
    update public.booking_policy_settings
       set value = jsonb_build_object('v', p_value), deleted_at = null,
           updated_at = now(), updated_by = v_member
     where id = v_id;
    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
    values (p_org, v_member, 'booking_policy_settings', v_id, 'booking_policy.set',
            jsonb_build_object('key', p_key, 'level', p_level, 'branch_id', p_branch,
                               'before', case when v_live then v_old -> 'v' end, 'after', p_value),
            v_member, v_member);
    v_ids := array_append(v_ids, v_id);
  end if;

  -- Apply down: rows under the node just set go back to following.
  --   institution: every lower row;
  --   branch: that branch's own specialty and doctor values; doctors who work in it (all-branches doctor rows, for a
  --           scoped member only doctors wholly inside their branches); all-branches specialty rows only for
  --           unscoped members (a specialty applies in every branch);
  --   department: doctors of that specialty (only in that branch when the value is for one branch).
  if p_apply_down <> 'none' and p_level <> 'doctor' then
    for r in
      select s.id, s.level, s.value
        from public.booking_policy_settings s
        left join public.doctors d on d.id = s.doctor_id
       where s.org_id = p_org and s.key = p_key and s.deleted_at is null and s.id <> v_id
         and case p_level
               when 'institution' then s.level in ('branch', 'department', 'doctor')
               when 'branch' then
                 (s.level in ('department', 'doctor') and s.branch_id = p_branch)
                 or (s.level = 'department' and s.branch_id is null and not v_scoped)
                 or (s.level = 'doctor' and s.branch_id is null and d.id is not null
                     and (jsonb_typeof(d.branch_ids) is distinct from 'array'
                          or jsonb_array_length(d.branch_ids) = 0
                          or d.branch_ids ? p_branch::text)
                     and (not v_scoped
                          or (jsonb_typeof(d.branch_ids) = 'array' and jsonb_array_length(d.branch_ids) > 0
                              and d.branch_ids <@ v_branches)))
               else s.level = 'doctor' and d.department_id = p_department
                    and (p_branch is null or s.branch_id = p_branch)
             end
         and (p_apply_down = 'all' or s.id = any (coalesce(p_apply_ids, '{}')))
    loop
      update public.booking_policy_settings
         set deleted_at = now(), updated_at = now(), updated_by = v_member
       where id = r.id;
      insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
      values (p_org, v_member, 'booking_policy_settings', r.id, 'booking_policy.follow',
              jsonb_build_object('key', p_key, 'level', r.level, 'before', r.value -> 'v', 'after', null),
              v_member, v_member);
      v_ids := array_append(v_ids, r.id);
    end loop;
  end if;

  return jsonb_build_object('changed', coalesce(array_length(v_ids, 1), 0), 'ids', to_jsonb(v_ids));
end;
$function$;
revoke all on function public.set_booking_policy(uuid, text, uuid, uuid, uuid, text, jsonb, text, uuid[])
  from public, anon;
grant execute on function public.set_booking_policy(uuid, text, uuid, uuid, uuid, text, jsonb, text, uuid[])
  to authenticated;

-- 5. A walk-in-only doctor is still booked ahead in a period that books ahead -------------------------------------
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
  if v_value = 'walk_in' and not exists (
       select 1 from public.doctor_periods p
        where p.org_id = new.org_id and p.doctor_id = new.doctor_id and p.branch_id = new.branch_id
          and p.deleted_at is null and p.policy is not null and p.policy <> 'walk_in'
          and p.weekday = extract(isodow from new.date)::int
          and (new.period_id is null or p.id = new.period_id)) then
    raise exception 'walk_in_only' using errcode = 'P0001';
  end if;
  return new;
end;
$$;
revoke all on function public._appointment_walk_in_only_guard() from public, anon, authenticated;

-- 6. What a visit is charged automatically --------------------------------------------------------------------------
create table if not exists public.visit_charge_rules (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  department_id      uuid,
  doctor_id          uuid,
  item_id            uuid not null,
  -- every_visit; new_visit: not on a follow-up; first_visit: only the patient's first visit in that specialty
  -- (opening a file). The visit's opening service (consultation or follow-up) is not a rule: one shared rule picks it.
  applies_on         text not null check (applies_on in ('every_visit', 'new_visit', 'first_visit')),
  -- A doctor row with is_active = false switches the specialty's rule off for that doctor.
  is_active          boolean not null default true,
  sort               smallint not null default 0,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint visit_charge_rules_id_org_key unique (id, org_id),
  constraint visit_charge_rules_department_fk foreign key (department_id, org_id)
    references public.departments (id, org_id),
  constraint visit_charge_rules_doctor_fk foreign key (doctor_id, org_id)
    references public.doctors (id, org_id),
  constraint visit_charge_rules_item_fk foreign key (item_id, org_id)
    references public.catalog_items (id, org_id),
  constraint visit_charge_rules_scope check ((department_id is null) <> (doctor_id is null))
);
create unique index if not exists visit_charge_rules_live
  on public.visit_charge_rules (org_id, coalesce(department_id, doctor_id), item_id)
  where deleted_at is null;
create index if not exists visit_charge_rules_department_idx on public.visit_charge_rules (department_id, org_id);
create index if not exists visit_charge_rules_doctor_idx on public.visit_charge_rules (doctor_id, org_id);
create index if not exists visit_charge_rules_item_idx on public.visit_charge_rules (item_id, org_id);
create index if not exists visit_charge_rules_created_by_idx on public.visit_charge_rules (created_by);
create index if not exists visit_charge_rules_updated_by_idx on public.visit_charge_rules (updated_by);
create index if not exists visit_charge_rules_device_idx on public.visit_charge_rules (device_id);

create or replace trigger visit_charge_rules_stamp before insert or update on public.visit_charge_rules
  for each row execute function public.stamp_server_received_at();

alter table public.visit_charge_rules enable row level security;
do $pol$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'visit_charge_rules'
                   and policyname = 'visit_charge_rules_select') then
    create policy visit_charge_rules_select on public.visit_charge_rules
      for select to authenticated
      using (org_id in (select public.my_org_ids()));
  end if;
end;
$pol$;

do $pub$
begin
  if exists (select 1 from pg_publication where pubname = 'powersync')
     and not exists (select 1 from pg_publication_tables where pubname = 'powersync' and tablename = 'visit_charge_rules') then
    alter publication powersync add table public.visit_charge_rules;
  end if;
end;
$pub$;

-- 7. merge_row: the new columns and table (anchor patches, as before) ---------------------------------------------
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_pairs text[][] := array[
    array[$a$'code', 'duration_min', 'default_price_minor', 'preset_key', 'is_active', 'deleted_at',$a$,
          $a$'code', 'duration_min', 'slots', 'default_price_minor', 'preset_key', 'is_active', 'deleted_at',$a$],
    array[$a$'ends', 'room', 'label', 'deleted_at', 'updated_at', 'device_id']$a$,
          $a$'ends', 'room', 'label', 'policy', 'deleted_at', 'updated_at', 'device_id']$a$],
    array[$a$'from_min', 'to_min', 'start_min', 'ends_min',$a$,
          $a$'from_min', 'to_min', 'start_min', 'ends_min', 'arrived_at', 'arrived_by',$a$],
    array[$a$    when 'doctor_services' then array[$a$,
          $a$    when 'visit_charge_rules' then array['department_id', 'doctor_id', 'item_id', 'applies_on', 'is_active',
      'sort', 'deleted_at', 'updated_at', 'device_id']
    when 'doctor_services' then array[$a$],
    array[$a$    when p_table in ('departments', 'catalog_items', 'item_prices') then 'catalog.manage'$a$,
          $a$    when p_table in ('departments', 'catalog_items', 'item_prices', 'visit_charge_rules') then 'catalog.manage'$a$]
  ];
  i int;
begin
  for i in 1 .. array_length(v_pairs, 1) loop
    if position(v_pairs[i][2] in v_def) > 0 then
      continue;
    end if;
    if (length(v_def) - length(replace(v_def, v_pairs[i][1], ''))) / length(v_pairs[i][1]) <> 1 then
      raise exception 'merge_row anchor % not found exactly once', i;
    end if;
    v_def := replace(v_def, v_pairs[i][1], v_pairs[i][2]);
  end loop;
  execute v_def;
end;
$mig$;

-- 8. A visit recorded for a past day: an audit row from the row's own device times (the server's view) -----------
create or replace function public._appointment_past_day_note()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_made timestamptz;
  v_tz text;
  v_made_day date;
begin
  if new.booking_mode <> 'walk_in' then
    return null;
  end if;
  select min(e.value::timestamptz) into v_made
  from jsonb_each_text(coalesce(new.field_times, '{}'::jsonb)) as e;
  v_made := least(coalesce(v_made, now()), now());
  select coalesce(o.timezone, 'Africa/Cairo') into v_tz from public.organizations o where o.id = new.org_id;
  v_made_day := (v_made at time zone v_tz)::date;
  if new.date >= v_made_day then
    return null;
  end if;
  begin
    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, reason, diff,
                                  created_by, updated_by)
    values (new.org_id, new.updated_by, 'appointments', new.id, 'visit_recorded_late', new.notes,
            jsonb_build_object('date', new.date, 'recorded_on', v_made_day, 'doctor_id', new.doctor_id,
                               'with_permission', public.has_permission(new.org_id, 'visits.record_past')),
            new.updated_by, new.updated_by);
  exception when check_violation then
    -- The audit action arrives with 20270220100100 (main session); the visit itself is never refused.
    null;
  end;
  return null;
end;
$$;
revoke all on function public._appointment_past_day_note() from public, anon, authenticated;
create or replace trigger appointments_past_day_note after insert on public.appointments
  for each row execute function public._appointment_past_day_note();

-- 9. Permission visits.record_past (matrix: supabase/tests/fixtures/permissions.json; printed by tool/gen_permission_sql.py).
create or replace function public.permission_catalogue()
returns table (key text, group_key text, requires text[], is_sensitive boolean)
language sql
immutable
set search_path = ''
as $$
  select * from (values
    ('patients.view', 'patients', array[]::text[], false),
    ('patients.create', 'patients', array['patients.view'], false),
    ('patients.edit', 'patients', array['patients.view'], false),
    ('patients.alerts.view', 'patients', array['patients.view'], false),
    ('patients.merge', 'patients', array['patients.edit'], true),
    ('appointments.manage', 'appointments', array['patients.view'], false),
    ('doctors.absence', 'appointments', array['appointments.manage'], false),
    ('queue.manage', 'appointments', array['patients.view'], false),
    ('visits.record', 'visits', array['patients.view'], false),
    ('visits.record_past', 'visits', array['visits.record', 'appointments.manage'], true),
    ('appointments.overbook', 'appointments', array['appointments.manage'], true),
    ('booking.settings', 'appointments', array['appointments.manage'], false),
    ('room.use', 'visits', array['visits.record'], false),
    ('billing.collect', 'billing', array[]::text[], false),
    ('billing.void', 'billing', array['billing.collect'], true),
    ('billing.refund', 'billing', array['billing.collect'], true),
    ('billing.review', 'billing', array[]::text[], true),
    ('billing.price_edit', 'billing', array['billing.collect'], true),
    ('cash.manage', 'cash', array[]::text[], false),
    ('cash.oversee', 'cash', array['cash.manage'], true),
    ('expenses.record', 'cash', array[]::text[], false),
    ('expenses.manage', 'cash', array['expenses.record'], true),
    ('expenses.categories', 'cash', array['expenses.record'], true),
    ('doctors.pay', 'cash', array['cash.manage'], false),
    ('settings.clinic', 'setup', array[]::text[], true),
    ('catalog.manage', 'setup', array[]::text[], false),
    ('doctors.manage', 'setup', array[]::text[], true),
    ('staff.manage', 'staff', array[]::text[], true),
    ('roles.edit', 'staff', array[]::text[], true),
    ('tasks.manage', 'staff', array[]::text[], false),
    ('devices.register', 'staff', array[]::text[], true),
    ('devices.manage', 'staff', array[]::text[], true),
    ('sync.discard', 'staff', array[]::text[], true),
    ('admin.approve_requests', 'approvals', array['billing.collect'], true),
    ('admin.view_audit_log', 'approvals', array[]::text[], true),
    ('reports.view', 'reports', array[]::text[], true),
    ('reports.export', 'reports', array['reports.view'], true),
    ('reports.money_ads', 'reports', array[]::text[], true),
    ('reports.growth', 'reports', array['inbox.view', 'automation.view'], true),
    ('inbox.view', 'messages', array[]::text[], false),
    ('inbox.reply', 'messages', array['inbox.view'], false),
    ('tags.manage', 'messages', array['patients.view'], true),
    ('automation.view', 'automation', array[]::text[], false),
    ('automation.manage', 'automation', array['automation.view'], true)
  ) as t(key, group_key, requires, is_sensitive)
$$;

create or replace function public.role_templates()
returns table (key text, name text, is_system boolean, permissions jsonb)
language sql
immutable
set search_path = ''
as $$
  select 'owner', 'owner', true,
         (select jsonb_object_agg(c.key, true) from public.permission_catalogue() c)
  union all
  select 'receptionist', 'receptionist', true,
         '{"patients.view": true, "patients.create": true, "patients.edit": true, "patients.alerts.view": true, "appointments.manage": true, "doctors.absence": true, "queue.manage": true, "visits.record": true, "billing.collect": true, "billing.void": true, "cash.manage": true, "expenses.record": true, "doctors.pay": true, "inbox.view": true, "inbox.reply": true}'::jsonb
  union all
  select 'accountant', 'accountant', true,
         '{"patients.view": true, "billing.review": true, "cash.manage": true, "cash.oversee": true, "expenses.record": true, "expenses.manage": true, "expenses.categories": true, "doctors.pay": true, "doctors.manage": true, "admin.view_audit_log": true, "reports.view": true, "reports.export": true}'::jsonb
  union all
  select 'branch_manager', 'branch_manager', true,
         '{"patients.view": true, "patients.create": true, "patients.edit": true, "patients.alerts.view": true, "patients.merge": true, "appointments.manage": true, "doctors.absence": true, "queue.manage": true, "visits.record": true, "visits.record_past": true, "booking.settings": true, "billing.collect": true, "billing.void": true, "billing.refund": true, "billing.review": true, "billing.price_edit": true, "cash.manage": true, "expenses.record": true, "doctors.pay": true, "tasks.manage": true, "admin.approve_requests": true, "admin.view_audit_log": true, "reports.view": true, "reports.export": true, "inbox.view": true, "inbox.reply": true, "tags.manage": true, "automation.view": true}'::jsonb
  union all
  select 'doctor', 'doctor', true,
         '{"patients.view": true, "patients.alerts.view": true, "visits.record": true, "room.use": true}'::jsonb
  union all
  select 'room_assistant', 'room_assistant', false,
         '{"patients.view": true, "patients.create": true, "patients.alerts.view": true, "queue.manage": true, "visits.record": true}'::jsonb
  union all
  select 'cashier', 'cashier', false,
         '{"patients.view": true, "billing.collect": true, "cash.manage": true, "expenses.record": true, "doctors.pay": true}'::jsonb
$$;

update public.roles r
   set permissions = r.permissions || (select jsonb_object_agg(c.key, true) from public.permission_catalogue() c),
       updated_at = now()
 where r.key in ('owner', 'synapse_team')
   and exists (select 1 from public.permission_catalogue() c where not (r.permissions ? c.key));

update public.roles r
   set permissions = r.permissions || '{"visits.record_past": true}'::jsonb, updated_at = now()
 where r.key = 'branch_manager'
   and r.permissions ->> 'visits.record' = 'true' and not r.permissions ? 'visits.record_past';
