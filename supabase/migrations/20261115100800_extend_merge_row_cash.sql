-- merge_row for the cash day (specs/006 data-model §2): whitelists cash_accounts (settings.clinic; a PC's own
-- drawer may be written with cash.manage). Earlier whitelists (money, visits) are kept as they were.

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
      'deleted_at', 'updated_at', 'device_id']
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
      'max_per_period', 'allow_over', 'late_after_min', 'follow_up_days', 'deleted_at', 'updated_at',
      'device_id']
    when 'appointments' then array['branch_id', 'doctor_id', 'contact_id', 'item_id', 'kind', 'source',
      'date', 'starts', 'ends', 'status', 'cancel_reason_code', 'cancel_reason_text', 'confirm_state',
      'confirm_at', 'confirm_by', 'notes', 'deleted_at', 'updated_at', 'device_id']
    when 'payment_methods' then array['code', 'kind', 'name_i18n', 'needs_reference', 'sort', 'is_active',
      'deleted_at', 'updated_at', 'device_id']
    when 'cash_accounts' then array['branch_id', 'kind', 'name_i18n', 'device_id', 'is_active',
      'deleted_at', 'updated_at']
    when 'visits' then array['contact_id', 'branch_id', 'doctor_id', 'department_id', 'appointment_id',
      'visited_at', 'notes', 'deleted_at', 'updated_at', 'device_id']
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
