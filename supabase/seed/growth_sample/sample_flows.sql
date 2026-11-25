-- specs/019 T001: the growth sample (research R23) on the 018 sample clinic: four flows, their runs, the people of
-- the "earned you" cases, bookings, arrivals, money, step statistics and milestones. Never run on a live clinic.
-- Load after console › clinic › Ads › Connect sample account and supabase/seed/ad_sample/sample_people.sql:
--   psql "$DB" -v org=<clinic uuid> -f supabase/seed/growth_sample/sample_flows.sql
-- Through the Supabase MCP, replace :'org' in the first statement with the quoted clinic id; tool/pgtap_wrap.py does
-- it for `--@include` lines. Expected figures: specs/019-reports/fixtures/expected_growth.json.
-- Phone numbers are fake (+20100001900NN). Fixed ids (_uuid_v5(org || 'growth_sample|…')), so it is safe to run
-- again. Times are UTC. The flows are activated through 017's own trigger (one manual message step each, with a
-- draft template, so check_flow passes); their rules stay drafts, so the engine never enters anyone by itself.
select set_config('growth_sample.org', :'org', false);

do $seed$
declare
  v_org uuid := current_setting('growth_sample.org')::uuid;
  v_branch uuid;
  v_owner uuid;
  v_doctor uuid;
  v_cash uuid;
  v_n integer;
  f record;
  v_flow uuid;
  v_version uuid;
  v_step uuid;
  v_tpl uuid;
begin
  if not exists (select 1 from public.ad_settings s where s.org_id = v_org and s.mode = 'sample') then
    raise exception 'connect the sample account first (console › clinic › Ads); this seed is for sample clinics only';
  end if;
  if not exists (select 1 from public.contacts c where c.id = public._uuid_v5(v_org::text || 'ad_sample|P02')) then
    raise exception 'load supabase/seed/ad_sample/sample_people.sql first';
  end if;
  select b.id into v_branch from public.branches b where b.org_id = v_org order by b.created_at limit 1;
  select m.id into v_owner from public.members m join public.roles r on r.id = m.role_id
   where m.org_id = v_org and r.key = 'owner' order by m.created_at limit 1;
  select pm.id into v_cash from public.payment_methods pm where pm.org_id = v_org and pm.code = 'cash';
  v_doctor := public._uuid_v5(v_org::text || 'ad_sample|doctor');

  -- 1. Settings: the start date, October's USD rate (none for November: "last month's rate"), the test number.
  insert into public.growth_settings (id, org_id) values (public._uuid_v5(v_org::text || 'growth_settings'), v_org)
  on conflict (org_id) do nothing;
  update public.growth_settings set start_date = date '2026-09-01', updated_at = now()
   where org_id = v_org and start_date is distinct from date '2026-09-01';
  insert into public.ad_fx_rates (org_id, month, from_currency, to_currency, rate_ppm, note)
  values (v_org, date '2026-10-01', 'USD', 'EGP', 50000000, 'growth sample')
  on conflict (org_id, month, from_currency) do update set rate_ppm = excluded.rate_ppm, to_currency = excluded.to_currency;
  update public.messaging_settings
     set test_numbers = case when coalesce(btrim(test_numbers), '') = '' then '+2010000190014'
                             else test_numbers || ',+2010000190014' end
   where org_id = v_org and position('+2010000190014' in coalesce(test_numbers, '')) = 0;

  -- 2. Four flows, each with one version, one manual message step, its draft template and its draft rule.
  create temp table growth_sample_flows (key text primary key, n int, kind text, grp text, event text, name_en text,
    name_ar text) on commit drop;
  insert into growth_sample_flows values
    ('sample_race_72h', 1, 'sales', 'new_leads', 'lead_created', 'Sample 72-hour race', 'سباق ٧٢ ساعة (تجربة)'),
    ('sample_recall_6m', 2, 'sales', 'bring_back', 'every_night', 'Sample 6-month recall', 'متابعة ٦ شهور (تجربة)'),
    ('sample_crown_after_rc', 3, 'care', 'next_treatment', 'service_recorded', 'Sample crown after root canal',
     'طربوش بعد العصب (تجربة)'),
    ('sample_reminders', 4, 'care', 'care', 'appointment_booked', 'Sample reminders', 'تذكير المواعيد (تجربة)');
  for f in select * from growth_sample_flows order by n loop
    v_flow := public._uuid_v5(v_org::text || 'growth_sample|flow|' || f.key);
    v_version := public._uuid_v5(v_org::text || 'growth_sample|version|' || f.key);
    v_step := public._uuid_v5(v_org::text || 'growth_sample|step|' || f.key);
    v_tpl := public._uuid_v5(v_org::text || 'growth_sample|template|' || f.key);
    insert into public.message_templates (id, org_id, key, kind, category, language, name_en, name_ar, body)
    values (v_tpl, v_org, f.key || '_msg', 'template', case when f.kind = 'care' then 'utility' else 'marketing' end,
            'ar', f.name_en, f.name_ar, 'رسالة تجربة')
    on conflict (id) do nothing;
    insert into public.flows (id, org_id, key, name_en, name_ar, kind, state, report_group)
    values (v_flow, v_org, f.key, f.name_en, f.name_ar, f.kind, 'paused', f.grp)
    on conflict (id) do nothing;
    insert into public.flow_versions (id, org_id, flow_id, version_no, note)
    values (v_version, v_org, v_flow, 1, 'growth sample') on conflict (id) do nothing;
    insert into public.flow_steps (id, org_id, version_id, step_key, sort, kind, method, template_id)
    values (v_step, v_org, v_version, 'message', 0, 'message', 'wa_manual', v_tpl) on conflict (id) do nothing;
    update public.flow_versions set first_step_id = v_step where id = v_version and first_step_id is null;
    insert into public.rules (id, org_id, key, name_en, name_ar, state, event_key, actions)
    values (public._uuid_v5(v_org::text || 'growth_sample|rule|' || f.key), v_org, f.key || '_rule', f.name_en, f.name_ar,
            'draft', f.event, jsonb_build_array(jsonb_build_object('type', 'enter_flow', 'flow_id', v_flow)))
    on conflict (id) do nothing;
    -- Activate through 017's trigger (publishes version 1); the group stays the one set here.
    update public.flows set draft_version_id = v_version
     where id = v_flow and current_version_id is null and draft_version_id is null;
    update public.flows set state = 'active' where id = v_flow and current_version_id is null;
    update public.flows set report_group = f.grp where id = v_flow and report_group is distinct from f.grp;
  end loop;
  -- F4 was paused on 2026-11-15 ("turn on reminders").
  update public.flows set state = 'paused', updated_at = timestamptz '2026-11-15 08:00+00'
   where id = public._uuid_v5(v_org::text || 'growth_sample|flow|sample_reminders') and state <> 'paused';
  if exists (select 1 from public.flows x where x.org_id = v_org and x.key like 'sample\_%' and x.current_version_id is null) then
    raise exception 'a sample flow did not activate (check_flow)';
  end if;

  -- 3. People (existing patients E01–E10, new leads L01–L03, the test number T01), with earlier visits and payments.
  create temp table growth_sample_people (key text primary key, n int, kind text, touched_at timestamptz,
    visit_at timestamptz) on commit drop;
  insert into growth_sample_people values
    ('E01', 1, 'existing', null, '2026-04-10 10:00+00'), ('E02', 2, 'existing', null, '2026-03-15 10:00+00'),
    ('E03', 3, 'existing', null, '2026-04-03 10:00+00'), ('E04', 4, 'existing', null, '2026-04-04 10:00+00'),
    ('E05', 5, 'existing', null, '2026-04-05 10:00+00'), ('E06', 6, 'existing', null, '2026-04-06 10:00+00'),
    ('E07', 7, 'existing', null, '2026-04-07 10:00+00'), ('E08', 8, 'existing', null, '2026-02-08 10:00+00'),
    ('E09', 9, 'existing', null, '2026-05-02 10:00+00'), ('E10', 10, 'existing', null, '2026-01-20 10:00+00'),
    ('L01', 11, 'new', '2026-11-08 10:00+00', null), ('L02', 12, 'new', '2026-11-02 10:00+00', null),
    ('L03', 13, 'new', '2026-11-09 10:00+00', null), ('T01', 14, 'test', '2026-11-03 09:00+00', null);
  insert into public.contacts (id, org_id, code, full_name, phone_e164, source, lifecycle, created_at, first_branch_id)
  select public._uuid_v5(v_org::text || 'growth_sample|' || p.key), v_org, 'GRW-' || p.key, 'Sample person ' || p.key,
         '+20100001900' || lpad(p.n::text, 2, '0'), case when p.kind = 'existing' then 'walk_in' else 'whatsapp' end,
         case when p.kind = 'existing' then 'active' else 'lead' end, coalesce(p.visit_at, p.touched_at), v_branch
    from growth_sample_people p
  on conflict (id) do nothing;
  insert into public.channel_identities (id, org_id, channel, address, contact_id, wa_state)
  select public._uuid_v5(v_org::text || 'growth_sample|identity|' || p.key), v_org, 'whatsapp',
         '+20100001900' || lpad(p.n::text, 2, '0'), public._uuid_v5(v_org::text || 'growth_sample|' || p.key), 'confirmed'
    from growth_sample_people p
  on conflict (id) do nothing;
  insert into public.ad_touches (id, org_id, contact_id, identity_id, channel, touched_at, created_at)
  select public._uuid_v5(v_org::text || 'growth_sample|touch|' || p.key), v_org,
         public._uuid_v5(v_org::text || 'growth_sample|' || p.key),
         public._uuid_v5(v_org::text || 'growth_sample|identity|' || p.key), 'whatsapp', p.touched_at, p.touched_at
    from growth_sample_people p where p.touched_at is not null
  on conflict (id) do nothing;
  insert into public.visits (id, org_id, contact_id, branch_id, doctor_id, visited_at, created_at)
  select public._uuid_v5(v_org::text || 'growth_sample|visit|' || p.key), v_org,
         public._uuid_v5(v_org::text || 'growth_sample|' || p.key), v_branch, v_doctor, p.visit_at, p.visit_at
    from growth_sample_people p where p.visit_at is not null
  on conflict (id) do nothing;

  -- 4. Runs (research R23). reached_at / stopped_at are the milestones 017's paths would stamp (M2's triggers).
  create temp table growth_sample_runs (key text, flow text, entered_at timestamptz, status text, ended_at timestamptz,
    reached boolean, is_test boolean, stopped_at timestamptz) on commit drop;
  insert into growth_sample_runs values
    ('ad_sample|P02', 'sample_race_72h', '2026-10-03 10:05+00', 'goal', '2026-10-03 11:00+00', true, false, null),
    ('ad_sample|D01', 'sample_race_72h', '2026-10-07 10:05+00', 'goal', '2026-10-07 11:00+00', true, false, null),
    ('ad_sample|D02', 'sample_race_72h', '2026-10-15 10:05+00', 'expired', '2026-10-18 10:05+00', true, false, null),
    ('growth_sample|E01', 'sample_recall_6m', '2026-10-01 09:00+00', 'goal', '2026-10-04 11:00+00', true, false, null),
    ('growth_sample|E02', 'sample_recall_6m', '2026-10-02 09:00+00', 'replaced', '2026-10-10 09:00+00', true, false, null),
    ('growth_sample|E02', 'sample_crown_after_rc', '2026-10-10 09:00+00', 'goal', '2026-10-15 11:00+00', true, false, null),
    ('growth_sample|E03', 'sample_recall_6m', '2026-10-03 09:00+00', 'waiting', null, true, false, null),
    ('growth_sample|E04', 'sample_recall_6m', '2026-10-04 09:00+00', 'waiting', null, true, false, null),
    ('growth_sample|E05', 'sample_recall_6m', '2026-10-05 09:00+00', 'waiting', null, true, false, null),
    ('growth_sample|E06', 'sample_recall_6m', '2026-10-06 09:00+00', 'waiting', null, true, false, null),
    ('growth_sample|E07', 'sample_recall_6m', '2026-10-07 09:00+00', 'waiting', null, true, false, null),
    ('growth_sample|E08', 'sample_reminders', '2026-10-06 09:00+00', 'ended', '2026-10-08 09:00+00', true, false, null),
    ('growth_sample|E09', 'sample_crown_after_rc', '2026-10-11 09:00+00', 'goal', '2026-10-12 11:00+00', true, false, null),
    ('growth_sample|E10', 'sample_recall_6m', '2026-06-01 09:00+00', 'expired', '2026-07-01 09:00+00', true, false, null),
    ('growth_sample|L01', 'sample_race_72h', '2026-11-08 10:05+00', 'goal', '2026-11-09 11:00+00', true, false, null),
    ('growth_sample|L02', 'sample_race_72h', '2026-11-02 12:00+00', 'ended', '2026-11-04 12:00+00', true, false, null),
    ('growth_sample|L03', 'sample_race_72h', '2026-11-09 10:05+00', 'stopped', '2026-11-10 10:00+00', true, false,
     '2026-11-10 10:00+00'),
    ('growth_sample|T01', 'sample_race_72h', '2026-11-03 09:05+00', 'ended', '2026-11-03 10:00+00', true, true, null);
  insert into public.flow_runs (id, org_id, flow_id, version_id, contact_id, status, kind, priority, current_step_id,
                                next_at, waiting_for, is_test, entered_at, ended_at, end_reason, entered_by, reached_at,
                                stopped_at, created_at)
  select public._uuid_v5(v_org::text || 'growth_sample|run|' || r.key || '|' || r.flow), v_org, fl.id, fl.current_version_id,
         public._uuid_v5(v_org::text || r.key), r.status, fl.kind, fl.priority,
         public._uuid_v5(v_org::text || 'growth_sample|step|' || r.flow), null,
         case when r.status = 'waiting' then 'event:sample_reply' end, r.is_test, r.entered_at, r.ended_at,
         case when r.ended_at is not null then r.status end, 'rule',
         case when r.reached then r.entered_at + interval '1 minute' end, r.stopped_at, r.entered_at
    from growth_sample_runs r
    join public.flows fl on fl.id = public._uuid_v5(v_org::text || 'growth_sample|flow|' || r.flow)
  on conflict (id) do nothing;

  -- 5. Bookings (created → came), arrivals, money. A payment has its invoice on the booking; a refund reverses.
  create temp table growth_sample_books (key text, i int, created_at timestamptz, day date, came boolean) on commit drop;
  insert into growth_sample_books values
    ('E01', 0, '2026-10-04 11:00+00', '2026-10-12', true),
    ('E02', 0, '2026-10-15 11:00+00', '2026-10-20', true), ('E02', 1, '2026-11-01 11:00+00', '2026-11-10', true),
    ('E08', 0, '2026-10-01 11:00+00', '2026-10-08', true),
    ('E09', 0, '2026-10-12 11:00+00', '2026-10-14', true),
    ('E10', 0, '2026-11-02 11:00+00', '2026-11-06', true),
    ('L01', 0, '2026-11-09 11:00+00', '2026-11-11', true),
    ('L02', 0, '2026-11-02 10:30+00', '2026-11-04', true),
    ('T01', 0, '2026-11-04 11:00+00', '2026-11-05', true);
  insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, kind, source, date, starts, ends, status,
                                   booking_mode, created_at)
  select public._uuid_v5(v_org::text || 'growth_sample|appt|' || b.key || '|' || b.i), v_org, v_branch, v_doctor,
         public._uuid_v5(v_org::text || 'growth_sample|' || b.key),
         case when b.key like 'E%' then 'follow_up' else 'new' end, 'whatsapp', b.day, '10:00', '10:15',
         case when b.came then 'done' else 'booked' end, 'fixed_time', b.created_at
    from growth_sample_books b
  on conflict (id) do nothing;
  insert into public.queue_tickets (id, org_id, appointment_id, branch_id, doctor_id, contact_id, date, ticket_no, due_key,
                                    status, arrived_at, done_at, created_at)
  select public._uuid_v5(v_org::text || 'growth_sample|ticket|' || b.key || '|' || b.i), v_org,
         public._uuid_v5(v_org::text || 'growth_sample|appt|' || b.key || '|' || b.i), v_branch, v_doctor,
         public._uuid_v5(v_org::text || 'growth_sample|' || b.key), b.day, 'G-' || (200 + row_number() over ()),
         200 + row_number() over (),
         'done', b.day + time '09:00' at time zone 'UTC', b.day + time '09:30' at time zone 'UTC',
         b.day + time '09:00' at time zone 'UTC'
    from growth_sample_books b where b.came
  on conflict (id) do nothing;

  create temp table growth_sample_money (key text, i int, kind text, at timestamptz, minor bigint, book int,
    refund_of int) on commit drop;
  insert into growth_sample_money values
    -- earlier visits of the existing patients (before the start date; never counted)
    ('E01', 90, 'payment', '2026-04-10 12:00+00', 30000, null, null), ('E02', 90, 'payment', '2026-03-15 12:00+00', 30000, null, null),
    ('E03', 90, 'payment', '2026-04-03 12:00+00', 30000, null, null), ('E04', 90, 'payment', '2026-04-04 12:00+00', 30000, null, null),
    ('E05', 90, 'payment', '2026-04-05 12:00+00', 30000, null, null), ('E06', 90, 'payment', '2026-04-06 12:00+00', 30000, null, null),
    ('E07', 90, 'payment', '2026-04-07 12:00+00', 30000, null, null), ('E08', 90, 'payment', '2026-02-08 12:00+00', 30000, null, null),
    ('E09', 90, 'payment', '2026-05-02 12:00+00', 30000, null, null), ('E10', 90, 'payment', '2026-01-20 12:00+00', 30000, null, null),
    -- the money of research R23
    ('E01', 0, 'payment', '2026-10-12 12:00+00', 80000, 0, null),
    ('E02', 0, 'payment', '2026-10-20 12:00+00', 120000, 0, null),
    ('E02', 1, 'payment', '2026-11-10 12:00+00', 150000, 1, null),
    ('E08', 0, 'payment', '2026-10-08 12:00+00', 40000, 0, null),
    ('E09', 0, 'payment', '2026-10-14 12:00+00', 200000, 0, null),
    ('E09', 1, 'refund', '2026-11-05 14:00+00', -50000, null, 0),
    ('E10', 0, 'payment', '2026-11-06 12:00+00', 90000, 0, null),
    ('L01', 0, 'payment', '2026-11-11 12:00+00', 100000, 0, null),
    ('L02', 0, 'payment', '2026-11-04 12:00+00', 60000, 0, null),
    ('T01', 0, 'payment', '2026-11-05 12:00+00', 70000, 0, null);
  insert into public.invoices (id, org_id, number, contact_id, branch_id, doctor_id, visit_id, appointment_id, currency,
                               subtotal_minor, total_minor, line_count, issued_at, issued_by)
  select public._uuid_v5(v_org::text || 'growth_sample|invoice|' || m.key || '|' || m.i), v_org,
         'GRW-Z-I' || lpad((p.n * 100 + m.i)::text, 6, '0'), public._uuid_v5(v_org::text || 'growth_sample|' || m.key),
         v_branch, v_doctor,
         case when m.book is null then public._uuid_v5(v_org::text || 'growth_sample|visit|' || m.key) end,
         case when m.book is not null then public._uuid_v5(v_org::text || 'growth_sample|appt|' || m.key || '|' || m.book) end,
         'EGP', m.minor, m.minor, 1, m.at, v_owner
    from growth_sample_money m join growth_sample_people p on p.key = m.key where m.kind = 'payment'
  on conflict (id) do nothing;
  insert into public.payments (id, org_id, receipt_no, group_id, kind, contact_id, branch_id, invoice_id, payment_method_id,
                               reverses_payment_id, amount_minor, currency, reason_code, received_by, paid_at, created_at)
  select public._uuid_v5(v_org::text || 'growth_sample|payment|' || m.key || '|' || m.i), v_org,
         'GRW-Z-R' || lpad((p.n * 100 + m.i)::text, 6, '0'),
         public._uuid_v5(v_org::text || 'growth_sample|group|' || m.key || '|' || m.i), m.kind,
         public._uuid_v5(v_org::text || 'growth_sample|' || m.key), v_branch,
         case when m.kind = 'payment' then public._uuid_v5(v_org::text || 'growth_sample|invoice|' || m.key || '|' || m.i) end,
         case when m.kind in ('payment', 'deposit') then v_cash end,
         case when m.kind = 'refund' then public._uuid_v5(v_org::text || 'growth_sample|payment|' || m.key || '|' || m.refund_of) end,
         m.minor, 'EGP', case when m.kind = 'refund' then 'other' end, v_owner, m.at, m.at
    from growth_sample_money m join growth_sample_people p on p.key = m.key
   order by m.kind = 'refund', m.key, m.i
  on conflict (id) do nothing;

  -- 6. Step statistics (one day each; 'entered' as sent). 017's payments trigger has already added paid_minor rows
  --    on the runs' entry days.
  create temp table growth_sample_stats (flow text, day date, sent int, delivered int, read int, replied int, booked int,
    stopped int, cost bigint) on commit drop;
  insert into growth_sample_stats values
    ('sample_race_72h', '2026-10-10', 40, 40, 32, 1, 6, 1, 2000000),
    ('sample_recall_6m', '2026-10-05', 50, 48, 30, 3, 4, 4, 3000000),
    ('sample_crown_after_rc', '2026-10-11', 12, 12, 10, 5, 3, 0, 1000000),
    ('sample_reminders', '2026-10-06', 20, 20, 18, 2, 0, 0, 0),
    ('sample_race_72h', '2026-11-08', 10, 10, 8, 2, 2, 1, 2000000);
  insert into public.flow_step_stats (id, org_id, flow_id, version_id, step_id, day, split_side, entered, sent, delivered,
                                      read, replied, booked, stopped, cost_usd_micro)
  select public._uuid_v5(public._uuid_v5(v_org::text || 'growth_sample|step|' || s.flow)::text || '|' || s.day || '|'),
         v_org, public._uuid_v5(v_org::text || 'growth_sample|flow|' || s.flow),
         public._uuid_v5(v_org::text || 'growth_sample|version|' || s.flow),
         public._uuid_v5(v_org::text || 'growth_sample|step|' || s.flow), s.day, '', s.sent, s.sent, s.delivered, s.read,
         s.replied, s.booked, s.stopped, s.cost
    from growth_sample_stats s
  on conflict (step_id, day, split_side) do update
     set entered = excluded.entered, sent = excluded.sent, delivered = excluded.delivered, read = excluded.read,
         replied = excluded.replied, booked = excluded.booked, stopped = excluded.stopped,
         cost_usd_micro = excluded.cost_usd_micro;
  -- "After the flow" money by 017's rule (every payment, deposit and refund within 120 days of entry, on the entry
  -- day's row of the first step): the 018 people's money was saved before their runs existed, so it is set here.
  insert into public.flow_step_stats (id, org_id, flow_id, version_id, step_id, day, split_side, paid_minor)
  select public._uuid_v5(x.step_id::text || '|' || x.day || '|'), v_org, x.flow_id, x.version_id, x.step_id, x.day, '', x.paid
    from (select v.flow_id, v.id as version_id, v.first_step_id as step_id,
                 (r.entered_at at time zone public._engine_tz(v_org))::date as day, sum(p.amount_minor) as paid
            from public.flow_runs r
            join public.flow_versions v on v.id = r.version_id
            join public.payments p on p.org_id = v_org and p.contact_id = r.contact_id
             and p.kind in ('payment', 'deposit', 'refund')
             and p.paid_at >= r.entered_at and p.paid_at < r.entered_at + interval '120 days'
           where r.org_id = v_org and not r.is_test and r.flow_id in (
                   select fl.id from public.flows fl where fl.org_id = v_org and fl.key like 'sample\_%')
           group by 1, 2, 3, 4) x
  on conflict (step_id, day, split_side) do update set paid_minor = excluded.paid_minor;

  -- 7. Milestones: talked for 20 and Ready for 12 of October's message leads (018's P01–P20 and P01–P12), plus L01;
  --    L03 wrote "stop"; four lost journeys (price ×2, later, one with only the old free text).
  update public.contacts c
     set talked_at = coalesce(c.talked_at, t.touched_at + interval '30 minutes'),
         ready_at = case when x.n <= 12 then coalesce(c.ready_at, t.touched_at + interval '45 minutes') else c.ready_at end
    from (select k, n from unnest(array['P01','P02','P03','P04','P05','P06','P07','P08','P09','P10','P11','P12','P13',
                                        'P14','P15','P16','P17','P18','P19','P20']) with ordinality as u(k, n)) x,
         public.ad_touches t
   where c.id = public._uuid_v5(v_org::text || 'ad_sample|' || x.k)
     and t.id = public._uuid_v5(v_org::text || 'ad_sample|touch|' || x.k);
  update public.contacts set talked_at = coalesce(talked_at, timestamptz '2026-11-08 10:20+00'),
                             ready_at = coalesce(ready_at, timestamptz '2026-11-08 10:40+00')
   where id = public._uuid_v5(v_org::text || 'growth_sample|L01');
  update public.channel_identities set permission = 'withdrawn', permission_source = 'stop',
                                       permission_at = timestamptz '2026-11-10 10:00+00'
   where id = public._uuid_v5(v_org::text || 'growth_sample|identity|L03') and permission_source is distinct from 'stop';
  update public.flow_runs set stopped_at = timestamptz '2026-11-10 10:00+00'
   where id = public._uuid_v5(v_org::text || 'growth_sample|run|growth_sample|L03|sample_race_72h') and stopped_at is null;
  insert into public.opportunities (id, org_id, contact_id, subject_kind, subject_text, stage, lost_reason,
                                    lost_reason_code, opened_at, stage_at, created_at)
  select public._uuid_v5(v_org::text || 'growth_sample|journey|' || j.k), v_org, public._uuid_v5(v_org::text || 'ad_sample|' || j.k),
         'free', 'First visit', 'lost', j.note, j.code, j.at, j.at + interval '2 days', j.at
    from (values ('P05', 'price', null, timestamptz '2026-10-09 10:00+00'), ('P07', 'price', null, timestamptz '2026-10-20 10:00+00'),
                 ('P08', 'later', null, timestamptz '2026-10-25 10:00+00'),
                 ('P11', null, 'Said it is too expensive for now', timestamptz '2026-10-14 10:00+00')) as j(k, code, note, at)
  on conflict (id) do nothing;

  select count(*) into v_n from public.flow_runs r where r.org_id = v_org and r.id in (
    select public._uuid_v5(v_org::text || 'growth_sample|run|' || x.key || '|' || x.flow) from growth_sample_runs x);
  raise notice 'growth sample: % flows, % runs, % people', (select count(*) from growth_sample_flows), v_n,
    (select count(*) from growth_sample_people);
end
$seed$;
