-- specs/023 M2 (US2): outcomes for every patient, not only the ones an ad brought. 018 queued an outcome only for a
-- person whose first touch carries a Meta ad id (business messaging, with the click id). Now:
--   * ad people keep 018's path exactly (action_source business_messaging; qualified, booked, arrived, paid);
--   * everyone else (walk-ins, phone bookings, direct WhatsApp, boosted posts, and an ad person's booking or payment
--     made before their ad touch) gets an offline event on the same dataset with action_source physical_store, for
--     two moments only: the person's first booking ever (Meta name Schedule) and each payment or deposit > 0
--     (Purchase, with value and currency). user_data: hashed phone (ph), hashed stable person id (external_id),
--     hashed clinic country (country). Never a name, service, doctor, note or any medical word.
--   * a person whose "Share with Meta" is off (contacts.ads_share, M1) makes no row at all, and is skipped
--     (no_consent) at send time.
-- Same guards as 018: do not message, stop, the clinic's switch, the platform switch, the licence, blocked names, the
-- 7-day limit (too_late). Stable ids: the booking's id or the payment's id (_uuid_v5('ad_outcome|' || kind || '|' ||
-- source_key)), so a repeat upload adds nothing.
--
-- What this file adds: ad_outcomes.action_source; platform_settings ads_offline_event_map
-- {"booked": "Schedule", "paid": "Purchase"} (a setting, like 018's ads_event_map); new bodies of _ads_outcome_make,
-- _ads_event and ads_claim_outcomes (create or replace, same signatures and grants).
-- No drop, delete or truncate. Safe to run again.

alter table public.ad_outcomes add column if not exists action_source text not null default 'business_messaging';
do $do$
begin
  if not exists (select 1 from pg_constraint where conname = 'ad_outcomes_action_source_check'
                   and conrelid = 'public.ad_outcomes'::regclass) then
    alter table public.ad_outcomes add constraint ad_outcomes_action_source_check
      check (action_source in ('business_messaging', 'physical_store')
             and (action_source = 'business_messaging' or (touch_id is null and kind in ('booked', 'paid'))));
  end if;
end
$do$;

insert into public.platform_settings (key, value, updated_at)
values ('ads_offline_event_map', '{"booked": "Schedule", "paid": "Purchase"}'::jsonb, now())
on conflict (key) do nothing;

-- Making an outcome (queue time). Answers the new row's state, or null when no row was made.
create or replace function public._ads_outcome_make(p_org uuid, p_contact uuid, p_kind text, p_source_id uuid,
                                                    p_event_time timestamptz, p_value_minor bigint, p_currency text,
                                                    p_branch uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.ad_settings;
  v_found boolean;
  v_first_touch uuid;
  v_dnm boolean;
  v_merged uuid;
  v_share boolean;
  v_touch uuid;
  v_ad_id text;
  v_type text;
  v_touched timestamptz;
  v_ad boolean := false;
  v_source text;
  v_key text;
  v_name text;
  v_reason text;
  v_state text;
  v_time timestamptz := least(coalesce(p_event_time, now()), now());
  v_booked_at timestamptz;
  v_id uuid;
begin
  if p_kind not in ('qualified', 'booked', 'arrived', 'paid') or p_org is null or p_contact is null then
    return null;
  end if;
  select * into s from public.ad_settings x where x.org_id = p_org;
  if s.id is null or s.mode not in ('live', 'sample') or s.dataset_id is null then
    return null;
  end if;
  select true, x.first_touch_id, x.do_not_message, x.merged_into_id, x.ads_share
    into v_found, v_first_touch, v_dnm, v_merged, v_share
    from public.contacts x where x.id = p_contact and x.org_id = p_org;
  if v_found is null or v_merged is not null or not coalesce(v_share, true) then
    return null;  -- (023) "Share with Meta" off: nothing for this person
  end if;
  if p_kind = 'paid' and (p_source_id is null or coalesce(p_value_minor, 0) <= 0) then
    return null;
  end if;
  if v_first_touch is not null then
    select x.id, x.ad_id, x.source_type, x.touched_at into v_touch, v_ad_id, v_type, v_touched
      from public.ad_touches x where x.id = v_first_touch and x.org_id = p_org;
  end if;
  -- (018) The business-messaging path: the first touch carries a Meta ad id and the outcome comes after it.
  v_ad := v_touch is not null and v_ad_id is not null and coalesce(v_type, 'ad') = 'ad'
          and (p_kind = 'qualified' or v_time >= v_touched);
  if v_ad then
    v_source := 'business_messaging';
    v_key := case when p_kind = 'paid' then p_source_id::text else p_contact::text || ':' || v_touch::text end;
    v_name := (select ps.value ->> p_kind from public.platform_settings ps where ps.key = 'ads_event_map');
  else
    -- (023) The offline path: the person's first booking ever, and each payment.
    if p_kind not in ('booked', 'paid') or p_source_id is null then
      return null;
    end if;
    if p_kind = 'booked' then
      v_booked_at := coalesce((select a.created_at from public.appointments a where a.id = p_source_id), v_time);
      if exists (select 1 from public.appointments a
                  where a.org_id = p_org and a.contact_id = p_contact and a.id <> p_source_id
                    and (a.created_at < v_booked_at or (a.created_at = v_booked_at and a.id < p_source_id))) then
        return null;
      end if;
    end if;
    v_source := 'physical_store';
    v_key := case when p_kind = 'paid' then p_source_id::text else 'store:' || p_source_id::text end;
    v_name := (select ps.value ->> p_kind from public.platform_settings ps where ps.key = 'ads_offline_event_map');
  end if;
  v_reason := case
    when v_dnm then 'do_not_message'
    when public._ads_stopped(p_org, p_contact) then 'stopped'
    else public._ads_clinic_guard(p_org)
  end;
  if v_reason is null and v_name is null then
    v_reason := 'no_meta_event';
  elsif v_reason is null and public._ads_event_blocked(s.blocked_events, v_name) then
    v_reason := 'blocked_event';
  end if;
  v_state := case when v_reason is not null then 'skipped'
                  when v_time < now() - interval '7 days' + interval '1 hour' then 'too_late'
                  else 'waiting' end;
  insert into public.ad_outcomes (org_id, contact_id, touch_id, kind, source_key, source_id, event_id, event_name,
                                  event_time, value_minor, currency, state, reason, is_test, branch_id, action_source)
  values (p_org, p_contact, case when v_ad then v_touch end, p_kind, v_key, p_source_id,
          public._uuid_v5('ad_outcome|' || p_kind || '|' || v_key), v_name, v_time,
          case when p_kind = 'paid' then p_value_minor end,
          case when p_kind = 'paid' then coalesce(nullif(p_currency, ''),
                                                  (select o.currency from public.organizations o where o.id = p_org)) end,
          v_state, v_reason, s.test_mode, p_branch, v_source)
  on conflict (org_id, kind, source_key) do nothing
  returning id into v_id;
  return case when v_id is null then null else v_state end;
end;
$$;

-- The event Meta receives, built from the outcome row at claim time. Business messaging as in 018; an offline event
-- carries the hashed phone, the hashed person id and the hashed clinic country, nothing else about the person.
create or replace function public._ads_event(p_outcome uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case when o.action_source = 'physical_store' then
    jsonb_strip_nulls(jsonb_build_object(
      'event_name', o.event_name,
      'event_time', floor(extract(epoch from o.event_time))::bigint,
      'event_id', o.event_id::text,
      'action_source', 'physical_store',
      'user_data', jsonb_build_object(
        'ph', case when public._ads_hash_phone(c.phone_e164) is not null
                   then jsonb_build_array(public._ads_hash_phone(c.phone_e164)) end,
        'external_id', jsonb_build_array(encode(extensions.digest(o.contact_id::text, 'sha256'), 'hex')),
        'country', case when lower(btrim(coalesce(org.settings ->> 'country', ''))) ~ '^[a-z]{2}$'
                        then jsonb_build_array(encode(extensions.digest(lower(btrim(org.settings ->> 'country')),
                                                                        'sha256'), 'hex')) end),
      'custom_data', case when o.kind = 'paid' then jsonb_build_object(
        'currency', o.currency,
        'value', round(o.value_minor::numeric / power(10::numeric, public._ads_currency_exponent(o.currency)),
                       public._ads_currency_exponent(o.currency))) end))
  else
    jsonb_strip_nulls(jsonb_build_object(
      'event_name', o.event_name,
      'event_time', floor(extract(epoch from o.event_time))::bigint,
      'event_id', o.event_id::text,
      'action_source', 'business_messaging',
      'messaging_channel', 'whatsapp',
      'user_data', jsonb_build_object(
        'whatsapp_business_account_id', coalesce(
          (select cc.business_id from public.channel_connections cc
            where cc.org_id = o.org_id and cc.channel = 'whatsapp' and cc.deleted_at is null and cc.business_id is not null
            order by cc.created_at limit 1),
          case when s.mode = 'sample' then '000000000000008' end),
        'ctwa_clid', nullif(t.click_id, ''),
        'page_id', s.page_id,
        'ph', case when public._ads_hash_phone(c.phone_e164) is not null
                   then jsonb_build_array(public._ads_hash_phone(c.phone_e164)) end),
      'custom_data', case when o.kind = 'paid' then jsonb_build_object(
        'currency', o.currency,
        'value', round(o.value_minor::numeric / power(10::numeric, public._ads_currency_exponent(o.currency)),
                       public._ads_currency_exponent(o.currency))) end))
  end
    from public.ad_outcomes o
    join public.ad_settings s on s.org_id = o.org_id
    join public.organizations org on org.id = o.org_id
    left join public.contacts c on c.id = o.contact_id
    left join public.ad_touches t on t.id = o.touch_id
   where o.id = p_outcome
$$;

-- The sender's claim: 018's guards again at send time, plus "Share with Meta" off (no_consent).
create or replace function public.ads_claim_outcomes(p_limit integer default 500)
returns table (org_id uuid, dataset_id text, mode text, test_mode boolean, sample_variant text, events jsonb)
language plpgsql
security definer
set search_path = ''
as $$
declare
  o record;
  s public.ad_settings;
  v_ids uuid[] := '{}';
  v_reason text;
  v_last_org uuid;
  v_clinic text;
begin
  update public.ad_outcomes x set state = 'waiting', claimed_at = null, updated_at = now()
   where x.state = 'claimed' and x.claimed_at < now() - interval '5 minutes';
  for o in
    select x.id, x.org_id, x.contact_id, x.event_name, x.event_time
      from public.ad_outcomes x
     where x.state = 'waiting'
     order by x.created_at
     limit greatest(1, least(coalesce(p_limit, 500), 1000))
       for update skip locked
  loop
    if o.event_time < now() - interval '7 days' + interval '1 hour' then
      update public.ad_outcomes x set state = 'too_late', updated_at = now() where x.id = o.id;
      continue;
    end if;
    if v_last_org is distinct from o.org_id then
      select * into s from public.ad_settings x where x.org_id = o.org_id;
      v_clinic := public._ads_clinic_guard(o.org_id);
      v_last_org := o.org_id;
    end if;
    v_reason := case
      when exists (select 1 from public.contacts c where c.id = o.contact_id and not c.ads_share) then 'no_consent'
      when exists (select 1 from public.contacts c where c.id = o.contact_id and c.do_not_message) then 'do_not_message'
      when public._ads_stopped(o.org_id, o.contact_id) then 'stopped'
      when v_clinic is not null then v_clinic
      when o.event_name is null then 'no_meta_event'
      when public._ads_event_blocked(s.blocked_events, o.event_name) then 'blocked_event'
    end;
    if v_reason is not null then
      update public.ad_outcomes x set state = 'skipped', reason = v_reason, updated_at = now() where x.id = o.id;
      continue;
    end if;
    if s.id is null or s.mode not in ('live', 'sample') or s.dataset_id is null or s.state <> 'connected' then
      continue;  -- waits for the connection; "too late" catches it after 7 days
    end if;
    update public.ad_outcomes x set state = 'claimed', claimed_at = now(), attempts = x.attempts + 1,
           is_test = s.test_mode, updated_at = now()
     where x.id = o.id;
    v_ids := v_ids || o.id;
  end loop;
  return query
    select x.org_id, st.dataset_id, st.mode, st.test_mode, st.sample_variant,
           jsonb_agg(public._ads_event(x.id) order by x.event_time, x.id)
      from public.ad_outcomes x join public.ad_settings st on st.org_id = x.org_id
     where x.id = any (v_ids)
     group by x.org_id, st.dataset_id, st.mode, st.test_mode, st.sample_variant;
end;
$$;

revoke all on function public._ads_outcome_make(uuid, uuid, text, uuid, timestamptz, bigint, text, uuid)
  from public, anon, authenticated;
revoke all on function public._ads_event(uuid) from public, anon, authenticated;
revoke all on function public.ads_claim_outcomes(integer) from public, anon, authenticated;
grant execute on function public.ads_claim_outcomes(integer) to service_role;
