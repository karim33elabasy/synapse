-- Spec 024 phase 3, US8 (T051): the owner's online-booking settings are booking-policy keys.
--
-- * Fourteen `online_*` keys (FR-029, FR-034a, FR-037) join the booking-policy whitelist, the value check, the
--   resolver (same order: doctor@branch > doctor > specialty@branch > specialty > branch > clinic > default) and
--   set_booking_policy. Setting an `online_*` key needs `booking.online_settings` as well as `booking.settings`; every
--   change is audited by set_booking_policy (who, when, level, before, after). `online_urgent` (phase 14) is not here.
-- * The keys and their defaults live in one place, `_booking_policy_defaults()`; the resolver and the setter read it.
-- * `_resolve_booking_policy_node(org, branch, specialty, doctor)` resolves at any node (a specialty without a doctor);
--   `_resolve_booking_policy(org, branch, doctor)` keeps its signature and answer shape.
-- * Presets (FR-031): `request` «اطلب حجز وهنكلمك», `exact_time` «احجز ميعادك», `queue` «احجز دورك», `day` «احجز يوم بس»,
--   `walk_in` «بالدور من غير حجز». `apply_online_preset` sets their keys in one call at one scope; the instant presets
--   keep `wa_code` when the clinic turned it on and never turn it on (FR-035).
-- * Fit check: `_online_fit(policy, mode, pick)` says when the online way contradicts how the doctor books and what
--   the public flow falls back to; `online_preset_check` lists the doctors a preset would not fit;
--   `online_booking_settings(org, doctor, branch)` is the read the public booking flow uses (values with their source,
--   the preset they match, the fit and the effective way).
-- Values for the new keys are stored only after 20270320100100_online_booking_constraints widens the key CHECK (main
-- session); until then a write is refused by that CHECK and nothing changes. Non-destructive.

-- 1. The keys and their defaults --------------------------------------------------------------------------------
create or replace function public._booking_policy_defaults()
returns table (key text, def jsonb, ord int)
language sql
immutable
set search_path = ''
as $$
  select * from (values
    ('policy', '"fixed_time"'::jsonb, 1), ('slot_minutes', '30'::jsonb, 2),
    ('period_max', 'null'::jsonb, 3), ('allow_over', 'false'::jsonb, 4),
    ('over_max', '3'::jsonb, 5), ('late_after_min', '15'::jsonb, 6),
    ('follow_up_days', '14'::jsonb, 7), ('queue_rule', '"first_due"'::jsonb, 8),
    ('walk_ins_between', 'true'::jsonb, 9), ('work_mode', '"reception_all"'::jsonb, 10),
    ('wait_limit_min', '30'::jsonb, 11), ('estimate_times', 'false'::jsonb, 12),
    ('walk_in_cutoff_min', '0'::jsonb, 13), ('confirm_bookings', '"day_before"'::jsonb, 14),
    ('attendance_check', 'false'::jsonb, 15),
    ('online_mode', '"request"'::jsonb, 16), ('online_pick', '"day"'::jsonb, 17),
    ('online_cap', 'null'::jsonb, 18), ('online_share_pct', '50'::jsonb, 19),
    ('online_confirm', '"reception"'::jsonb, 20), ('online_ahead_days', '14'::jsonb, 21),
    ('online_min_notice_min', '120'::jsonb, 22), ('online_who', '"all"'::jsonb, 23),
    ('online_show_prices', 'false'::jsonb, 24), ('online_request_hold', 'true'::jsonb, 25),
    ('online_hold_counts', '"capacity"'::jsonb, 26), ('online_hold_max', 'null'::jsonb, 27),
    ('online_hold_expire_min', '1440'::jsonb, 28), ('online_no_show_limit', '2'::jsonb, 29)
  ) as t(key, def, ord)
$$;
revoke all on function public._booking_policy_defaults() from public, anon, authenticated;

-- 2. Values ------------------------------------------------------------------------------------------------------
create or replace function public._booking_policy_value_ok(p_key text, p_value jsonb)
returns boolean
language plpgsql
immutable
set search_path = ''
as $$
declare
  v jsonb;
  t text;
  s text;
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
  if t = 'string' then
    s := v #>> '{}';
  end if;

  return case p_key
    when 'policy' then s in ('fixed_time', 'mixed', 'period', 'booking_order', 'walk_in')
    when 'slot_minutes' then t = 'number' and n = trunc(n) and n between 5 and 480 and n % 5 = 0
    when 'period_max' then t = 'null' or (t = 'number' and n = trunc(n) and n between 1 and 500)
    when 'allow_over' then t = 'boolean'
    when 'walk_ins_between' then t = 'boolean'
    when 'over_max' then t = 'number' and n = trunc(n) and n between 1 and 50
    when 'late_after_min' then t = 'number' and n = trunc(n) and n between 0 and 240
    when 'follow_up_days' then t = 'number' and n = trunc(n) and n between 0 and 365
    when 'queue_rule' then s in ('first_due', 'booked_when_due', 'booked_always')
    when 'work_mode' then s in ('reception_all', 'doctor_records')
    when 'wait_limit_min' then t = 'number' and n = trunc(n) and n between 5 and 180
    when 'estimate_times' then t = 'boolean'
    when 'walk_in_cutoff_min' then t = 'number' and n = trunc(n) and n between 0 and 240 and n % 5 = 0
    when 'confirm_bookings' then s in ('none', 'day_before', 'same_day')
    when 'attendance_check' then t = 'boolean'
    when 'online_mode' then s in ('off', 'request', 'instant')
    when 'online_pick' then s in ('day', 'day_period', 'exact_time', 'queue_number')
    when 'online_cap' then t = 'null' or (t = 'number' and n = trunc(n) and n between 1 and 500)
    when 'online_share_pct' then t = 'number' and n = trunc(n) and n between 0 and 100
    when 'online_confirm' then s in ('instant', 'reception', 'wa_code')
    when 'online_ahead_days' then t = 'number' and n = trunc(n) and n between 1 and 90
    when 'online_min_notice_min' then t = 'number' and n = trunc(n) and n between 0 and 10080
    when 'online_who' then s in ('all', 'new', 'existing')
    when 'online_show_prices' then t = 'boolean'
    when 'online_request_hold' then t = 'boolean'
    when 'online_hold_counts' then s in ('capacity', 'online_share', 'outside')
    when 'online_hold_max' then t = 'null' or (t = 'number' and n = trunc(n) and n between 1 and 500)
    when 'online_hold_expire_min' then t = 'number' and n = trunc(n) and n between 15 and 10080
    when 'online_no_show_limit' then t = 'number' and n = trunc(n) and n between 0 and 20
    else false
  end;
end;
$$;
revoke all on function public._booking_policy_value_ok(text, jsonb) from public, anon, authenticated;

-- 3. The resolver at any node -----------------------------------------------------------------------------------
create or replace function public._resolve_booking_policy_node(
  p_org uuid, p_branch uuid, p_department uuid, p_doctor uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_object_agg(k.key, jsonb_build_object('v', coalesce(r.v, k.def), 'from', coalesce(r.lvl, 'default')))
  from public._booking_policy_defaults() k
  left join lateral (
    select s.value -> 'v' as v, s.level as lvl
    from public.booking_policy_settings s
    where s.org_id = p_org and s.key = k.key and s.deleted_at is null
      and (
        (s.level = 'doctor' and p_doctor is not null and s.doctor_id = p_doctor and k.key <> 'wait_limit_min'
         and (s.branch_id is null or s.branch_id = p_branch))
        or (s.level = 'department' and p_department is not null and k.key not in ('work_mode', 'wait_limit_min')
            and s.department_id = p_department
            and (s.branch_id is null or s.branch_id = p_branch))
        or (s.level = 'branch' and s.branch_id = p_branch)
        or s.level = 'institution'
      )
    order by case s.level when 'doctor' then 1 when 'department' then 3 when 'branch' then 5 else 6 end
             - case when s.level in ('doctor', 'department') and s.branch_id is not null then 1 else 0 end
    limit 1
  ) r on true
$$;
revoke all on function public._resolve_booking_policy_node(uuid, uuid, uuid, uuid) from public, anon, authenticated;

create or replace function public._resolve_booking_policy(p_org uuid, p_branch uuid, p_doctor uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select public._resolve_booking_policy_node(
    p_org, p_branch,
    (select d.department_id from public.doctors d where d.id = p_doctor and d.org_id = p_org),
    p_doctor)
$$;
revoke all on function public._resolve_booking_policy(uuid, uuid, uuid) from public, anon, authenticated;

-- 4. set_booking_policy: the online keys need booking.online_settings ---------------------------------------------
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
  if p_key like 'online\_%' and not public.has_permission(p_org, 'booking.online_settings') then
    raise exception using errcode = 'P0001', message = 'forbidden';
  end if;
  v_branches := public.my_role_limits(p_org) -> 'branch_ids';
  v_scoped := jsonb_typeof(v_branches) = 'array';

  if not exists (select 1 from public._booking_policy_defaults() d where d.key = p_key)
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

-- 5. Presets and the fit check ----------------------------------------------------------------------------------
-- The keys a preset sets (confirm is decided by apply_online_preset: an instant preset keeps wa_code).
create or replace function public._online_preset_keys(p_preset text)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select case p_preset
    when 'request' then '{"online_mode": "request", "online_pick": "day", "online_confirm": "reception"}'::jsonb
    when 'exact_time' then '{"online_mode": "instant", "online_pick": "exact_time", "online_confirm": "instant"}'::jsonb
    when 'queue' then '{"online_mode": "instant", "online_pick": "day_period", "online_confirm": "instant"}'::jsonb
    when 'day' then '{"online_mode": "instant", "online_pick": "day", "online_confirm": "instant"}'::jsonb
    when 'walk_in' then '{"online_mode": "off"}'::jsonb
  end
$$;
revoke all on function public._online_preset_keys(text) from public, anon, authenticated;

-- The preset a (mode, pick, confirm) matches, or `custom`.
create or replace function public._online_preset_of(p_mode text, p_pick text, p_confirm text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case
    when p_mode = 'off' then 'walk_in'
    when p_mode = 'request' and p_pick = 'day' and p_confirm = 'reception' then 'request'
    when p_mode = 'instant' and p_confirm in ('instant', 'wa_code') and p_pick = 'exact_time' then 'exact_time'
    when p_mode = 'instant' and p_confirm in ('instant', 'wa_code') and p_pick = 'day_period' then 'queue'
    when p_mode = 'instant' and p_confirm in ('instant', 'wa_code') and p_pick = 'day' then 'day'
    else 'custom'
  end
$$;
revoke all on function public._online_preset_of(text, text, text) from public, anon, authenticated;

-- Does the online way (mode, pick) fit how the doctor books (policy)? When it does not: why, and the way the public
-- flow uses instead. Reasons: `no_times` (the doctor gives no clock times), `needs_time` (the doctor books by clock
-- time), `walk_in_only` (the doctor takes no bookings ahead).
create or replace function public._online_fit(p_policy text, p_mode text, p_pick text)
returns jsonb
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_reason text;
  v_mode text := p_mode;
  v_pick text := p_pick;
begin
  if p_mode is distinct from 'off' then
    if p_pick = 'exact_time' and p_policy in ('period', 'booking_order') then
      v_reason := 'no_times'; v_pick := 'day_period';
    elsif p_pick = 'exact_time' and p_policy = 'walk_in' then
      v_reason := 'walk_in_only'; v_pick := 'day';
    elsif p_pick in ('day_period', 'queue_number') and p_policy = 'fixed_time' then
      v_reason := 'needs_time'; v_pick := 'exact_time';
    elsif p_pick in ('day_period', 'queue_number') and p_policy = 'walk_in' then
      v_reason := 'walk_in_only'; v_pick := 'day';
    elsif p_pick = 'day' and p_mode = 'instant' and p_policy in ('fixed_time', 'mixed') then
      v_reason := 'needs_time'; v_mode := 'request';
    end if;
  end if;
  return jsonb_build_object(
    'fits', v_reason is null, 'reason', v_reason, 'mode', v_mode, 'pick', v_pick,
    'preset', public._online_preset_of(v_mode, v_pick,
                case when v_mode = 'request' then 'reception' when v_mode = 'instant' then 'instant' end));
end;
$$;
revoke all on function public._online_fit(text, text, text) from public, anon, authenticated;

-- The (doctor, branch) pairs under one scope: active doctors, each in the branches they work in (all branches when
-- they list none), or only in p_branch when one is given.
create or replace function public._online_scope_doctors(
  p_org uuid, p_level text, p_branch uuid, p_department uuid, p_doctor uuid)
returns table (doctor_id uuid, doctor_name text, branch_id uuid)
language sql
stable
security definer
set search_path = ''
as $$
  select d.id, d.name, b.id
    from public.doctors d
    join public.branches b on b.org_id = d.org_id and b.is_active
   where d.org_id = p_org and d.deleted_at is null and d.is_active
     and (jsonb_typeof(d.branch_ids) is distinct from 'array' or jsonb_array_length(d.branch_ids) = 0
          or d.branch_ids ? b.id::text)
     and (p_branch is null or b.id = p_branch)
     and case p_level
           when 'department' then d.department_id = p_department
           when 'doctor' then d.id = p_doctor
           else true
         end
$$;
revoke all on function public._online_scope_doctors(uuid, text, uuid, uuid, uuid) from public, anon, authenticated;

-- Read: which doctors under the scope a preset would not fit, and what each falls back to. Writes nothing.
create or replace function public.online_preset_check(
  p_org uuid, p_level text, p_branch uuid, p_department uuid, p_doctor uuid, p_preset text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_keys jsonb := public._online_preset_keys(p_preset);
begin
  if public.my_member_id(p_org) is null or not public.has_permission(p_org, 'booking.settings') then
    raise exception using errcode = 'P0001', message = 'forbidden';
  end if;
  if v_keys is null then
    raise exception using errcode = 'P0001', message = 'bad_value';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object('doctor_id', x.doctor_id, 'name', x.doctor_name, 'branch_id', x.branch_id,
                                        'policy', x.policy) || x.fit
                     order by x.doctor_name)
      from (
        select s.doctor_id, s.doctor_name, s.branch_id, p.policy,
               public._online_fit(p.policy, v_keys ->> 'online_mode', v_keys ->> 'online_pick') as fit
          from public._online_scope_doctors(p_org, p_level, p_branch, p_department, p_doctor) s
          cross join lateral (
            select public._resolve_booking_policy(p_org, s.branch_id, s.doctor_id) #>> '{policy,v}' as policy) p
      ) x
     where not (x.fit ->> 'fits')::boolean), '[]'::jsonb);
end;
$$;
revoke all on function public.online_preset_check(uuid, text, uuid, uuid, uuid, text) from public, anon;
grant execute on function public.online_preset_check(uuid, text, uuid, uuid, uuid, text) to authenticated;

-- Write: one preset at one scope in one call (all keys or none). Answers how many rows changed and the doctors it
-- does not fit (with their fallback), so the app can say why.
create or replace function public.apply_online_preset(
  p_org uuid, p_level text, p_branch uuid, p_department uuid, p_doctor uuid, p_preset text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_keys jsonb := public._online_preset_keys(p_preset);
  v_now jsonb;
  v_changed int := 0;
  k text;
  v jsonb;
begin
  if public.my_member_id(p_org) is null or not public.has_permission(p_org, 'booking.settings')
     or not public.has_permission(p_org, 'booking.online_settings') then
    raise exception using errcode = 'P0001', message = 'forbidden';
  end if;
  if v_keys is null then
    raise exception using errcode = 'P0001', message = 'bad_value';
  end if;
  perform public._licence_assert_write(p_org, now());

  -- WhatsApp code stays on when the clinic turned it on here; no preset turns it on (FR-035).
  if v_keys ->> 'online_confirm' = 'instant' then
    v_now := public._resolve_booking_policy_node(p_org, p_branch,
               case when p_level = 'department' then p_department
                    when p_level = 'doctor' then (select d.department_id from public.doctors d where d.id = p_doctor)
               end,
               case when p_level = 'doctor' then p_doctor end);
    if v_now #>> '{online_confirm,v}' = 'wa_code' then
      v_keys := v_keys - 'online_confirm';
    end if;
  end if;

  for k, v in select * from jsonb_each(v_keys) loop
    v_changed := v_changed + (public.set_booking_policy(p_org, p_level, p_branch, p_department, p_doctor, k, v)
                              ->> 'changed')::int;
  end loop;

  return jsonb_build_object(
    'changed', v_changed, 'preset', p_preset,
    'misfits', coalesce((
      select jsonb_agg(jsonb_build_object('doctor_id', x.doctor_id, 'name', x.doctor_name, 'branch_id', x.branch_id,
                                          'policy', x.r #>> '{policy,v}') || x.fit order by x.doctor_name)
        from (
          select s.*, r, public._online_fit(r #>> '{policy,v}', r #>> '{online_mode,v}', r #>> '{online_pick,v}') as fit
            from public._online_scope_doctors(p_org, p_level, p_branch, p_department, p_doctor) s
            cross join lateral public._resolve_booking_policy(p_org, s.branch_id, s.doctor_id) as r
        ) x
       where not (x.fit ->> 'fits')::boolean), '[]'::jsonb));
end;
$$;
revoke all on function public.apply_online_preset(uuid, text, uuid, uuid, uuid, text) from public, anon;
grant execute on function public.apply_online_preset(uuid, text, uuid, uuid, uuid, text) to authenticated;

-- 6. The read for one doctor (the public booking flow and the app) -------------------------------------------------
-- {doctor_id, branch_id, policy, offered, preset, keys: {online_*: {v, from}}, fit: {fits, reason, mode, pick,
--  preset}, effective: {mode, pick, confirm}}. `from` is doctor | department | branch | institution | default.
-- `offered`: the doctor is active, shown online and the effective mode is not off. Members of the clinic and the
-- service role (the Worker) may read it.
create or replace function public.online_booking_settings(p_org uuid, p_doctor uuid, p_branch uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  d record;
  v_branch uuid := p_branch;
  r jsonb;
  v_keys jsonb;
  v_fit jsonb;
  v_confirm text;
begin
  if coalesce((select auth.role()), '') <> 'service_role' and public.my_member_id(p_org) is null then
    raise exception using errcode = 'P0001', message = 'forbidden';
  end if;
  select x.id, x.is_active, x.shown_online, x.branch_ids, x.deleted_at into d
    from public.doctors x where x.id = p_doctor and x.org_id = p_org;
  if d.id is null then
    raise exception using errcode = 'P0001', message = 'not_found';
  end if;
  if v_branch is null then
    select b.id into v_branch from public.branches b
     where b.org_id = p_org and b.is_active
       and (jsonb_typeof(d.branch_ids) is distinct from 'array' or jsonb_array_length(d.branch_ids) = 0
            or d.branch_ids ? b.id::text)
     order by b.created_at limit 1;
  end if;

  r := public._resolve_booking_policy(p_org, v_branch, p_doctor);
  select jsonb_object_agg(e.key, e.value) into v_keys from jsonb_each(r) e where e.key like 'online\_%';
  v_fit := public._online_fit(r #>> '{policy,v}', r #>> '{online_mode,v}', r #>> '{online_pick,v}');
  v_confirm := case
    when v_fit ->> 'mode' = 'request' then 'reception'
    when v_fit ->> 'mode' = 'off' then null
    else r #>> '{online_confirm,v}' end;

  return jsonb_build_object(
    'doctor_id', p_doctor, 'branch_id', v_branch, 'policy', r #>> '{policy,v}',
    'offered', d.is_active and d.deleted_at is null and coalesce(d.shown_online, true) and v_fit ->> 'mode' <> 'off',
    'preset', public._online_preset_of(r #>> '{online_mode,v}', r #>> '{online_pick,v}', r #>> '{online_confirm,v}'),
    'keys', v_keys,
    'fit', v_fit,
    'effective', jsonb_build_object('mode', v_fit ->> 'mode', 'pick', v_fit ->> 'pick', 'confirm', v_confirm));
end;
$$;
revoke all on function public.online_booking_settings(uuid, uuid, uuid) from public, anon;
grant execute on function public.online_booking_settings(uuid, uuid, uuid) to authenticated, service_role;
