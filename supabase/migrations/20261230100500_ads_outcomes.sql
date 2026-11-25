-- Growth engine part 3 (specs/018, M6, US4): the clinic's real outcomes (qualified, booked, arrived, paid) queued
-- for Meta's Conversions API for business messaging, once each, hashed and guarded (research R10–R19).
--
-- What this file adds:
--   * _ads_outcome_make (the queue-time guards of R19) and the four triggers that call it: contacts (temperature
--     becomes hot), appointments (first booking after the first ad touch), queue_tickets (first arrival after it),
--     payments (each payment or deposit > 0 after it; never a refund, credit use or opening balance, FR-034). Each
--     trigger catches its own errors (one platform_audit `ads_error` an hour), so a booking, an arrival or a
--     payment never fails because of ads.
--   * ads_claim_outcomes (the sender's claim: send-time guards, "too late for Meta", the event built in SQL with the
--     hashed phone) and ads_outcome_results (Meta's answers), ads_outcomes_summary (console), ads_set_event_map
--     (platform-wide Meta names). Service role only.
--   * merge_row route for ad_settings.send_outcomes (the owner's switch, reports.money_ads, audit_log
--     ads_send_outcomes_set) and the merge_contacts patch (outcomes follow the survivor), both at exact anchors with
--     the marker "(ads)" (raise when the anchor is not found exactly once, skip when already applied).
--
-- Who is sent (owner decisions 2, 3, 9; FR-031, FR-033): only people whose first touch carries a Meta ad id with
-- source_type 'ad' (or empty, older rows); never "do not message" or "stop"; nothing from a clinic that is not on a
-- live or sample connection with a dataset (no row at all: nothing to log); a person with no first touch makes no
-- row either (walk-ins and phone bookings are never logged one by one).
-- Never stored: the phone, its hash and the click id (the payload is built at claim time, R15). Never sent: a name,
-- a plain phone, a service, a doctor, a note or any medical word (FR-030).
--
-- Deletes inside function bodies (none runs when this file is applied): merge_contacts, when both people had the same
-- outcome of the same ad journey, keeps the earlier row and deletes the later one (data-model.md). No drop, no
-- truncate. Safe to run again.

create index if not exists ad_outcomes_event_idx on public.ad_outcomes (org_id, event_id);
create index if not exists ad_outcomes_claimed_idx on public.ad_outcomes (claimed_at) where state = 'claimed';

-- 1. Small helpers.

-- One platform_audit `ads_error` an hour, whatever the place (the same rule as M4).
create or replace function public._ads_error(p_where text, p_state text, p_message text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not exists (select 1 from public.platform_audit a where a.action = 'ads_error' and a.at > now() - interval '1 hour') then
    insert into public.platform_audit (admin_id, action, org_id, detail)
    values (null, 'ads_error', null, jsonb_build_object('where', p_where, 'sqlstate', p_state,
                                                        'message', left(p_message, 300)));
  end if;
end;
$$;

-- Meta's customer-information rule for the phone (R15): digits only with the country code, no "+", no leading zeros,
-- then SHA-256 as lowercase hex. Null when there is no digit.
create or replace function public._ads_hash_phone(p_phone text)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v text := ltrim(regexp_replace(coalesce(p_phone, ''), '[^0-9]', '', 'g'), '0');
begin
  if v = '' then
    return null;
  end if;
  return encode(extensions.digest(v, 'sha256'), 'hex');
end;
$$;

-- ISO 4217 exponent of the clinic's currency (research R2), for the value Meta receives in major units.
create or replace function public._ads_currency_exponent(p_currency text)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case when p_currency in ('KWD', 'BHD', 'OMR', 'JOD', 'TND', 'IQD', 'LYD') then 3
              when p_currency in ('JPY', 'KRW') then 0
              else 2 end
$$;

-- The Meta names Meta accepts for business-messaging events (research A, R12). Anything else is refused by Meta.
create or replace function public._ads_meta_name_ok(p_name text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select coalesce(p_name in ('Purchase', 'LeadSubmitted', 'QualifiedLead', 'InitiateCheckout', 'AddToCart',
                             'ViewContent', 'OrderCreated', 'OrderShipped', 'OrderDelivered', 'OrderCanceled',
                             'OrderReturned', 'CartAbandoned', 'RatingProvided', 'ReviewProvided'), false)
$$;

-- "Stop" (constitution XII): a withdrawn WhatsApp permission given by a stop word or Meta's own opt-out.
create or replace function public._ads_stopped(p_org uuid, p_contact uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.channel_identities ci
                  where ci.org_id = p_org and ci.contact_id = p_contact and ci.deleted_at is null
                    and ci.permission = 'withdrawn' and ci.permission_source in ('stop', 'meta_opt_out'))
$$;

-- The clinic-level guards (R19, FR-037): the owner's / team's switch (Gulf clinics start off), the platform switch
-- `ads` (016's remote switch, per clinic or for all), the licence. Null when sending is allowed.
create or replace function public._ads_clinic_guard(p_org uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when not s.send_outcomes then
      case when s.send_outcomes_at is null and public._ads_gulf_country(o.settings ->> 'country') then 'gulf_off'
           else 'sending_off' end
    when not public._engine_switch_on(p_org, 'ads') then 'switched_off'
    when not coalesce((public._licence_compute(p_org, now())).can_write, false) then 'licence'
  end
    from public.ad_settings s join public.organizations o on o.id = s.org_id
   where s.org_id = p_org
$$;

-- A Meta name the clinic's dataset refuses (ad_settings.blocked_events, comma separated).
create or replace function public._ads_event_blocked(p_blocked text, p_name text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p_name is not null and p_name = any (string_to_array(replace(coalesce(p_blocked, ''), ' ', ''), ','))
$$;

-- 2. Making an outcome (queue time). Answers the new row's state, or null when no row was made (repeat, clinic not on
--    ads, no first touch, an event before the touch). The unique key (org_id, kind, source_key) makes a repeat upload,
--    a second PC, an edit or a late sync insert nothing (R13). event_time is capped at now (R14).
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
  c record;
  t record;
  v_key text;
  v_name text;
  v_reason text;
  v_state text;
  v_time timestamptz := least(coalesce(p_event_time, now()), now());
  v_id uuid;
begin
  if p_kind not in ('qualified', 'booked', 'arrived', 'paid') or p_org is null or p_contact is null then
    return null;
  end if;
  select * into s from public.ad_settings x where x.org_id = p_org;
  if s.id is null or s.mode not in ('live', 'sample') or s.dataset_id is null then
    return null;
  end if;
  select x.first_touch_id, x.do_not_message, x.merged_into_id into c
    from public.contacts x where x.id = p_contact and x.org_id = p_org;
  if c.first_touch_id is null or c.merged_into_id is not null then
    return null;
  end if;
  select x.id, x.ad_id, x.source_type, x.touched_at into t
    from public.ad_touches x where x.id = c.first_touch_id and x.org_id = p_org;
  if t.id is null then
    return null;
  end if;
  -- Booked, arrived and paid count from the touch on (a returning patient's earlier money is never sent).
  if p_kind <> 'qualified' and v_time < t.touched_at then
    return null;
  end if;
  if p_kind = 'paid' and (p_source_id is null or coalesce(p_value_minor, 0) <= 0) then
    return null;
  end if;
  v_key := case when p_kind = 'paid' then p_source_id::text else p_contact::text || ':' || t.id::text end;
  v_name := (select ps.value ->> p_kind from public.platform_settings ps where ps.key = 'ads_event_map');
  v_reason := case
    when t.ad_id is null or coalesce(t.source_type, 'ad') <> 'ad' then 'not_from_ad'
    when c.do_not_message then 'do_not_message'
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
                                  event_time, value_minor, currency, state, reason, is_test, branch_id)
  values (p_org, p_contact, t.id, p_kind, v_key, p_source_id,
          public._uuid_v5('ad_outcome|' || p_kind || '|' || v_key), v_name, v_time,
          case when p_kind = 'paid' then p_value_minor end,
          case when p_kind = 'paid' then coalesce(nullif(p_currency, ''),
                                                  (select o.currency from public.organizations o where o.id = p_org)) end,
          v_state, v_reason, s.test_mode, p_branch)
  on conflict (org_id, kind, source_key) do nothing
  returning id into v_id;
  return case when v_id is null then null else v_state end;
end;
$$;

-- 3. The triggers (data-model.md "When an outcome is made"). Each catches its own errors.
create or replace function public._ads_contacts_qualified()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  begin
    perform public._ads_outcome_make(new.org_id, new.id, 'qualified', null, coalesce(new.temperature_at, now()),
                                     null, null, null);
  exception when others then
    perform public._ads_error('contacts_ads_qualified', sqlstate, sqlerrm);
  end;
  return null;
end;
$$;

create or replace function public._ads_appointments_booked()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  begin
    perform public._ads_outcome_make(new.org_id, new.contact_id, 'booked', new.id, coalesce(new.created_at, now()),
                                     null, null, new.branch_id);
  exception when others then
    perform public._ads_error('appointments_ads_booked', sqlstate, sqlerrm);
  end;
  return null;
end;
$$;

create or replace function public._ads_queue_tickets_arrived()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  begin
    perform public._ads_outcome_make(new.org_id, new.contact_id, 'arrived', new.id,
                                     coalesce(new.arrived_at, new.created_at, now()), null, null, new.branch_id);
  exception when others then
    perform public._ads_error('queue_tickets_ads_arrived', sqlstate, sqlerrm);
  end;
  return null;
end;
$$;

create or replace function public._ads_payments_paid()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  begin
    perform public._ads_outcome_make(new.org_id, new.contact_id, 'paid', new.id,
                                     coalesce(new.paid_at, new.created_at, now()), new.amount_minor, new.currency,
                                     new.branch_id);
  exception when others then
    perform public._ads_error('payments_ads_paid', sqlstate, sqlerrm);
  end;
  return null;
end;
$$;

do $do$
begin
  if not exists (select 1 from pg_trigger where tgname = 'contacts_ads_qualified'
                   and tgrelid = 'public.contacts'::regclass) then
    create trigger contacts_ads_qualified after update of temperature on public.contacts
      for each row when (new.temperature = 'hot' and old.temperature is distinct from 'hot')
      execute function public._ads_contacts_qualified();
  end if;
  if not exists (select 1 from pg_trigger where tgname = 'appointments_ads_booked'
                   and tgrelid = 'public.appointments'::regclass) then
    create trigger appointments_ads_booked after insert on public.appointments
      for each row when (new.contact_id is not null)
      execute function public._ads_appointments_booked();
  end if;
  if not exists (select 1 from pg_trigger where tgname = 'queue_tickets_ads_arrived'
                   and tgrelid = 'public.queue_tickets'::regclass) then
    create trigger queue_tickets_ads_arrived after insert on public.queue_tickets
      for each row when (new.contact_id is not null)
      execute function public._ads_queue_tickets_arrived();
  end if;
  -- Payments are append-only: a refund is its own negative row and never matches (FR-034).
  if not exists (select 1 from pg_trigger where tgname = 'payments_ads_paid'
                   and tgrelid = 'public.payments'::regclass) then
    create trigger payments_ads_paid after insert on public.payments
      for each row when (new.contact_id is not null and new.kind in ('payment', 'deposit') and new.amount_minor > 0)
      execute function public._ads_payments_paid();
  end if;
end
$do$;

-- 4. The event Meta receives (R10, R15), built from the outcome row at claim time. Keys outside this list are
--    never sent: event_name, event_time, event_id, action_source, messaging_channel, user_data
--    (whatsapp_business_account_id, ctwa_clid, page_id, ph) and, for paid only, custom_data (currency, value).
--    The sample clinic's WhatsApp account id is the sample's (fixtures/meta_ads_sample/dataset.json hangs on it).
create or replace function public._ads_event(p_outcome uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_strip_nulls(jsonb_build_object(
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
    from public.ad_outcomes o
    join public.ad_settings s on s.org_id = o.org_id
    left join public.contacts c on c.id = o.contact_id
    left join public.ad_touches t on t.id = o.touch_id
   where o.id = p_outcome
$$;

-- 5. The sender's claim (meta-ads `send`): frees claims older than 5 minutes; takes up to p_limit waiting outcomes
--    (`for update skip locked`, so two senders never take the same one); "too late for Meta" when the event is older
--    than 7 days less an hour (one old event would make Meta refuse the whole batch, R14); the guards again (FR-031:
--    "do not message" or "stop" set after the outcome was queued, the switches, a name blocked since); an outcome of
--    a clinic that is broken, disconnected or without a dataset stays waiting (US4 scenario 6). Answers one row per
--    clinic with its dataset, mode, test flag and the built events.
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

-- 6. Meta's answers (R16). p_results: [{org_id, event_id, result, code?, subcode?, message?, answer?, reason?}] with
--    result accepted | refused | waiting | broken. Only a claimed outcome changes, and never back from a final state.
--    A refusal naming a restricted or blocked event adds the name to the clinic's blocked_events and raises one
--    `ads_outcomes_refused` platform alert a day; 190/102 (result broken) marks the connection broken and the
--    outcome waits for the reconnect.
create or replace function public.ads_outcome_results(p_results jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  e jsonb;
  o public.ad_outcomes;
  v_org uuid;
  v_event uuid;
  v_result text;
  v_code text;
  v_msg text;
  v_restricted boolean;
  v_n jsonb := '{"accepted": 0, "refused": 0, "waiting": 0, "broken": 0, "ignored": 0}'::jsonb;
begin
  if jsonb_typeof(p_results) <> 'array' or jsonb_array_length(p_results) > 5000 then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  for e in select * from jsonb_array_elements(p_results) loop
    v_result := e ->> 'result';
    if coalesce(e ->> 'org_id', '') !~* '^[0-9a-f-]{36}$' or coalesce(e ->> 'event_id', '') !~* '^[0-9a-f-]{36}$'
       or coalesce(v_result, '') not in ('accepted', 'refused', 'waiting', 'broken') then
      v_n := jsonb_set(v_n, '{ignored}', to_jsonb((v_n ->> 'ignored')::int + 1));
      continue;
    end if;
    v_org := (e ->> 'org_id')::uuid;
    v_event := (e ->> 'event_id')::uuid;
    select * into o from public.ad_outcomes x where x.org_id = v_org and x.event_id = v_event and x.state = 'claimed'
       for update;
    if o.id is null then
      v_n := jsonb_set(v_n, '{ignored}', to_jsonb((v_n ->> 'ignored')::int + 1));
      continue;
    end if;
    if v_result = 'accepted' then
      update public.ad_outcomes set state = 'accepted', reason = null, meta_message = null,
             meta_answer = case when jsonb_typeof(e -> 'answer') = 'object' then e -> 'answer' end,
             sent_at = now(), answered_at = now(), claimed_at = null, updated_at = now()
       where id = o.id;
    elsif v_result = 'refused' then
      v_code := 'meta_' || coalesce(nullif(regexp_replace(coalesce(e ->> 'code', ''), '[^0-9]', '', 'g'), ''), 'unknown')
             || coalesce('_' || nullif(regexp_replace(coalesce(e ->> 'subcode', ''), '[^0-9]', '', 'g'), ''), '');
      v_code := left(v_code, 55);
      v_msg := left(nullif(btrim(e ->> 'message'), ''), 300);
      update public.ad_outcomes set state = 'refused', reason = v_code, meta_message = v_msg,
             meta_answer = case when jsonb_typeof(e -> 'answer') = 'object' then e -> 'answer' end,
             sent_at = now(), answered_at = now(), claimed_at = null, updated_at = now()
       where id = o.id;
      v_restricted := coalesce(e ->> 'subcode', '') = '2804066'
                      or coalesce(v_msg, '') ~* '(restrict|not allowed|blocked)';
      if v_restricted and o.event_name is not null then
        update public.ad_settings st
           set blocked_events = left(trim(both ',' from st.blocked_events || ',' || o.event_name), 400), updated_at = now()
         where st.org_id = o.org_id and not public._ads_event_blocked(st.blocked_events, o.event_name);
      end if;
      if not exists (select 1 from public.platform_audit a where a.action = 'ads_outcomes_refused'
                       and a.org_id = o.org_id and a.at > now() - interval '1 day') then
        insert into public.platform_audit (admin_id, action, org_id, detail)
        values (null, 'ads_outcomes_refused', o.org_id,
                jsonb_build_object('reason', v_code, 'event_name', o.event_name, 'restricted', v_restricted));
      end if;
    elsif v_result = 'broken' then
      perform public.ads_mark_broken(o.org_id, case when public._ads_broken_reason_ok(e ->> 'reason')
                                                    then e ->> 'reason' else 'token_revoked' end);
      update public.ad_outcomes set state = 'waiting', claimed_at = null, updated_at = now() where id = o.id;
    else
      update public.ad_outcomes set state = 'waiting', claimed_at = null, updated_at = now() where id = o.id;
    end if;
    v_n := jsonb_set(v_n, array[v_result], to_jsonb((v_n ->> v_result)::int + 1));
  end loop;
  return v_n;
end;
$$;

-- 7. The console's outcomes of one clinic (FR-038; M9's platform_ads_outcomes replaces it): counts per state and
--    reason this week, the last refused events with the hashed fields only (the click id is shown as present or
--    not, never its value), the test mode and the switch.
create or replace function public.ads_outcomes_summary(p_org uuid, p_limit integer default 10)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'send_outcomes', s.send_outcomes, 'send_outcomes_at', s.send_outcomes_at, 'test_mode', s.test_mode,
    'blocked_events', s.blocked_events, 'mode', s.mode,
    'event_map', (select ps.value from public.platform_settings ps where ps.key = 'ads_event_map'),
    'week', coalesce((select jsonb_agg(jsonb_build_object('state', w.state, 'reason', w.reason, 'kind', w.kind,
                         'count', w.n) order by w.state, w.kind, w.reason)
                        from (select x.state, x.reason, x.kind, count(*) as n from public.ad_outcomes x
                               where x.org_id = p_org and x.created_at > now() - interval '7 days'
                               group by x.state, x.reason, x.kind) w), '[]'::jsonb),
    'refused', coalesce((select jsonb_agg(r.j order by r.at desc)
                           from (select x.answered_at as at, jsonb_build_object(
                                   'kind', x.kind, 'reason', x.reason, 'meta_message', x.meta_message,
                                   'is_test', x.is_test, 'answered_at', x.answered_at,
                                   'event', (public._ads_event(x.id) #- '{user_data,ctwa_clid}')
                                     || jsonb_build_object('has_click_id', (public._ads_event(x.id) #> '{user_data,ctwa_clid}') is not null)) as j
                                   from public.ad_outcomes x
                                  where x.org_id = p_org and x.state = 'refused'
                                  order by x.answered_at desc nulls last
                                  limit greatest(1, least(coalesce(p_limit, 10), 50))) r), '[]'::jsonb))
    from public.ad_settings s where s.org_id = p_org
$$;

-- 8. The platform-wide Meta names (R12; console Platform › Ads events). Exactly the four outcomes; each a name of
--    Meta's list or null ("not sent"). Applies to outcomes queued from now on.
create or replace function public.ads_set_event_map(p_map jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  k text;
begin
  if jsonb_typeof(p_map) is distinct from 'object' then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if (select array_agg(x order by x) from jsonb_object_keys(p_map) x)
     is distinct from array['arrived', 'booked', 'paid', 'qualified'] then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  foreach k in array array['qualified', 'booked', 'arrived', 'paid'] loop
    if jsonb_typeof(p_map -> k) <> 'null' and not (jsonb_typeof(p_map -> k) = 'string'
                                                    and public._ads_meta_name_ok(p_map ->> k)) then
      raise exception 'invalid_input' using errcode = 'P0001';
    end if;
  end loop;
  insert into public.platform_settings (key, value, updated_at) values ('ads_event_map', p_map, now())
  on conflict (key) do update set value = excluded.value, updated_at = now();
  return p_map;
end;
$$;

-- 9. The owner's switch from a PC (merge_row route, FR-037): PATCH of send_outcomes only (with the stamps the PC adds),
--    reports.money_ads, the licence, last writer by the PC's time (field_times). Records who and when, and one
--    audit_log row when the value changes. The team's side (ads_set_sending, M2) stamps the same field time.
create or replace function public._ads_merge_settings(p_id uuid, p_op text, p_data jsonb, p_device_ts timestamptz)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.ad_settings;
  v_eff timestamptz := least(coalesce(p_device_ts, now()), now());
  v_member uuid;
  v_keys text[];
  v_on boolean;
begin
  select coalesce(array_agg(k), '{}'::text[]) into v_keys
    from jsonb_object_keys(coalesce(p_data, '{}'::jsonb)) k where k not in ('id', 'org_id');
  if p_op is distinct from 'PATCH' or not (p_data ? 'send_outcomes')
     or jsonb_typeof(p_data -> 'send_outcomes') <> 'boolean'
     or not (v_keys <@ array['send_outcomes', 'updated_at', 'updated_by', 'device_id']) then
    raise exception 'invalid_op' using errcode = 'P0001';
  end if;
  select * into s from public.ad_settings x where x.id = p_id for update;
  if s.id is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  v_member := public.my_member_id(s.org_id);
  if v_member is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  perform public._licence_assert_write(s.org_id, v_eff);
  if p_data ? 'updated_by' and nullif(p_data ->> 'updated_by', '')::uuid is distinct from v_member then
    raise exception 'actor_mismatch' using errcode = 'P0001';
  end if;
  if not public.has_permission(s.org_id, 'reports.money_ads') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if coalesce((s.field_times ->> 'send_outcomes')::timestamptz, '-infinity'::timestamptz) > v_eff then
    return now();  -- a later change already won
  end if;
  v_on := (p_data ->> 'send_outcomes')::boolean;
  update public.ad_settings
     set send_outcomes = v_on, send_outcomes_at = now(), send_outcomes_by = v_member,
         field_times = field_times || jsonb_build_object('send_outcomes', v_eff),
         updated_by = v_member, updated_at = now()
   where id = s.id;
  if v_on is distinct from s.send_outcomes then
    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
    values (s.org_id, v_member, 'ad_settings', s.id, 'ads_send_outcomes_set',
            jsonb_build_object('from', s.send_outcomes, 'to', v_on), v_member, v_member);
  end if;
  return now();
end;
$$;

-- The team's side of the switch stamps the same field time, so an older PC change arriving later does not undo it.
create or replace function public.ads_set_sending(p_org uuid, p_on boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.ad_settings set send_outcomes = coalesce(p_on, false), send_outcomes_at = now(),
         send_outcomes_by = null, field_times = field_times || jsonb_build_object('send_outcomes', now()),
         updated_at = now()
   where org_id = p_org;
  if not found then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
end;
$$;

do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_anchor text := $a$  if p_table = 'roles' then
    raise exception 'use_rpc' using errcode = 'P0001';
  end if;
$a$;
begin
  if v_def like '%(ads)%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'merge_row anchor not found exactly once (ads)';
  end if;
  execute replace(v_def, v_anchor, v_anchor || $a$  -- (ads) the owner's "send outcomes to Meta" switch has its own route (specs/018 M6); every
  -- other ad table stays refused below (no column list).
  if p_table = 'ad_settings' then
    return public._ads_merge_settings(p_id, p_op, p_data, p_device_ts);
  end if;
$a$);
end;
$mig$;
revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;

-- 10. merge_contacts: the merged person's outcomes follow the survivor. Qualified, booked and arrived are keyed by
--     person and first touch; when both people have the same one for the same touch, the earlier row stays.
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_contacts(uuid,uuid,uuid,jsonb,text,timestamptz)'::regprocedure);
  v_anchor text := $a$  -- 9. close the merged row$a$;
begin
  if v_def like '%(ads)%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'merge_contacts anchor not found exactly once (ads)';
  end if;
  execute replace(v_def, v_anchor, $a$  -- 8d. (ads) outcomes sent to Meta follow the survivor; a journey both had keeps the earlier row
  delete from public.ad_outcomes x using public.ad_outcomes y
   where x.org_id = v_org and y.org_id = v_org and x.kind = y.kind and x.kind in ('qualified', 'booked', 'arrived')
     and x.touch_id = y.touch_id and x.contact_id in (v_s.id, v_m.id) and y.contact_id in (v_s.id, v_m.id)
     and x.contact_id <> y.contact_id and (x.event_time, x.created_at, x.id) > (y.event_time, y.created_at, y.id);
  update public.ad_outcomes x
     set contact_id = v_s.id,
         source_key = case when x.kind = 'paid' then x.source_key else v_s.id::text || ':' || x.touch_id::text end,
         updated_at = now()
   where x.org_id = v_org and x.contact_id = v_m.id;

$a$ || v_anchor);
end;
$mig$;

-- 11. Grants: helpers for nobody, the sender's and the console's functions for the service role only.
do $do$
declare
  f text;
begin
  foreach f in array array[
    'public._ads_error(text,text,text)', 'public._ads_hash_phone(text)', 'public._ads_currency_exponent(text)',
    'public._ads_meta_name_ok(text)', 'public._ads_stopped(uuid,uuid)', 'public._ads_clinic_guard(uuid)',
    'public._ads_event_blocked(text,text)',
    'public._ads_outcome_make(uuid,uuid,text,uuid,timestamptz,bigint,text,uuid)',
    'public._ads_contacts_qualified()', 'public._ads_appointments_booked()', 'public._ads_queue_tickets_arrived()',
    'public._ads_payments_paid()', 'public._ads_event(uuid)',
    'public._ads_merge_settings(uuid,text,jsonb,timestamptz)'] loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
  end loop;
  foreach f in array array[
    'public.ads_claim_outcomes(integer)', 'public.ads_outcome_results(jsonb)',
    'public.ads_outcomes_summary(uuid,integer)', 'public.ads_set_event_map(jsonb)',
    'public.ads_set_sending(uuid,boolean)'] loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
    execute format('grant execute on function %s to service_role', f);
  end loop;
end
$do$;
