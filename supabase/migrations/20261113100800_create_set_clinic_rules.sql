-- The clinic's own rules, written by the owner (specs/004 contracts/server-contract.md,
-- research R1). One call changes any of: country, week_start, clock, booking defaults, reasons,
-- timezone, currency. Every key is validated; the currency is locked once the clinic has a price.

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
begin
  if v_member is null or not public.has_permission(p_org, 'settings.clinic') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_patch is null or jsonb_typeof(p_patch) <> 'object' then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;

  for v_key in select jsonb_object_keys(p_patch) loop
    if v_key not in ('country', 'week_start', 'clock', 'booking', 'reasons', 'timezone', 'currency') then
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
                      'late_after_min', 'follow_up_days') then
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
  end if;

  if p_patch ? 'reasons' then
    if jsonb_typeof(p_patch -> 'reasons') <> 'object' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    for v_list in select jsonb_object_keys(p_patch -> 'reasons') loop
      if v_list not in ('move', 'cancel') or jsonb_typeof(p_patch -> 'reasons' -> v_list) <> 'array' then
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

  select o.settings into v_old from public.organizations o where o.id = p_org;
  update public.organizations
  set settings = settings || (p_patch - 'timezone' - 'currency'),
      timezone = coalesce(v_tz, timezone),
      currency = coalesce(v_cur, currency)
  where id = p_org
  returning settings into v_new;

  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff)
  values (p_org, v_member, 'organizations', p_org, 'clinic_rules_changed',
          jsonb_build_object('patch', p_patch, 'from_settings', v_old));
  return v_new;
end;
$$;

revoke all on function public.set_clinic_rules(uuid, jsonb) from public, anon;
grant execute on function public.set_clinic_rules(uuid, jsonb) to authenticated;
