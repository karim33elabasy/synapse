-- specs/019 T001: the five alert conditions of US5's independent test (research R23), for a SECOND throwaway sample
-- clinic (it would change 018's October figures on the first one). Never run on a live clinic. The clock is
-- 2026-11-25 (Africa/Cairo); "yesterday" is 2026-11-24, so growth_checks(org, date '2026-11-24') finds:
--   wa_quality     a WhatsApp connection whose readings went high (11-23) → medium (11-24)
--   late_messages  20 conversations needing a reply on 11-24, 6 answered after the 60-minute reply limit (30 %)
--   noshow_rising  8 weeks (09-16 → 11-10) at 8 % no-shows (8 of 100), the last 14 days (11-11 → 11-24) at 25 % (6 of 24)
--   tracking       a spend day (11-24) with 10 new WhatsApp leads of which 2 carry an ad id (20 % < 50 %)
--   ad_no_result   ad A8 (120000000000108) spends on 11-22, 11-23 and 11-24 with no lead
-- Load after console › clinic › Ads › Connect sample account (any account id not used by another clinic) and
-- supabase/seed/ad_sample/sample_people.sql:
--   psql "$DB" -v org=<clinic uuid> -f supabase/seed/growth_sample/sample_alerts.sql
-- Undo: set growth_sample.undo to a comma list of kinds (or 'all') before running the file again, e.g.
--   PGOPTIONS='-c growth_sample.undo=late_messages,wa_quality' psql "$DB" -v org=<id> -f …/sample_alerts.sql
-- (pgTAP: select set_config('growth_sample.undo', 'all', false) before the `--@include` line). Each undo block
-- removes its condition for the next day's check (2026-11-25) and leaves the first day's rows in history.
-- Phone numbers are fake (+20100001950NN). Fixed ids; safe to run again.
select set_config('growth_sample.alerts_org', :'org', false);

do $seed$
declare
  v_org uuid := current_setting('growth_sample.alerts_org')::uuid;
  v_branch uuid;
  v_doctor uuid;
  v_conn uuid;
  v_account uuid;
begin
  if not exists (select 1 from public.ad_settings s where s.org_id = v_org and s.mode = 'sample') then
    raise exception 'connect the sample account first (console › clinic › Ads); this seed is for sample clinics only';
  end if;
  if exists (select 1 from public.flows x where x.org_id = v_org and x.key = 'sample_race_72h') then
    raise exception 'use a second sample clinic: this one holds the growth sample (sample_flows.sql)';
  end if;
  select b.id into v_branch from public.branches b where b.org_id = v_org order by b.created_at limit 1;
  select a.id into v_account from public.ad_accounts a where a.org_id = v_org and a.is_sample and a.state = 'connected'
   order by a.connected_at limit 1;
  v_doctor := public._uuid_v5(v_org::text || 'growth_alerts|doctor');
  insert into public.departments (id, org_id, name)
  values (public._uuid_v5(v_org::text || 'growth_alerts|department'), v_org, 'Sample department (alerts)')
  on conflict (id) do nothing;
  insert into public.doctors (id, org_id, name, department_id)
  values (v_doctor, v_org, 'Sample doctor (alerts)', public._uuid_v5(v_org::text || 'growth_alerts|department'))
  on conflict (id) do nothing;

  -- wa_quality: the connection and two readings (no Meta call: source 'sample').
  v_conn := public._uuid_v5(v_org::text || 'growth_alerts|connection');
  insert into public.channel_connections (id, org_id, channel, phone_number_id, business_id, display_phone, status,
                                          quality, messaging_limit, checked_at, reply_limit_minutes, created_at)
  values (v_conn, v_org, 'whatsapp', '900000000000195', '900000000000196', '+20 100 001 9500', 'connected', 'medium',
          'TIER_2K', timestamptz '2026-11-24 01:20+00', 60, timestamptz '2026-09-01 08:00+00')
  on conflict (id) do nothing;
  insert into public.wa_quality_readings (id, org_id, connection_id, read_at, quality, quality_raw, limit_tier, source)
  values (public._uuid_v5(v_org::text || 'growth_alerts|reading|1123'), v_org, v_conn, timestamptz '2026-11-23 01:20+00',
          'high', 'GREEN', 'TIER_2K', 'sample'),
         (public._uuid_v5(v_org::text || 'growth_alerts|reading|1124'), v_org, v_conn, timestamptz '2026-11-24 01:20+00',
          'medium', 'YELLOW', 'TIER_2K', 'sample')
  on conflict (id) do nothing;

  -- People: 30 patients for the appointments (A01–A30) and 20 who wrote yesterday (W01–W20); 10 new leads on the
  -- spend day are W11–W20 (W11, W12 from ad A1).
  insert into public.contacts (id, org_id, code, full_name, phone_e164, source, lifecycle, created_at, first_branch_id)
  select public._uuid_v5(v_org::text || 'growth_alerts|' || k), v_org, 'ALR-' || k, 'Sample person ' || k,
         '+20100001950' || lpad(n::text, 2, '0'), case when k like 'W%' then 'whatsapp' else 'walk_in' end,
         case when k like 'W%' and n > 40 then 'lead' else 'active' end,
         case when k like 'W%' and n > 40 then timestamptz '2026-11-24 08:00+00' else timestamptz '2026-06-01 08:00+00' end,
         v_branch
    from (select 'A' || lpad(i::text, 2, '0') as k, i as n from generate_series(1, 30) i
          union all select 'W' || lpad(i::text, 2, '0'), 30 + i from generate_series(1, 20) i) p
  on conflict (id) do nothing;
  insert into public.channel_identities (id, org_id, channel, address, contact_id, wa_state)
  select public._uuid_v5(v_org::text || 'growth_alerts|identity|W' || lpad(i::text, 2, '0')), v_org, 'whatsapp',
         '+20100001950' || lpad((30 + i)::text, 2, '0'), public._uuid_v5(v_org::text || 'growth_alerts|W' || lpad(i::text, 2, '0')),
         'confirmed'
    from generate_series(1, 20) i
  on conflict (id) do nothing;

  -- late_messages: one conversation each, an inbound message at 10:00 + i minutes on 11-24; 14 answered after 20
  -- minutes, 6 (W15–W20) after 3 hours.
  insert into public.conversations (id, org_id, identity_id, contact_id, connection_id, last_message_at, last_direction,
                                    message_count, created_at)
  select public._uuid_v5(v_org::text || 'growth_alerts|conv|' || i), v_org,
         public._uuid_v5(v_org::text || 'growth_alerts|identity|W' || lpad(i::text, 2, '0')),
         public._uuid_v5(v_org::text || 'growth_alerts|W' || lpad(i::text, 2, '0')), v_conn,
         timestamptz '2026-11-24 10:00+00' + make_interval(mins => i) + case when i > 14 then interval '3 hours' else interval '20 minutes' end,
         'out', 2, timestamptz '2026-11-24 10:00+00' + make_interval(mins => i)
    from generate_series(1, 20) i
  on conflict (id) do nothing;
  insert into public.messages (id, org_id, conversation_id, direction, kind, body, state, occurred_at, created_at)
  select public._uuid_v5(v_org::text || 'growth_alerts|msg_in|' || i), v_org,
         public._uuid_v5(v_org::text || 'growth_alerts|conv|' || i), 'in', 'text', 'Sample question', 'received',
         timestamptz '2026-11-24 10:00+00' + make_interval(mins => i), timestamptz '2026-11-24 10:00+00' + make_interval(mins => i)
    from generate_series(1, 20) i
  on conflict (id) do nothing;
  insert into public.messages (id, org_id, conversation_id, direction, kind, body, state, sent_via, occurred_at, sent_at,
                               created_at)
  select public._uuid_v5(v_org::text || 'growth_alerts|msg_out|' || i), v_org,
         public._uuid_v5(v_org::text || 'growth_alerts|conv|' || i), 'out', 'text', 'Sample answer', 'sent', 'api',
         t, t, t
    from (select i, timestamptz '2026-11-24 10:00+00' + make_interval(mins => i)
                    + case when i > 14 then interval '3 hours' else interval '20 minutes' end as t
            from generate_series(1, 20) i) x
  on conflict (id) do nothing;

  -- noshow_rising: 100 appointments due 09-16 → 11-10 (8 no-shows), 24 due 11-11 → 11-24 (6 no-shows).
  insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, kind, source, date, starts, ends, status,
                                   booking_mode, created_at)
  select public._uuid_v5(v_org::text || 'growth_alerts|appt|' || i), v_org, v_branch, v_doctor,
         public._uuid_v5(v_org::text || 'growth_alerts|A' || lpad((1 + i % 30)::text, 2, '0')), 'new', 'desk', d,
         lpad((9 + i % 8)::text, 2, '0') || ':00', lpad((9 + i % 8)::text, 2, '0') || ':15',
         case when (i <= 100 and i % 12 = 0 and i <= 96) or (i > 100 and i % 4 = 0) then 'no_show' else 'done' end,
         'fixed_time', (d - 7)::timestamp at time zone 'UTC'
    from (select i, case when i <= 100 then date '2026-09-16' + ((i - 1) * 56 / 100) else date '2026-11-11' + ((i - 101) * 14 / 24) end as d
            from generate_series(1, 124) i) x
  on conflict (id) do nothing;

  -- tracking and ad_no_result: spend on 11-24 (A1) and 11-22 → 11-24 (A8); 10 new leads on 11-24, 2 with A1's id.
  if v_account is not null then
    insert into public.ad_spend_days (id, org_id, account_id, ad_meta_id, adset_meta_id, campaign_meta_id, day, spend_minor)
    select public._uuid_v5(v_org::text || a.ad || d), v_org, v_account, a.ad, a.adset, a.campaign, d, a.minor
      from (values ('120000000000101', '120000000000011', '120000000000001', 10000, date '2026-11-24', date '2026-11-24'),
                   ('120000000000108', '120000000000015', '120000000000003', 2000, date '2026-11-22', date '2026-11-24'))
           as a(ad, adset, campaign, minor, d1, d2),
           generate_series(a.d1, a.d2, interval '1 day') g(dd), lateral (select g.dd::date as d) dx
    on conflict (org_id, ad_meta_id, day) do nothing;
  end if;
  insert into public.ad_touches (id, org_id, contact_id, identity_id, channel, ad_id, click_id, headline, source_type,
                                 touched_at, created_at)
  select public._uuid_v5(v_org::text || 'growth_alerts|touch|W' || lpad(i::text, 2, '0')), v_org,
         public._uuid_v5(v_org::text || 'growth_alerts|W' || lpad(i::text, 2, '0')),
         public._uuid_v5(v_org::text || 'growth_alerts|identity|W' || lpad(i::text, 2, '0')), 'whatsapp',
         case when i in (11, 12) then '120000000000101' end, case when i in (11, 12) then 'SAMPLE-CLID-ALR-' || i end,
         case when i in (11, 12) then 'First visit offer' end, case when i in (11, 12) then 'ad' end,
         timestamptz '2026-11-24 10:00+00' + make_interval(mins => i), timestamptz '2026-11-24 10:00+00' + make_interval(mins => i)
    from generate_series(11, 20) i
  on conflict (id) do nothing;
  update public.contacts c set first_touch_id = public._uuid_v5(v_org::text || 'growth_alerts|touch|W' || lpad(i::text, 2, '0')),
                               lifecycle = 'lead', created_at = timestamptz '2026-11-24 10:00+00' + make_interval(mins => i)
    from generate_series(11, 20) i
   where c.id = public._uuid_v5(v_org::text || 'growth_alerts|W' || lpad(i::text, 2, '0')) and c.first_touch_id is null;

  -- Undo blocks (only for the kinds named in growth_sample.undo).
  if current_setting('growth_sample.undo', true) is not null and current_setting('growth_sample.undo', true) <> '' then
    if current_setting('growth_sample.undo', true) ~ '(^|,)(all|wa_quality)(,|$)' then
      insert into public.wa_quality_readings (id, org_id, connection_id, read_at, quality, quality_raw, limit_tier, source)
      values (public._uuid_v5(v_org::text || 'growth_alerts|reading|1125'), v_org, v_conn, timestamptz '2026-11-25 01:20+00',
              'high', 'GREEN', 'TIER_2K', 'sample')
      on conflict (id) do nothing;
      update public.channel_connections set quality = 'high', checked_at = timestamptz '2026-11-25 01:20+00' where id = v_conn;
    end if;
    if current_setting('growth_sample.undo', true) ~ '(^|,)(all|late_messages)(,|$)' then
      -- On 11-25 every conversation is answered within the limit (one new question, answered in 10 minutes).
      insert into public.messages (id, org_id, conversation_id, direction, kind, body, state, occurred_at, created_at)
      values (public._uuid_v5(v_org::text || 'growth_alerts|msg_in|undo'), v_org, public._uuid_v5(v_org::text || 'growth_alerts|conv|1'),
              'in', 'text', 'Sample question', 'received', timestamptz '2026-11-25 10:00+00', timestamptz '2026-11-25 10:00+00')
      on conflict (id) do nothing;
      insert into public.messages (id, org_id, conversation_id, direction, kind, body, state, sent_via, occurred_at, sent_at, created_at)
      values (public._uuid_v5(v_org::text || 'growth_alerts|msg_out|undo'), v_org, public._uuid_v5(v_org::text || 'growth_alerts|conv|1'),
              'out', 'text', 'Sample answer', 'sent', 'api', timestamptz '2026-11-25 10:10+00', timestamptz '2026-11-25 10:10+00',
              timestamptz '2026-11-25 10:10+00')
      on conflict (id) do nothing;
    end if;
    if current_setting('growth_sample.undo', true) ~ '(^|,)(all|noshow_rising)(,|$)' then
      update public.appointments set status = 'done'
       where org_id = v_org and status = 'no_show' and date >= date '2026-11-11'
         and id in (select public._uuid_v5(v_org::text || 'growth_alerts|appt|' || i) from generate_series(101, 124) i);
    end if;
    if current_setting('growth_sample.undo', true) ~ '(^|,)(all|tracking)(,|$)' then
      update public.ad_touches set ad_id = '120000000000101', source_type = 'ad', headline = 'First visit offer',
                                   click_id = 'SAMPLE-CLID-ALR-' || right(id::text, 4)
       where org_id = v_org and ad_id is null
         and id in (select public._uuid_v5(v_org::text || 'growth_alerts|touch|W' || lpad(i::text, 2, '0')) from generate_series(11, 20) i);
    end if;
    if current_setting('growth_sample.undo', true) ~ '(^|,)(all|ad_no_result)(,|$)' then
      -- A lead from A8 on 11-25 (W01 writes from the ad).
      insert into public.ad_touches (id, org_id, contact_id, identity_id, channel, ad_id, click_id, headline, source_type,
                                     touched_at, created_at)
      values (public._uuid_v5(v_org::text || 'growth_alerts|touch|undo_a8'), v_org, public._uuid_v5(v_org::text || 'growth_alerts|W01'),
              public._uuid_v5(v_org::text || 'growth_alerts|identity|W01'), 'whatsapp', '120000000000108', 'SAMPLE-CLID-ALR-A8',
              'Before and after', 'ad', timestamptz '2026-11-25 09:00+00', timestamptz '2026-11-25 09:00+00')
      on conflict (id) do nothing;
    end if;
  end if;
  raise notice 'growth alerts sample loaded (undo: %)', coalesce(nullif(current_setting('growth_sample.undo', true), ''), 'none');
end
$seed$;
