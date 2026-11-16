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
  v_ap jsonb;
  v_rk text;
begin
  if v_member is null or not public.has_permission(p_org, 'settings.clinic') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_patch is null or jsonb_typeof(p_patch) <> 'object' then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;

  for v_key in select jsonb_object_keys(p_patch) loop
    if v_key not in ('country', 'week_start', 'clock', 'booking', 'reasons', 'timezone', 'currency', 'money', 'brand', 'cash', 'visit', 'approvals') then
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

  if p_patch ? 'approvals' then
    v_ap := p_patch -> 'approvals';
    if jsonb_typeof(v_ap) <> 'object' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    for v_rk in select jsonb_object_keys(v_ap) loop
      if v_rk not in ('expiry', 'expiry_hours', 'mode', 'audit_visibility', 'days_back_mode',
                      'weekly_off_days', 'discount_limit_mode', 'new_role_defaults') then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
    end loop;
    if v_ap ? 'expiry' and (v_ap ->> 'expiry') not in ('day_change', 'after_hours') then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_ap ? 'expiry_hours' and jsonb_typeof(v_ap -> 'expiry_hours') <> 'null' and (
        jsonb_typeof(v_ap -> 'expiry_hours') <> 'number'
        or (v_ap ->> 'expiry_hours')::numeric <> trunc((v_ap ->> 'expiry_hours')::numeric)
        or (v_ap ->> 'expiry_hours')::numeric < 1 or (v_ap ->> 'expiry_hours')::numeric > 720) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if (v_ap ->> 'expiry') = 'after_hours' and (not v_ap ? 'expiry_hours' or jsonb_typeof(v_ap -> 'expiry_hours') = 'null') then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_ap ? 'mode' and (v_ap ->> 'mode') not in ('both', 'pin_only', 'remote_only') then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_ap ? 'audit_visibility' and (v_ap ->> 'audit_visibility') not in ('by_permission', 'owner_only') then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_ap ? 'days_back_mode' and (v_ap ->> 'days_back_mode') not in ('working', 'calendar') then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_ap ? 'discount_limit_mode' and (v_ap ->> 'discount_limit_mode') not in ('percent', 'amount', 'both') then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_ap ? 'weekly_off_days' and (jsonb_typeof(v_ap -> 'weekly_off_days') <> 'array'
        or exists (select 1 from jsonb_array_elements(v_ap -> 'weekly_off_days') e
                   where jsonb_typeof(e) <> 'number' or (e #>> '{}') !~ '^[0-6]$')) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_ap ? 'new_role_defaults' then
      if jsonb_typeof(v_ap -> 'new_role_defaults') <> 'object' then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
      for v_rk in select jsonb_object_keys(v_ap -> 'new_role_defaults') loop
        if v_rk not in ('max_discount_pct', 'edit_days_back', 'branch_ids', 'can_approve_up_to_pct', 'max_discount_minor') then
          raise exception 'invalid_value' using errcode = 'P0001';
        end if;
      end loop;
    end if;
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
  v_settings := v_old || (p_patch - 'timezone' - 'currency' - 'reasons' - 'money' - 'brand' - 'cash' - 'visit' - 'booking' - 'approvals');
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
  if p_patch ? 'approvals' then
    v_settings := jsonb_set(v_settings, '{approval}',
      coalesce(v_old -> 'approval', '{}'::jsonb) || (p_patch -> 'approvals'));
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
          case when p_patch ? 'approvals' then 'approval_policy_changed'
               when p_patch ? 'cash' then 'cash_settings_changed'
               when p_patch ? 'money' or p_patch ? 'brand' then 'money_settings_changed'
               else 'clinic_rules_changed' end,
          jsonb_build_object('patch', p_patch, 'from_settings', v_old));
  if p_patch ? 'approvals' and (p_patch -> 'approvals' ->> 'audit_visibility') = 'owner_only' then
    with changed as (
      update public.roles r
      set permissions = r.permissions - 'admin.view_audit_log'
      where r.org_id = p_org and r.deleted_at is null and r.key is distinct from 'owner'
        and coalesce((r.permissions ->> 'admin.view_audit_log')::boolean, false)
      returning r.id
    )
    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff)
    select p_org, v_member, 'roles', c.id, 'role_saved',
           jsonb_build_object('reason', 'audit_owner_only', 'removed', 'admin.view_audit_log')
    from changed c;
  end if;
  return v_new;
end;
$$;

revoke all on function public.set_clinic_rules(uuid, jsonb) from public, anon;
grant execute on function public.set_clinic_rules(uuid, jsonb) to authenticated;
