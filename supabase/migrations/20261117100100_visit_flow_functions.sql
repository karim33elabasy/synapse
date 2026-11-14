-- Visit flow (specs/visit-flow/plan.md §4): merge_row writes the new follow-up columns; set_clinic_rules accepts
-- booking.follow_up and the new `visit` settings (both merged one level deep); audit_log learns
-- visit_kind_overridden, which reception at the queue (queue.manage) may also write for a walk-in.

-- A follow-up policy object: {mode, days, fee, max_free}, every key optional (specs/visit-flow §3).
create or replace function public.follow_up_policy_ok(p jsonb)
returns boolean
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_k text;
begin
  if p is null or jsonb_typeof(p) = 'null' then
    return true;
  end if;
  if jsonb_typeof(p) <> 'object' then
    return false;
  end if;
  for v_k in select jsonb_object_keys(p) loop
    if v_k not in ('mode', 'days', 'fee', 'max_free') then
      return false;
    end if;
  end loop;
  return (not p ? 'mode' or coalesce((p ->> 'mode') = any (array['auto', 'doctor_decides', 'none']), false))
    and (not p ? 'fee' or coalesce((p ->> 'fee') = any (array['free', 'paid']), false))
    and (not p ? 'days' or (jsonb_typeof(p -> 'days') = 'number' and (p ->> 'days') ~ '^[0-9]{1,3}$'
                            and (p ->> 'days')::int <= 365))
    and (not p ? 'max_free' or jsonb_typeof(p -> 'max_free') = 'null'
         or (jsonb_typeof(p -> 'max_free') = 'number' and (p ->> 'max_free') ~ '^[0-9]{1,2}$'
             and (p ->> 'max_free')::int <= 20));
end;
$$;

revoke all on function public.follow_up_policy_ok(jsonb) from public, anon;
grant execute on function public.follow_up_policy_ok(jsonb) to authenticated;

-- A specialty's own follow-up policy must have the same shape.
alter table public.departments
  add constraint departments_follow_up_shape check (public.follow_up_policy_ok(follow_up));

create or replace function public.merge_row(
  p_table text,
  p_id uuid,
  p_op text,
  p_data jsonb,
  p_device_ts timestamptz
)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_cols text[];
  v_perm text;
  v_eff timestamptz := least(coalesce(p_device_ts, now()), now());
  v_org uuid;
  v_member uuid;
  v_found boolean;
  v_key text;
  v_text text;
  v_i integer;
  v_inserted integer;
  v_present text[];
  v_times jsonb := '{}'::jsonb;
  v_applied jsonb := '{}'::jsonb;
  v_set text;
  v_insert_cols text;
  v_insert_vals text;
  v_fk_cols text[] := array['department_id', 'item_id', 'doctor_id', 'branch_id', 'schedule_id', 'device_id',
    'contact_id', 'appointment_id', 'visit_id'];
  v_fk_tables text[] := array['departments', 'catalog_items', 'doctors', 'branches', 'doctor_schedules', 'devices',
    'contacts', 'appointments', 'visits'];
  v_exists boolean;
  v_keys text[];
begin
  if p_op is null or p_op not in ('PUT', 'PATCH') then
    raise exception 'invalid_op' using errcode = 'P0001';
  end if;
  if p_data is null or jsonb_typeof(p_data) <> 'object' then
    raise exception 'invalid_op' using errcode = 'P0001';
  end if;

  -- The whitelist: writable columns and the permission that writes them.
  v_cols := case p_table
    when 'departments' then array['name', 'name_i18n', 'color_index', 'preset_key', 'is_active',
      'follow_up', 'deleted_at', 'updated_at', 'device_id']
    when 'catalog_items' then array['department_id', 'kind', 'service_type', 'name', 'name_i18n',
      'code', 'duration_min', 'default_price_minor', 'preset_key', 'is_active', 'deleted_at',
      'updated_at', 'device_id']
    when 'item_prices' then array['item_id', 'branch_id', 'doctor_id', 'price_minor', 'deleted_at',
      'updated_at', 'device_id']
    when 'doctors' then array['name', 'title', 'department_id', 'phone_e164', 'notes', 'branch_ids',
      'offers_all_of_specialty', 'is_active', 'deleted_at', 'updated_at', 'device_id']
    when 'doctor_services' then array['doctor_id', 'item_id', 'rule', 'deleted_at', 'updated_at',
      'device_id']
    when 'doctor_schedules' then array['doctor_id', 'kind', 'valid_from', 'valid_to', 'label',
      'deleted_at', 'updated_at', 'device_id']
    when 'doctor_periods' then array['schedule_id', 'doctor_id', 'branch_id', 'weekday', 'starts',
      'ends', 'room', 'label', 'deleted_at', 'updated_at', 'device_id']
    when 'doctor_booking_settings' then array['doctor_id', 'mode', 'queue_rule', 'default_minutes',
      'max_per_period', 'allow_over', 'late_after_min', 'follow_up_days', 'follow_up_mode', 'follow_up_fee',
      'follow_up_max_free', 'deleted_at', 'updated_at', 'device_id']
    when 'appointments' then array['branch_id', 'doctor_id', 'contact_id', 'item_id', 'kind', 'source',
      'date', 'starts', 'ends', 'status', 'cancel_reason_code', 'cancel_reason_text', 'confirm_state',
      'confirm_at', 'confirm_by', 'notes', 'follow_up_of', 'kind_suggested', 'deleted_at', 'updated_at',
      'device_id']
    when 'payment_methods' then array['code', 'kind', 'name_i18n', 'needs_reference', 'sort', 'is_active',
      'deleted_at', 'updated_at', 'device_id']
    when 'cash_accounts' then array['branch_id', 'kind', 'name_i18n', 'device_id', 'is_active',
      'deleted_at', 'updated_at']
    when 'visits' then array['contact_id', 'branch_id', 'doctor_id', 'department_id', 'appointment_id',
      'visited_at', 'notes', 'follow_up_until', 'follow_up_fee', 'deleted_at', 'updated_at', 'device_id']
    when 'visit_items' then array['visit_id', 'item_id', 'kind', 'qty', 'site', 'notes', 'deleted_at',
      'updated_at', 'device_id']
    when 'queue_tickets' then array['appointment_id', 'branch_id', 'doctor_id', 'contact_id', 'date',
      'ticket_no', 'due_key', 'urgent', 'booked_on_time', 'pinned', 'status', 'arrived_at', 'called_at',
      'in_room_at', 'done_at', 'deleted_at', 'updated_at', 'device_id']
    else null
  end;
  if v_cols is null then
    raise exception 'invalid_op' using errcode = 'P0001';
  end if;
  v_perm := case
    when p_table in ('departments', 'catalog_items', 'item_prices') then 'catalog.manage'
    when p_table = 'appointments' then 'appointments.manage'
    when p_table = 'queue_tickets' then 'queue.manage'
    when p_table in ('payment_methods', 'cash_accounts') then 'settings.clinic'
    when p_table in ('visits', 'visit_items') then 'visits.record'
    else 'doctors.manage' end;

  -- The organization is the existing row's, or the one the app names for a new row.
  execute format('select org_id from public.%I where id = $1', p_table)
    into v_org using p_id;
  v_org := coalesce(v_org, nullif(p_data ->> 'org_id', '')::uuid);
  if v_org is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  -- The actor is the caller's own member in that clinic, never a value the app sends.
  v_member := public.my_member_id(v_org);
  if v_member is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_data ? 'updated_by' and nullif(p_data ->> 'updated_by', '')::uuid is distinct from v_member then
    raise exception 'actor_mismatch' using errcode = 'P0001';
  end if;

  if p_table = 'cash_accounts' and p_data ->> 'kind' = 'drawer'
     and exists (select 1 from public.member_devices md
                 where md.org_id = v_org and md.member_id = v_member
                   and md.device_id = nullif(p_data ->> 'device_id', '')::uuid)
     and public.has_permission(v_org, 'cash.manage') then
    null; -- the drawer of a PC this member is enrolled on
  elsif not public.has_permission(v_org, v_perm) then
    -- Reception work at the queue (queue.manage) may move an appointment along its day without
    -- appointments.manage: change only its status (never to cancelled), or add a walk-in.
    if not (p_table = 'appointments' and public.has_permission(v_org, 'queue.manage')) then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
    execute 'select exists (select 1 from public.appointments where id = $1)' into v_exists using p_id;
    select coalesce(array_agg(k), '{}'::text[]) into v_keys
      from jsonb_object_keys(p_data) as k where k not in ('id', 'org_id', 'updated_by');
    if v_exists then
      if not (v_keys <@ array['status', 'updated_at', 'device_id']
              and coalesce(p_data ->> 'status', 'booked') <> 'cancelled') then
        raise exception 'not_allowed' using errcode = 'P0001';
      end if;
    elsif coalesce(p_data ->> 'kind', '') <> 'walk_in' then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
  end if;

  -- Every row the data points at must belong to the same clinic.
  for v_i in 1 .. array_length(v_fk_cols, 1) loop
    if p_data ? v_fk_cols[v_i] and nullif(p_data ->> v_fk_cols[v_i], '') is not null then
      execute format(
        'select exists (select 1 from public.%I where id = $1 and org_id = $2)', v_fk_tables[v_i])
        into v_found using (p_data ->> v_fk_cols[v_i])::uuid, v_org;
      if not v_found then
        raise exception 'not_allowed' using errcode = 'P0001';
      end if;
    end if;
  end loop;
  if p_data ? 'branch_ids' and jsonb_typeof(p_data -> 'branch_ids') = 'array' then
    for v_text in select jsonb_array_elements_text(p_data -> 'branch_ids') loop
      execute 'select exists (select 1 from public.branches where id = $1 and org_id = $2)'
        into v_found using v_text::uuid, v_org;
      if not v_found then
        raise exception 'not_allowed' using errcode = 'P0001';
      end if;
    end loop;
  end if;

  select coalesce(array_agg(c order by array_position(v_cols, c)), '{}'::text[])
    into v_present from unnest(v_cols) as c where p_data ? c;

  execute format('select exists (select 1 from public.%I where id = $1)', p_table)
    into v_found using p_id;

  if not v_found then
    -- New row: every column the app sent gets the incoming time.
    select coalesce(jsonb_object_agg(c, to_jsonb(v_eff)), '{}'::jsonb)
      into v_times from unnest(v_present) as c;
    select string_agg(format('%I', c), ', '), string_agg(format('r.%I', c), ', ')
      into v_insert_cols, v_insert_vals from unnest(v_present) as c;
    execute format(
      'insert into public.%1$I (id, org_id, created_by, updated_by, field_times%2$s) '
      'select $1, $2, $3, $3, $4%3$s from jsonb_populate_record(null::public.%1$I, $5) as r '
      'on conflict (id) do nothing',
      p_table,
      case when v_insert_cols is null then '' else ', ' || v_insert_cols end,
      case when v_insert_vals is null then '' else ', ' || v_insert_vals end)
      using p_id, v_org, v_member, v_times, p_data;
    get diagnostics v_inserted = row_count;
    if v_inserted = 0 then
      -- Another upload created the same row a moment ago: merge into it below.
      v_found := true;
    end if;
  end if;

  if v_found then
    -- Existing row (or the one a concurrent upload just created): field-level merge.
    execute format('select field_times from public.%I where id = $1 for update', p_table)
      into v_times using p_id;

    foreach v_key in array v_present loop
      if v_times ->> v_key is null or v_eff >= (v_times ->> v_key)::timestamptz then
        v_applied := v_applied || jsonb_build_object(v_key, p_data -> v_key);
        v_times := v_times || jsonb_build_object(v_key, to_jsonb(v_eff));
      end if;
    end loop;

    if v_applied <> '{}'::jsonb then
      select string_agg(format('%1$I = r.%1$I', k), ', ') into v_set
        from jsonb_object_keys(v_applied) as k;
      execute format(
        'update public.%1$I t set %2$s, updated_by = $2, field_times = $3 '
        'from jsonb_populate_record(null::public.%1$I, $4) as r where t.id = $1',
        p_table, v_set)
        using p_id, v_member, v_times, v_applied;
    end if;
  end if;

  -- The searchable text is always rebuilt from the stored row.
  if p_table = 'catalog_items' then
    update public.catalog_items c
    set search_text = public.catalog_search_text(c.name, c.name_i18n, c.code)
    where c.id = p_id;
  elsif p_table = 'doctors' then
    update public.doctors d
    set search_text = btrim(public.search_normalize(d.name) || ' '
      || regexp_replace(coalesce(d.phone_e164, ''), '\D', '', 'g'))
    where d.id = p_id;
  end if;

  if p_table = 'cash_accounts' and exists (
      select 1 from public.cash_accounts a
      where a.id = p_id and exists (
        select 1 from jsonb_each_text(a.name_i18n) e where char_length(e.value) not between 1 and 60)) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;

  if p_table = 'payment_methods' then
    if exists (
      select 1 from public.payment_methods m
      where m.id = p_id and exists (
        select 1 from jsonb_each_text(m.name_i18n) e
        where char_length(e.value) not between 1 and 40)) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if not exists (select 1 from public.payment_methods m
                   where m.org_id = v_org and m.kind = 'cash' and m.is_active and m.deleted_at is null) then
      raise exception 'last_cash_method' using errcode = 'P0001';
    end if;
  end if;

  return now();
end;
$$;

revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;

create or replace function public.set_clinic_rules(p_org uuid, p_patch jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_member uuid := public.my_member_id(p_org);
  v_key text;
  v_old jsonb;
  v_new jsonb;
  v_item jsonb;
  v_list text;
  v_current_currency text;
  v_tz text;
  v_cur text;
  v_bk text;
  v_mk text;
  v_settings jsonb;
  v_brand jsonb;
begin
  if v_member is null or not public.has_permission(p_org, 'settings.clinic') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_patch is null or jsonb_typeof(p_patch) <> 'object' then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;

  for v_key in select jsonb_object_keys(p_patch) loop
    if v_key not in ('country', 'week_start', 'clock', 'booking', 'reasons', 'timezone', 'currency', 'money', 'brand', 'cash', 'visit') then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
  end loop;

  if p_patch ? 'country' and (jsonb_typeof(p_patch -> 'country') <> 'string'
      or (p_patch ->> 'country') !~ '^[A-Z]{2}$') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  if p_patch ? 'week_start' and (jsonb_typeof(p_patch -> 'week_start') <> 'number'
      or (p_patch ->> 'week_start') !~ '^[1-7]$') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  if p_patch ? 'clock' and not coalesce((p_patch ->> 'clock') = any (array['12h', '24h']), false) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;

  if p_patch ? 'booking' then
    if jsonb_typeof(p_patch -> 'booking') <> 'object' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    for v_bk in select jsonb_object_keys(p_patch -> 'booking') loop
      if v_bk not in ('mode', 'queue_rule', 'default_minutes', 'max_per_period', 'allow_over',
                      'late_after_min', 'follow_up_days', 'follow_up') then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
    end loop;
    v_item := p_patch -> 'booking';
    if v_item ? 'mode' and not coalesce((v_item ->> 'mode') = any (array['fixed_time', 'walk_in', 'mixed']), false) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'queue_rule' and not coalesce((v_item ->> 'queue_rule') = any (array['first_due', 'booked_when_due', 'booked_always']), false) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'default_minutes' and (jsonb_typeof(v_item -> 'default_minutes') <> 'number'
        or (v_item ->> 'default_minutes')::numeric not between 5 and 480
        or (v_item ->> 'default_minutes')::numeric % 5 <> 0) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'max_per_period' and jsonb_typeof(v_item -> 'max_per_period') <> 'null'
        and (jsonb_typeof(v_item -> 'max_per_period') <> 'number'
             or (v_item ->> 'max_per_period')::numeric not between 1 and 500) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'allow_over' and jsonb_typeof(v_item -> 'allow_over') <> 'boolean' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'late_after_min' and (jsonb_typeof(v_item -> 'late_after_min') <> 'number'
        or (v_item ->> 'late_after_min')::numeric not between 0 and 240) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'follow_up_days' and (jsonb_typeof(v_item -> 'follow_up_days') <> 'number'
        or (v_item ->> 'follow_up_days')::numeric not between 0 and 365) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'follow_up' and not public.follow_up_policy_ok(v_item -> 'follow_up') then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
  end if;

  if p_patch ? 'visit' then
    v_item := p_patch -> 'visit';
    if jsonb_typeof(v_item) <> 'object' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    for v_mk in select jsonb_object_keys(v_item) loop
      if v_mk not in ('diagnosis', 'ask_next_appointment', 'book_by') then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
    end loop;
    if v_item ? 'diagnosis' and not coalesce((v_item ->> 'diagnosis') = any (array['off', 'ask', 'required']), false) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'ask_next_appointment' and jsonb_typeof(v_item -> 'ask_next_appointment') <> 'boolean' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'book_by' and not coalesce((v_item ->> 'book_by') = any (array['both', 'doctor', 'specialty']), false) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
  end if;

  if p_patch ? 'reasons' then
    if jsonb_typeof(p_patch -> 'reasons') <> 'object' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    for v_list in select jsonb_object_keys(p_patch -> 'reasons') loop
      if v_list not in ('move', 'cancel', 'discount', 'void', 'refund') or jsonb_typeof(p_patch -> 'reasons' -> v_list) <> 'array' then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
      for v_item in select jsonb_array_elements(p_patch -> 'reasons' -> v_list) loop
        if jsonb_typeof(v_item) <> 'object'
            or jsonb_typeof(v_item -> 'code') is distinct from 'string'
            or (v_item ->> 'code') !~ '^[a-z0-9_]{1,40}$' then
          raise exception 'invalid_value' using errcode = 'P0001';
        end if;
        -- An owner-added reason (code starts with c_) carries its own words in both languages.
        if (v_item ->> 'code') like 'c\_%' and (
            jsonb_typeof(v_item -> 'text') is distinct from 'object'
            or char_length(coalesce(v_item -> 'text' ->> 'ar', '')) not between 1 and 60
            or char_length(coalesce(v_item -> 'text' ->> 'en', '')) not between 1 and 60) then
          raise exception 'invalid_value' using errcode = 'P0001';
        end if;
        if v_item ? 'hidden' and jsonb_typeof(v_item -> 'hidden') <> 'boolean' then
          raise exception 'invalid_value' using errcode = 'P0001';
        end if;
      end loop;
    end loop;
  end if;

  if p_patch ? 'money' then
    if jsonb_typeof(p_patch -> 'money') <> 'object' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    v_item := p_patch -> 'money';
    for v_mk in select jsonb_object_keys(v_item) loop
      if v_mk not in ('fee_due', 'ask_collect_on_arrival', 'print_slip_on_arrival', 'round_minor', 'paper',
                      'copies', 'receipt_header', 'receipt_footer', 'show_balance', 'show_list_price') then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
    end loop;
    if v_item ? 'fee_due' and not coalesce((v_item ->> 'fee_due') = any (array['on_visit', 'on_arrival']), false) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'paper' and not coalesce((v_item ->> 'paper') = any (array['A5', 'A4']), false) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'round_minor' and (jsonb_typeof(v_item -> 'round_minor') <> 'number'
        or (v_item ->> 'round_minor') not in ('1', '50', '100', '500')) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'copies' and (jsonb_typeof(v_item -> 'copies') <> 'number'
        or (v_item ->> 'copies') not in ('1', '2')) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    foreach v_mk in array array['ask_collect_on_arrival', 'print_slip_on_arrival', 'show_balance', 'show_list_price'] loop
      if v_item ? v_mk and jsonb_typeof(v_item -> v_mk) <> 'boolean' then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
    end loop;
    foreach v_mk in array array['receipt_header', 'receipt_footer'] loop
      if v_item ? v_mk and (jsonb_typeof(v_item -> v_mk) <> 'object'
          or char_length(coalesce(v_item -> v_mk ->> 'ar', '')) > 200
          or char_length(coalesce(v_item -> v_mk ->> 'en', '')) > 200) then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
    end loop;
  end if;

  if p_patch ? 'cash' then
    v_item := p_patch -> 'cash';
    if jsonb_typeof(v_item) <> 'object' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    for v_mk in select jsonb_object_keys(v_item) loop
      if v_mk not in ('difference_threshold_minor', 'require_open_day', 'day_change_hour', 'float_minor',
                      'count_helper', 'hidden_denominations', 'print_closing', 'check_methods', 'today_home') then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
    end loop;
    if v_item ? 'difference_threshold_minor' and (jsonb_typeof(v_item -> 'difference_threshold_minor') <> 'number'
        or (v_item ->> 'difference_threshold_minor') !~ '^[0-9]{1,12}$') then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'float_minor' and jsonb_typeof(v_item -> 'float_minor') <> 'null'
        and (jsonb_typeof(v_item -> 'float_minor') <> 'number' or (v_item ->> 'float_minor') !~ '^[0-9]{1,12}$') then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'day_change_hour' and (jsonb_typeof(v_item -> 'day_change_hour') <> 'number'
        or (v_item ->> 'day_change_hour') !~ '^[0-6]$') then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    foreach v_mk in array array['require_open_day', 'count_helper', 'print_closing'] loop
      if v_item ? v_mk and jsonb_typeof(v_item -> v_mk) <> 'boolean' then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
    end loop;
    if v_item ? 'hidden_denominations' and (jsonb_typeof(v_item -> 'hidden_denominations') <> 'array'
        or exists (select 1 from jsonb_array_elements(v_item -> 'hidden_denominations') e
                   where jsonb_typeof(e) <> 'number')) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'check_methods' and (jsonb_typeof(v_item -> 'check_methods') <> 'array'
        or exists (select 1 from jsonb_array_elements(v_item -> 'check_methods') e
                   where jsonb_typeof(e) <> 'string'
                      or (e #>> '{}') not in ('cash', 'card', 'transfer', 'wallet', 'other'))) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'today_home' and not coalesce((v_item ->> 'today_home') = any (array['receptionists', 'everyone']), false) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
  end if;

  if p_patch ? 'brand' then
    v_item := p_patch -> 'brand';
    if jsonb_typeof(v_item) <> 'object' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    for v_mk in select jsonb_object_keys(v_item) loop
      if v_mk not in ('logo_path', 'logo_version', 'phone', 'address') then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
    end loop;
    if v_item ? 'logo_path' and jsonb_typeof(v_item -> 'logo_path') <> 'null'
        and (jsonb_typeof(v_item -> 'logo_path') <> 'string'
             or (v_item ->> 'logo_path') !~ ('^' || p_org::text || '/logo\.(png|jpg|jpeg)$')) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'logo_version' and (jsonb_typeof(v_item -> 'logo_version') <> 'number'
        or (v_item ->> 'logo_version') !~ '^[0-9]{1,15}$') then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'phone' and (jsonb_typeof(v_item -> 'phone') <> 'string'
        or char_length(v_item ->> 'phone') > 40) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'address' and (jsonb_typeof(v_item -> 'address') <> 'object'
        or char_length(coalesce(v_item -> 'address' ->> 'ar', '')) > 200
        or char_length(coalesce(v_item -> 'address' ->> 'en', '')) > 200) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
  end if;

  if p_patch ? 'timezone' then
    v_tz := p_patch ->> 'timezone';
    if v_tz is null or not exists (select 1 from pg_catalog.pg_timezone_names where name = v_tz) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
  end if;

  select o.currency into v_current_currency from public.organizations o where o.id = p_org for update;
  if p_patch ? 'currency' then
    v_cur := p_patch ->> 'currency';
    if v_cur is null or v_cur !~ '^[A-Z]{3}$' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_cur <> coalesce(v_current_currency, '') and (
        exists (select 1 from public.catalog_items ci where ci.org_id = p_org and ci.default_price_minor is not null)
        or exists (select 1 from public.item_prices ip where ip.org_id = p_org)
        or exists (select 1 from public.price_changes pc where pc.org_id = p_org)) then
      raise exception 'currency_locked' using errcode = 'P0001';
    end if;
  end if;

  select o.settings, o.brand into v_old, v_brand from public.organizations o where o.id = p_org;
  v_settings := v_old || (p_patch - 'timezone' - 'currency' - 'reasons' - 'money' - 'brand' - 'cash' - 'visit' - 'booking');
  if p_patch ? 'reasons' then
    v_settings := jsonb_set(v_settings, '{reasons}',
      coalesce(v_old -> 'reasons', '{}'::jsonb) || (p_patch -> 'reasons'));
  end if;
  if p_patch ? 'money' then
    v_settings := jsonb_set(v_settings, '{money}',
      coalesce(v_old -> 'money', '{}'::jsonb) || (p_patch -> 'money'));
  end if;
  if p_patch ? 'booking' then
    v_settings := jsonb_set(v_settings, '{booking}',
      coalesce(v_old -> 'booking', '{}'::jsonb) || (p_patch -> 'booking'));
  end if;
  if p_patch ? 'visit' then
    v_settings := jsonb_set(v_settings, '{visit}',
      coalesce(v_old -> 'visit', '{}'::jsonb) || (p_patch -> 'visit'));
  end if;
  if p_patch ? 'cash' then
    v_settings := jsonb_set(v_settings, '{cash}',
      coalesce(v_old -> 'cash', '{}'::jsonb) || (p_patch -> 'cash'));
  end if;
  update public.organizations
  set settings = v_settings,
      brand = case when p_patch ? 'brand' then v_brand || (p_patch -> 'brand') else brand end,
      timezone = coalesce(v_tz, timezone),
      currency = coalesce(v_cur, currency)
  where id = p_org
  returning settings into v_new;

  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff)
  values (p_org, v_member, 'organizations', p_org,
          case when p_patch ? 'cash' then 'cash_settings_changed'
               when p_patch ? 'money' or p_patch ? 'brand' then 'money_settings_changed'
               else 'clinic_rules_changed' end,
          jsonb_build_object('patch', p_patch, 'from_settings', v_old));
  return v_new;
end;
$$;

revoke all on function public.set_clinic_rules(uuid, jsonb) from public, anon;
grant execute on function public.set_clinic_rules(uuid, jsonb) to authenticated;

alter table public.audit_log drop constraint audit_log_action_check;
alter table public.audit_log add constraint audit_log_action_check check (action in (
  'member_created', 'password_reset', 'member_disabled', 'member_enabled', 'role_changed',
  'device_registered', 'idle_lock_changed', 'sync_change_discarded',
  'department_changed', 'item_changed', 'doctor_changed', 'period_changed', 'period_ended',
  'schedule_changed',
  'queue_moved', 'queue_urgent', 'queue_arrival_undone', 'appointment_cancelled',
  'appointment_rescheduled', 'appointment_no_show', 'booking_settings_changed',
  'clinic_rules_changed',
  'visit_changed', 'price_typed', 'price_edited', 'discount_given', 'invoice_voided',
  'payment_refunded', 'payment_method_changed', 'money_settings_changed', 'role_money_changed',
  'review_accepted', 'review_reversed', 'void_duplicate',
  'cash_day_opened', 'cash_day_closed', 'cash_transfer_made', 'cash_transfer_reversed',
  'cash_settings_changed', 'diagnosis_changed', 'visit_kind_overridden'));

drop policy audit_log_insert on public.audit_log;

create policy audit_log_insert on public.audit_log
  for insert to authenticated
  with check (
    org_id in (select public.my_org_ids())
    and actor_member_id = public.my_member_id(org_id)
    and updated_by = public.my_member_id(org_id)
    and (action <> 'sync_change_discarded' or public.has_permission(org_id, 'sync.discard'))
    and (entity not in ('departments', 'catalog_items') or public.has_permission(org_id, 'catalog.manage'))
    and (entity not in ('doctors', 'doctor_periods', 'doctor_schedules', 'doctor_booking_settings')
         or public.has_permission(org_id, 'doctors.manage'))
    and (entity <> 'appointments' or public.has_permission(org_id, 'appointments.manage')
         or (action = 'visit_kind_overridden' and public.has_permission(org_id, 'queue.manage')))
    and (entity <> 'queue_tickets' or public.has_permission(org_id, 'queue.manage'))
    and (entity <> 'visits' or public.has_permission(org_id, 'visits.record'))
    and (entity <> 'payment_methods' or public.has_permission(org_id, 'settings.clinic'))
    and (entity not in ('invoices', 'payments')
         or (case
               when action = 'invoice_voided' then public.has_permission(org_id, 'billing.void')
               when action = 'payment_refunded' then public.has_permission(org_id, 'billing.refund')
               when action in ('price_typed', 'price_edited', 'discount_given')
                 then public.has_permission(org_id, 'visits.record')
               else public.has_permission(org_id, 'billing.collect') end))
    and (entity not in ('cash_days', 'cash_day_closings', 'cash_transfers')
         or public.has_permission(org_id, 'cash.manage'))
    and (entity <> 'cash_accounts'
         or public.has_permission(org_id, 'settings.clinic') or public.has_permission(org_id, 'cash.manage'))
    and entity not in ('invoice_voids', 'review_flags', 'roles')
  );
