-- specs/017 server contract, tests (few, by the owner's instruction): 1 rules, 2 runs, 3 guards, 4 AI (columns and
-- settings of M1; extended by T053 with M6), 5 isolation. Written against M1-M3; T027 extends group 3 (fallbacks,
-- Meta's codes, replies; needs 20261220100370_engine_safety), T036 extends group 1 (rule actions, entering by hand;
-- needs 20261220100380_engine_rules_actions), T037 extends group 1 (station 4: visit events, a corrected visit, the
-- backfill; needs 20261220100400_engine_station4), T041 extends group 3 (the coach's server parity, 3.38-3.43; needs
-- 20261220100450_engine_coach), T042 adds group 6 (presets and the daily cap; needs 20261220100600_engine_platform),
-- T053 extends group 4 (4.3-4.27; needs 20261220100500_engine_ai); the AI call log and the clinic's AI rating switch
-- add 4.28-4.37 (owner's decision 2026-11-25; needs 20270110100000_ai_log).
-- Run with tool/pgtap_wrap.py through the Supabase MCP (nothing is kept). The coach cases of group 3 are the same as
-- test/features/automation/flow_checks_test.dart (constitution IV).
begin;
select plan(138);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

insert into auth.users (id, email) values
  ('a1700000-0000-4000-8000-00000000000a', 'e17.a@staff.synapse.invalid'),
  ('b1700000-0000-4000-8000-00000000000b', 'e17.b@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Engine A', '[{"name":"Main","code":"EA"}]'::jsonb,
  'a1700000-0000-4000-8000-00000000000a', 'Owner A', 'e17.a');
insert into fx select 'orgB', public.create_clinic('Engine B', '[{"name":"Main","code":"EB"}]'::jsonb,
  'b1700000-0000-4000-8000-00000000000b', 'Owner B', 'e17.b');
reset request.jwt.claims;

-- Quiet hours off and generous limits unless a test says otherwise; Egypt prices.
update public.messaging_settings set quiet_from = 0, quiet_to = 0, weekly_cap = 50, weekly_marketing_cap = 50
 where org_id in (select v from fx where k in ('orgA', 'orgB'));
update public.organizations set settings = coalesce(settings, '{}'::jsonb) || '{"country":"EG"}'::jsonb, timezone = 'Africa/Cairo'
 where id in (select v from fx where k in ('orgA', 'orgB'));
insert into fx values ('connA', gen_random_uuid()), ('connB', gen_random_uuid());
insert into public.channel_connections (id, org_id, phone_number_id, status)
select (select v from fx where k = 'connA'), v, 'PN-A17', 'connected' from fx where k = 'orgA';
insert into public.channel_connections (id, org_id, phone_number_id, status)
select (select v from fx where k = 'connB'), v, 'PN-B17', 'connected' from fx where k = 'orgB';

create function pg_temp.v(p_k text) returns uuid language sql as $$ select v from fx where k = p_k $$;
create function pg_temp.org() returns uuid language sql as $$ select pg_temp.v('orgA') $$;

-- A person of clinic A with a confirmed WhatsApp identity and a conversation.
create function pg_temp.person(p_k text, p_phone text) returns uuid language plpgsql as $$
declare v_c uuid := gen_random_uuid(); v_i uuid := gen_random_uuid();
begin
  insert into public.contacts (id, org_id, code, full_name, phone_e164) values (v_c, pg_temp.org(), 'E17-' || p_k, 'Person ' || p_k, p_phone);
  insert into public.channel_identities (id, org_id, channel, address, contact_id, wa_state) values (v_i, pg_temp.org(), 'whatsapp', p_phone, v_c, 'confirmed');
  insert into public.conversations (id, org_id, identity_id, contact_id, connection_id) values (gen_random_uuid(), pg_temp.org(), v_i, v_c, pg_temp.v('connA'));
  insert into fx values (p_k, v_c);
  return v_c;
end $$;

create function pg_temp.template(p_k text, p_category text, p_status text, p_kind text default 'template', p_body text default 'Hello {{patient_name}}')
returns uuid language plpgsql as $$
declare v uuid := gen_random_uuid();
begin
  insert into public.message_templates (id, org_id, key, kind, category, status, body, variable_fallbacks, buttons)
  values (v, pg_temp.org(), p_k, p_kind, case when p_kind = 'template' then p_category end, p_status, p_body,
          '{"patient_name": "there"}'::jsonb, '[{"type":"quick_reply","key":"book","text":"Book"}]'::jsonb);
  insert into fx values ('t_' || p_k, v);
  return v;
end $$;

-- A flow made through save_flow_version, then switched on (the activation trigger runs the blocking checks).
create function pg_temp.flow(p_k text, p_kind text, p_priority int, p_steps jsonb, p_goal text default null, p_on boolean default true)
returns uuid language plpgsql as $$
declare v uuid := gen_random_uuid();
begin
  insert into public.flows (id, org_id, key, kind, priority, goal_event) values (v, pg_temp.org(), p_k, p_kind, p_priority, p_goal);
  perform public.save_flow_version(v, p_steps, null);
  if p_on then update public.flows set state = 'active' where id = v; end if;
  insert into fx values ('f_' || p_k, v);
  return v;
end $$;

create function pg_temp.tag(p_k text) returns uuid language plpgsql as $$
declare v uuid := gen_random_uuid();
begin
  insert into public.tags (id, org_id, key, name_en) values (v, pg_temp.org(), p_k, p_k);
  insert into fx values ('tag_' || p_k, v);
  return v;
end $$;

create function pg_temp.rule(p_k text, p_event text, p_priority int, p_actions jsonb, p_conditions jsonb default '{"all": []}')
returns uuid language plpgsql as $$
declare v uuid := gen_random_uuid();
begin
  insert into public.rules (id, org_id, key, event_key, priority, actions, conditions, state)
  values (v, pg_temp.org(), p_k, p_event, p_priority, p_actions, p_conditions, 'active');
  insert into fx values ('r_' || p_k, v);
  return v;
end $$;

create function pg_temp.event(p_contact uuid, p_type text, p_at timestamptz default now()) returns void language sql as $$
  insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, data, source)
  values (gen_random_uuid(), pg_temp.org(), p_contact, p_type, p_at, '{}'::jsonb, 'server')
$$;
create function pg_temp.run(p_flow text, p_person text) returns public.flow_runs language sql as $$
  select * from public.flow_runs where flow_id = pg_temp.v('f_' || p_flow) and contact_id = pg_temp.v(p_person)
  order by (status in ('active', 'waiting')) desc, entered_at desc limit 1
$$;
create function pg_temp.tick() returns void language sql as $$
  select public.engine_process_queue(500, pg_temp.org()); select public.engine_advance(1000, pg_temp.org());
$$;

select pg_temp.template('remind', 'utility', 'approved');
select pg_temp.template('promo', 'marketing', 'approved');
select pg_temp.template('later', 'utility', 'draft');
select pg_temp.tag(x) from unnest(array['t1', 't2', 't3', 't4', 't5', 'yes', 'lead']) x;

-- (1) Rules.
select pg_temp.flow('race', 'sales', 5, jsonb_build_array(
  jsonb_build_object('step_key', 'm1', 'kind', 'message', 'method', 'wa_auto', 'template_id', pg_temp.v('t_remind'), 'next_key', 'w1'),
  jsonb_build_object('step_key', 'w1', 'kind', 'wait', 'wait_kind', 'duration', 'wait_minutes', 600, 'next_key', 'e1'),
  jsonb_build_object('step_key', 'e1', 'kind', 'end')), 'appointment_booked');
select pg_temp.rule('lead_race', 'lead_created', 5,
  jsonb_build_array(jsonb_build_object('type', 'enter_flow', 'flow_id', pg_temp.v('f_race')),
                    jsonb_build_object('type', 'tag', 'tag_id', pg_temp.v('tag_lead'))));
select pg_temp.person('p1', '+201000017001');
select pg_temp.event(pg_temp.v('p1'), 'lead_created');
select pg_temp.tick();
select is((select count(*)::int from public.flow_runs where contact_id = pg_temp.v('p1')), 1, '1.1 an event enters the flow');
select pg_temp.event(pg_temp.v('p1'), 'lead_created');
select pg_temp.tick();
select is((select count(*)::int from public.flow_runs where contact_id = pg_temp.v('p1')), 1, '1.2 the same event again enters once');
select ok(exists (select 1 from public.contact_tags where contact_id = pg_temp.v('p1') and tag_id = pg_temp.v('tag_lead')),
  '1.3 the rule''s second action ran');
select pg_temp.rule('only_t5', 'lead_created', 4, jsonb_build_array(jsonb_build_object('type', 'tag', 'tag_id', pg_temp.v('tag_t1'))),
  jsonb_build_object('all', jsonb_build_array(jsonb_build_object('field', 'tags', 'op', 'has_any', 'value', jsonb_build_array(pg_temp.v('tag_t5'))))));
select pg_temp.person('p2', '+201000017002');
select pg_temp.event(pg_temp.v('p2'), 'lead_created');
select pg_temp.tick();
select ok(not exists (select 1 from public.contact_tags where contact_id = pg_temp.v('p2') and tag_id = pg_temp.v('tag_t1')),
  '1.4 a false condition does not fire');
select ok((select min(f.id) filter (where f.rule_id = pg_temp.v('r_lead_race')) < min(f.id) filter (where f.rule_id = pg_temp.v('r_only_t5'))
             or not exists (select 1 from public.rule_fires x where x.rule_id = pg_temp.v('r_only_t5') and x.contact_id = pg_temp.v('p2'))
           from public.rule_fires f where f.contact_id = pg_temp.v('p2')),
  '1.5 rules run in priority order');
-- A chain of tag rules: t1 -> t2 -> t3 -> t4 -> t5; the fourth level is never reached.
select pg_temp.rule('c1', 'tag_added', 5, jsonb_build_array(jsonb_build_object('type', 'tag', 'tag_id', pg_temp.v('tag_t2'))),
  jsonb_build_object('all', jsonb_build_array(jsonb_build_object('field', 'event_tag', 'op', 'in', 'value', jsonb_build_array(pg_temp.v('tag_t1'))))));
select pg_temp.rule('c2', 'tag_added', 5, jsonb_build_array(jsonb_build_object('type', 'tag', 'tag_id', pg_temp.v('tag_t3'))),
  jsonb_build_object('all', jsonb_build_array(jsonb_build_object('field', 'event_tag', 'op', 'in', 'value', jsonb_build_array(pg_temp.v('tag_t2'))))));
select pg_temp.rule('c3', 'tag_added', 5, jsonb_build_array(jsonb_build_object('type', 'tag', 'tag_id', pg_temp.v('tag_t4'))),
  jsonb_build_object('all', jsonb_build_array(jsonb_build_object('field', 'event_tag', 'op', 'in', 'value', jsonb_build_array(pg_temp.v('tag_t3'))))));
select pg_temp.rule('c4', 'tag_added', 5, jsonb_build_array(jsonb_build_object('type', 'tag', 'tag_id', pg_temp.v('tag_t5'))),
  jsonb_build_object('all', jsonb_build_array(jsonb_build_object('field', 'event_tag', 'op', 'in', 'value', jsonb_build_array(pg_temp.v('tag_t4'))))));
select pg_temp.person('p3', '+201000017003');
select public._tag(pg_temp.org(), pg_temp.v('p3'), pg_temp.v('tag_t1'), 'member', 'test', null, null);
select pg_temp.tick(); select pg_temp.tick(); select pg_temp.tick(); select pg_temp.tick();
select ok(exists (select 1 from public.contact_tags where contact_id = pg_temp.v('p3') and tag_id = pg_temp.v('tag_t4'))
          and not exists (select 1 from public.contact_tags where contact_id = pg_temp.v('p3') and tag_id = pg_temp.v('tag_t5')),
  '1.6 a chain stops at three levels');
select ok(exists (select 1 from public.engine_queue where contact_id = pg_temp.v('p3') and result = 'depth_limit'),
  '1.7 the fourth level is recorded as depth_limit');
select ok(exists (select 1 from public.rule_fires where contact_id = pg_temp.v('p3') and skipped_reason = 'self_trigger'),
  '1.8 a rule does not fire on its own event');
select pg_temp.person('p4', '+201000017004');
select pg_temp.event(pg_temp.v('p4'), 'lead_created', now() - interval '5 days');
select pg_temp.tick();
select is((select count(*)::int from public.flow_runs where contact_id = pg_temp.v('p4')), 0,
  '1.9 an offline event whose moment passed is not acted on');
-- The actions completed in T036 (migration 20261220100380_engine_rules_actions): set the rating, notify, and
-- activation's checks of both; the notify step of a flow; entering a selection by hand (T035).
insert into fx select 'role_owner', id from public.roles where org_id = pg_temp.org() and key = 'owner';
select pg_temp.rule('rate_ready', 'tag_added', 5,
  jsonb_build_array(jsonb_build_object('type', 'set_score', 'grade', 'hot'),
                    jsonb_build_object('type', 'notify', 'role_id', pg_temp.v('role_owner'), 'text_en', 'Call now')),
  jsonb_build_object('all', jsonb_build_array(jsonb_build_object('field', 'event_tag', 'op', 'in', 'value', jsonb_build_array(pg_temp.v('tag_yes'))))));
select pg_temp.person('p16', '+201000017016');
select public._tag(pg_temp.org(), pg_temp.v('p16'), pg_temp.v('tag_yes'), 'member', 'test', null, null);
select pg_temp.tick();
select is((select rating || ':' || rating_source from public.conversations where contact_id = pg_temp.v('p16')), 'hot:manual',
  '1.10 set_score rates the latest conversation by hand');
select ok(exists (select 1 from public.conversation_ratings where contact_id = pg_temp.v('p16') and source = 'manual'
                   and grade = 'hot' and by_member is null and reason = 'rule:rate_ready'),
  '1.11 the rating row is named after the rule');
select is((select count(*)::int from public.events where contact_id = pg_temp.v('p16') and event_type_key = 'engine_notify'
            and data ->> 'role_id' = pg_temp.v('role_owner')::text and data ->> 'text_en' = 'Call now'), 1,
  '1.12 notify writes one bell note for the role');
update public.rules set state = 'draft' where id = pg_temp.v('r_rate_ready');
update public.rules set actions = '[{"type": "set_score"}]'::jsonb, state = 'active' where id = pg_temp.v('r_rate_ready');
select is((select state || ':' || coalesce(activation_problem, '') from public.rules where id = pg_temp.v('r_rate_ready')),
  'draft:bad_actions', '1.13 a rating without a grade is refused on activation');
select pg_temp.flow('tell', 'care', 3, jsonb_build_array(
  jsonb_build_object('step_key', 'n1', 'kind', 'notify', 'notify_role_id', pg_temp.v('role_owner'), 'notify_text_en', 'Arrived', 'next_key', 'e1'),
  jsonb_build_object('step_key', 'e1', 'kind', 'end')));
select pg_temp.person('p17', '+201000017017');
select public.engine_enter(pg_temp.v('f_tell'), pg_temp.v('p17'), 'rule', null, '{}'::jsonb, false);
select pg_temp.tick();
select is((select count(*)::int from public.events where contact_id = pg_temp.v('p17') and event_type_key = 'engine_notify'
            and data ->> 'from_id' = pg_temp.v('f_tell')::text), 1, '1.14 a flow''s notify step writes the bell note');
select pg_temp.person('p18', '+201000017018');
set local role authenticated;
set local request.jwt.claims to '{"sub":"a1700000-0000-4000-8000-00000000000a","role":"authenticated"}';
select throws_ok(format($q$select public.engine_enter_many(%L, (select array_agg(gen_random_uuid()) from generate_series(1, 21)), null)$q$,
                        pg_temp.v('f_race')),
  'P0001', 'reason_required', '1.15 entering more than 20 people by hand needs a reason');
select is((public.engine_enter_many(pg_temp.v('f_race'), array[pg_temp.v('p18')], null)) ->> 'entered', '1',
  '1.16 a member enters a selection by hand');
reset role;
reset request.jwt.claims;
select ok(exists (select 1 from public.audit_log where entity_id = pg_temp.v('f_race') and action = 'flow_entered_by_hand'),
  '1.17 entering by hand writes one audit row');

-- Station 4 (T037, migration 20261220100400_engine_station4): a recorded service raises its event once per visit and
-- item, with the visit item as the run's subject; a corrected visit does not fire twice; the backfill asked at
-- activation (decision 10) replays the rule's service for the period chosen, only through that rule.
insert into fx values ('dep_s4', gen_random_uuid()), ('doc_s4', gen_random_uuid()), ('svc_first', gen_random_uuid()),
                      ('svc_next', gen_random_uuid());
insert into fx select 'branch_s4', id from public.branches where org_id = pg_temp.org() order by created_at limit 1;
insert into public.departments (id, org_id, name) values (pg_temp.v('dep_s4'), pg_temp.org(), 'Station four');
insert into public.doctors (id, org_id, name, department_id) values (pg_temp.v('doc_s4'), pg_temp.org(), 'Doctor S4', pg_temp.v('dep_s4'));
insert into public.catalog_items (id, org_id, department_id, kind, service_type, name, duration_min)
values (pg_temp.v('svc_first'), pg_temp.org(), pg_temp.v('dep_s4'), 'service', 'procedure', 'Procedure one', 30),
       (pg_temp.v('svc_next'), pg_temp.org(), pg_temp.v('dep_s4'), 'service', 'procedure', 'Procedure two', 30);
create function pg_temp.visit(p_person text, p_ago interval) returns uuid language plpgsql as $$
declare v uuid := gen_random_uuid(); i uuid := gen_random_uuid();
begin
  insert into public.visits (id, org_id, contact_id, branch_id, doctor_id, department_id, visited_at)
  values (v, pg_temp.org(), pg_temp.v(p_person), pg_temp.v('branch_s4'), pg_temp.v('doc_s4'), pg_temp.v('dep_s4'), now() - p_ago);
  insert into public.visit_items (id, org_id, visit_id, item_id, kind, site) values (i, pg_temp.org(), v, pg_temp.v('svc_first'), 'service', 'left');
  insert into fx values ('vis_' || p_person, v), ('vi_' || p_person, i);
  return v;
end $$;
-- Recorded before any rule listens: only a backfill can reach them.
select pg_temp.person('p31', '+201000017031');
select pg_temp.visit('p31', interval '45 days');
select pg_temp.person('p32', '+201000017032');
select pg_temp.visit('p32', interval '75 days');
select pg_temp.flow('aftercare', 'care', 5, jsonb_build_array(
  jsonb_build_object('step_key', 'w1', 'kind', 'wait', 'wait_kind', 'duration', 'wait_minutes', 600, 'next_key', 'e1'),
  jsonb_build_object('step_key', 'e1', 'kind', 'end')));
insert into fx values ('r_first_care', gen_random_uuid()), ('r_first_tag', gen_random_uuid());
insert into public.rules (id, org_id, key, event_key, event_item_id, priority, actions, conditions, state)
values (pg_temp.v('r_first_care'), pg_temp.org(), 'first_care', 'service_recorded', pg_temp.v('svc_first'), 5,
        jsonb_build_array(jsonb_build_object('type', 'enter_flow', 'flow_id', pg_temp.v('f_aftercare')),
                          jsonb_build_object('type', 'journey', 'item_id', pg_temp.v('svc_next'), 'stage', 'plan')),
        '{"all": []}'::jsonb, 'active');
select pg_temp.person('p30', '+201000017030');
select pg_temp.visit('p30', interval '1 hour');
select pg_temp.tick();
select is((select subject_kind || ':' || subject_id from pg_temp.run('aftercare', 'p30')), 'visit_item:' || pg_temp.v('vi_p30'),
  '1.18 a recorded service enters the flow with the visit item as its subject');
select ok(exists (select 1 from public.opportunities where contact_id = pg_temp.v('p30') and subject_id = pg_temp.v('svc_next')
                   and stage = 'plan' and deleted_at is null),
  '1.19 the rule opens the next service''s journey at plan');
-- The visit saved again: its item soft-deleted and inserted again.
update public.visit_items set deleted_at = now() where id = pg_temp.v('vi_p30');
insert into public.visit_items (id, org_id, visit_id, item_id, kind, site)
values (gen_random_uuid(), pg_temp.org(), pg_temp.v('vis_p30'), pg_temp.v('svc_first'), 'service', 'left');
select pg_temp.tick();
select is((select count(*)::int from public.engine_queue where contact_id = pg_temp.v('p30') and event_key = 'service_recorded'), 1,
  '1.20 a corrected visit does not fire twice');
set local role authenticated;
set local request.jwt.claims to '{"sub":"a1700000-0000-4000-8000-00000000000a","role":"authenticated"}';
select is(public.backfill_count(pg_temp.v('r_first_care'), 30), 1, '1.21 the backfill count of 30 days');
select is(public.backfill_count(pg_temp.v('r_first_care'), 60), 2, '1.22 the count follows the period');
select is(public.engine_backfill(pg_temp.v('r_first_care'), 60), 1,
  '1.23 the backfill leaves out people the rule already acted on');
reset role;
reset request.jwt.claims;
select pg_temp.tick();
select is((select entered_by || ':' || subject_id from pg_temp.run('aftercare', 'p31')), 'rule:' || pg_temp.v('vi_p31'),
  '1.24 a backfilled patient enters although the visit is old');
-- The device's answer written with the switch-on (rules.backfill_days) is replayed once, only through that rule.
insert into public.rules (id, org_id, key, event_key, event_item_id, priority, actions, conditions, state, backfill_days)
values (pg_temp.v('r_first_tag'), pg_temp.org(), 'first_tag', 'service_recorded', pg_temp.v('svc_first'), 5,
        jsonb_build_array(jsonb_build_object('type', 'tag', 'tag_id', pg_temp.v('tag_lead'))), '{"all": []}'::jsonb, 'draft', 90);
update public.rules set state = 'active' where id = pg_temp.v('r_first_tag');
select pg_temp.tick();
select ok(exists (select 1 from public.contact_tags where contact_id = pg_temp.v('p32') and tag_id = pg_temp.v('tag_lead'))
          and (select count(*) from public.flow_runs where contact_id = pg_temp.v('p32')) = 0,
  '1.25 the answer given at activation adds those people through that rule only');
select is((select backfill_days from public.rules where id = pg_temp.v('r_first_tag')), null::smallint,
  '1.26 the answer is cleared once replayed');

-- (2) Runs.
select is((select status || ':' || coalesce(waiting_for, '') from pg_temp.run('race', 'p1')) ~ '^waiting:send:', true,
  '2.1 the first step is a message: the run waits for its send');
select is((select state from public.flow_sends where run_id = (pg_temp.run('race', 'p1')).id), 'queued',
  '2.2 the automatic send is queued for flow-send');
select is((public.engine_send_result((select id from public.flow_sends where run_id = (pg_temp.run('race', 'p1')).id), 'wamid.E1', null, null)) ->> 'result',
  'sent', '2.3 a send result stores the message');
select is((public.engine_send_result((select id from public.flow_sends where run_id = (pg_temp.run('race', 'p1')).id), 'wamid.E1', null, null)) ->> 'result',
  'ignored', '2.4 the same result twice is ignored (nothing sent twice)');
select is((select count(*)::int from public.messages where send_id is not null and provider_id = 'wamid.E1'), 1, '2.5 one message row');
select pg_temp.tick();
select is((select waiting_for from pg_temp.run('race', 'p1')), 'time', '2.6 then the run waits on the wait step');
update public.flow_runs set next_at = now() - interval '1 second' where id = (pg_temp.run('race', 'p1')).id;
select pg_temp.tick();
select is((select status || '/' || end_reason from pg_temp.run('race', 'p1')), 'ended/end', '2.7 after the wait it reaches the end');

-- Branch on a button: message with a quick reply, wait for the reply, branch on the button.
select pg_temp.flow('btn', 'care', 5, jsonb_build_array(
  jsonb_build_object('step_key', 'm1', 'kind', 'message', 'method', 'wa_auto', 'template_id', pg_temp.v('t_remind'), 'next_key', 'w1'),
  jsonb_build_object('step_key', 'w1', 'kind', 'wait', 'wait_kind', 'until_event', 'wait_event', 'replied', 'wait_max_minutes', 600, 'next_key', 'b1'),
  jsonb_build_object('step_key', 'b1', 'kind', 'branch', 'condition',
    jsonb_build_object('all', jsonb_build_array(jsonb_build_object('field', 'button', 'op', 'is', 'value', jsonb_build_array('book')))),
    'next_key', 'tg', 'else_key', 'e1'),
  jsonb_build_object('step_key', 'tg', 'kind', 'tag', 'tag_id', pg_temp.v('tag_yes'), 'next_key', 'e1'),
  jsonb_build_object('step_key', 'e1', 'kind', 'end')));
select pg_temp.person('p5', '+201000017005');
select public.engine_enter(pg_temp.v('f_btn'), pg_temp.v('p5'), 'member', null, '{}'::jsonb, false);
select pg_temp.tick();
select public.engine_send_result((select id from public.flow_sends where run_id = (pg_temp.run('btn', 'p5')).id), 'wamid.E5', null, null);
select pg_temp.tick();
insert into public.messages (id, org_id, conversation_id, direction, kind, body, sent_via, state, occurred_at, reply_payload)
select gen_random_uuid(), pg_temp.org(), cv.id, 'in', 'button', 'Book', 'api', 'received', now(), 'run:' || (pg_temp.run('btn', 'p5')).id || ':book'
  from public.conversations cv where cv.contact_id = pg_temp.v('p5');
select public.engine_on_reply(cv.id, m.id) from public.conversations cv join public.messages m on m.conversation_id = cv.id
 where cv.contact_id = pg_temp.v('p5') and m.direction = 'in';
select pg_temp.tick();
select isnt((select status from pg_temp.run('btn', 'p5')), 'handed_over', '2.8 a button press never hands over');
select ok(exists (select 1 from public.contact_tags where contact_id = pg_temp.v('p5') and tag_id = pg_temp.v('tag_yes')),
  '2.9 the button routes the branch');
-- Free text, and "talk to someone", hand over a "reply stops it" run that is not waiting for a reply.
select pg_temp.person('p6', '+201000017006');
select public.engine_enter(pg_temp.v('f_race'), pg_temp.v('p6'), 'member', null, '{}'::jsonb, false);
select pg_temp.tick();
insert into public.messages (id, org_id, conversation_id, direction, kind, body, sent_via, state, occurred_at)
select gen_random_uuid(), pg_temp.org(), cv.id, 'in', 'text', 'Can I come tomorrow?', 'api', 'received', now()
  from public.conversations cv where cv.contact_id = pg_temp.v('p6');
select public.engine_on_reply(cv.id, m.id) from public.conversations cv join public.messages m on m.conversation_id = cv.id
 where cv.contact_id = pg_temp.v('p6') and m.direction = 'in';
select is((select status from pg_temp.run('race', 'p6')), 'handed_over', '2.10 free text hands the person to reception');
-- The goal ends the run from any step.
select pg_temp.person('p7', '+201000017007');
select public.engine_enter(pg_temp.v('f_race'), pg_temp.v('p7'), 'member', null, '{}'::jsonb, false);
select pg_temp.tick();
select pg_temp.event(pg_temp.v('p7'), 'appointment_booked');
select pg_temp.tick();
select is((select status from pg_temp.run('race', 'p7')), 'goal', '2.11 a booking ends the flow at the goal');
-- A new version leaves live runs on the old one.
select pg_temp.person('p8', '+201000017008');
select public.engine_enter(pg_temp.v('f_race'), pg_temp.v('p8'), 'member', null, '{}'::jsonb, false);
insert into fx select 'race_v1', current_version_id from public.flows where id = pg_temp.v('f_race');
select public.save_flow_version(pg_temp.v('f_race'), jsonb_build_array(jsonb_build_object('step_key', 'e1', 'kind', 'end')), 'v2');
update public.flows set updated_at = now() where id = pg_temp.v('f_race');
select isnt((select current_version_id from public.flows where id = pg_temp.v('f_race')), pg_temp.v('race_v1'), '2.12 the new version is published');
select is((select version_id from pg_temp.run('race', 'p8')), pg_temp.v('race_v1'), '2.13 a person inside stays on the version they entered');
-- Care before sales; same kind: higher priority replaces, a tie keeps the earlier run.
select pg_temp.flow('care1', 'care', 5, jsonb_build_array(jsonb_build_object('step_key', 'w', 'kind', 'wait', 'wait_kind', 'duration', 'wait_minutes', 600)));
select pg_temp.flow('sales5', 'sales', 5, jsonb_build_array(jsonb_build_object('step_key', 'w', 'kind', 'wait', 'wait_kind', 'duration', 'wait_minutes', 600)));
select pg_temp.flow('sales7', 'sales', 7, jsonb_build_array(jsonb_build_object('step_key', 'w', 'kind', 'wait', 'wait_kind', 'duration', 'wait_minutes', 600)));
select pg_temp.flow('sales7b', 'sales', 7, jsonb_build_array(jsonb_build_object('step_key', 'w', 'kind', 'wait', 'wait_kind', 'duration', 'wait_minutes', 600)));
select pg_temp.person('p9', '+201000017009');
select public.engine_enter(pg_temp.v('f_care1'), pg_temp.v('p9'), 'member', null, '{}'::jsonb, false);
select is((public.engine_enter(pg_temp.v('f_sales5'), pg_temp.v('p9'), 'member', null, '{}'::jsonb, false)) ->> 'reason', 'care_first',
  '2.14 a live care run blocks a sales entry');
select pg_temp.person('p10', '+201000017010');
select public.engine_enter(pg_temp.v('f_sales5'), pg_temp.v('p10'), 'member', null, '{}'::jsonb, false);
select is((public.engine_enter(pg_temp.v('f_sales7'), pg_temp.v('p10'), 'member', null, '{}'::jsonb, false)) ->> 'result', 'entered',
  '2.15 a higher priority enters');
select is((select status from pg_temp.run('sales5', 'p10')), 'replaced', '2.16 and replaces the lower run');
select is((public.engine_enter(pg_temp.v('f_sales7b'), pg_temp.v('p10'), 'member', null, '{}'::jsonb, false)) ->> 'reason', 'lower_priority',
  '2.17 a tie keeps the earlier run');
update public.flows set daily_entry_cap = 1 where id = pg_temp.v('f_care1');
select pg_temp.person('p11', '+201000017011');
select is((public.engine_enter(pg_temp.v('f_care1'), pg_temp.v('p11'), 'member', null, '{}'::jsonb, false)) ->> 'reason', 'daily_cap',
  '2.18 over the daily entry limit the person waits for the next day');

-- (3) Guards.
create function pg_temp.msg_flow(p_k text, p_template uuid, p_fb1 text default null, p_fb2 text default null)
returns uuid language sql as $$
  select pg_temp.flow(p_k, 'care', 5, jsonb_build_array(
    jsonb_build_object('step_key', 'm1', 'kind', 'message', 'method', 'wa_auto', 'fallback1', p_fb1, 'fallback2', p_fb2,
                       'template_id', p_template, 'task_title_en', 'Call', 'next_key', 'e1'),
    jsonb_build_object('step_key', 'e1', 'kind', 'end')), 'appointment_booked')
$$;
create function pg_temp.send_of(p_flow text, p_person text) returns public.flow_sends language sql as $$
  select * from public.flow_sends where run_id = (pg_temp.run(p_flow, p_person)).id order by attempt desc limit 1
$$;
select pg_temp.msg_flow('g_util', pg_temp.v('t_remind'));
select pg_temp.msg_flow('g_mkt', pg_temp.v('t_promo'));
select pg_temp.person('d1', '+201000017101');
update public.contacts set do_not_message = true where id = pg_temp.v('d1');
select public.engine_enter(pg_temp.v('f_g_util'), pg_temp.v('d1'), 'member', null, '{}'::jsonb, false);
select pg_temp.tick();
select is((select state || ':' || reason from pg_temp.send_of('g_util', 'd1')), 'skipped:do_not_message', '3.1 "do not message" at queue time');
select pg_temp.person('d2', '+201000017102');
select public.engine_enter(pg_temp.v('f_g_util'), pg_temp.v('d2'), 'member', null, '{}'::jsonb, false);
select pg_temp.tick();
update public.contacts set do_not_message = true where id = pg_temp.v('d2');
select is((public.engine_send_check((pg_temp.send_of('g_util', 'd2')).id, 'send')) ->> 'reason', 'do_not_message',
  '3.2 "do not message" set between queue and send still wins');
update public.contacts set do_not_message = false where id = pg_temp.v('d2');
update public.channel_identities set permission = 'withdrawn', permission_source = 'stop' where contact_id = pg_temp.v('d2');
select is((public.engine_send_check((pg_temp.send_of('g_util', 'd2')).id, 'send')) ->> 'reason', 'stopped', '3.3 "stop" blocks the send');
update public.channel_identities set permission = 'unknown', permission_source = null where contact_id = pg_temp.v('d2');
update public.messaging_settings set quiet_from = 0, quiet_to = 1439 where org_id = pg_temp.org();
select is((public.engine_send_check((pg_temp.send_of('g_util', 'd2')).id, 'send')) ->> 'reason', 'quiet_hours', '3.4 quiet hours wait');
update public.messaging_settings set quiet_from = 0, quiet_to = 0 where org_id = pg_temp.org();
update public.flow_sends set first_due_at = now() - interval '25 hours' where id = (pg_temp.send_of('g_util', 'd2')).id;
select is((public.engine_send_check((pg_temp.send_of('g_util', 'd2')).id, 'send')) ->> 'reason', 'expired_24h', '3.5 never more than 24 hours late');
update public.flow_sends set first_due_at = now(), not_after = now() - interval '1 minute' where id = (pg_temp.send_of('g_util', 'd2')).id;
select is((public.engine_send_check((pg_temp.send_of('g_util', 'd2')).id, 'send')) ->> 'reason', 'not_after', '3.6 never after "not after"');
update public.flow_sends set not_after = null where id = (pg_temp.send_of('g_util', 'd2')).id;
-- Weekly limits: 4 a week, 2 of them marketing (decision 1).
update public.messaging_settings set weekly_cap = 4, weekly_marketing_cap = 2 where org_id = pg_temp.org();
insert into public.messages (id, org_id, conversation_id, direction, kind, body, sent_via, state, occurred_at, run_id, pricing_category)
select gen_random_uuid(), pg_temp.org(), cv.id, 'out', 'template', 'x', 'api', 'delivered', now() - make_interval(days => x),
       (pg_temp.run('g_util', 'd2')).id, 'marketing'
  from public.conversations cv, generate_series(1, 2) x where cv.contact_id = pg_temp.v('d2');
select pg_temp.person('d3', '+201000017103');
select public.engine_enter(pg_temp.v('f_g_mkt'), pg_temp.v('d3'), 'member', null, '{}'::jsonb, false);
select pg_temp.tick();
update public.flow_sends set identity_id = (select id from public.channel_identities where contact_id = pg_temp.v('d2'))
 where id = (pg_temp.send_of('g_mkt', 'd3')).id;
select is((public.engine_send_check((pg_temp.send_of('g_mkt', 'd3')).id, 'send')) ->> 'reason', 'weekly_cap',
  '3.7 a third marketing message in a week waits');
select is((public.engine_send_check((pg_temp.send_of('g_util', 'd2')).id, 'send')) ->> 'result', 'ok',
  '3.8 a utility message still goes (2 of 4)');
update public.messaging_settings set weekly_cap = 50, weekly_marketing_cap = 50 where org_id = pg_temp.org();
-- Marketing opt-out blocks marketing and not utility.
update public.flow_sends set identity_id = null where id = (pg_temp.send_of('g_mkt', 'd3')).id;
update public.channel_identities set permission_source = 'meta_opt_out' where contact_id = pg_temp.v('d3');
select is((public.engine_send_check((pg_temp.send_of('g_mkt', 'd3')).id, 'send')) ->> 'reason', 'meta_opt_out',
  '3.9 Meta''s marketing opt-out blocks marketing');
select pg_temp.person('d4', '+201000017104');
update public.channel_identities set permission_source = 'meta_opt_out' where contact_id = pg_temp.v('d4');
select public.engine_enter(pg_temp.v('f_g_util'), pg_temp.v('d4'), 'member', null, '{}'::jsonb, false);
select pg_temp.tick();
select is((select state from pg_temp.send_of('g_util', 'd4')), 'queued', '3.10 and not utility');
-- The spending cap (decision 2): paid waits at 100%, free goes; one alert at 80% and one at 100%.
update public.messaging_settings set daily_spend_cap_usd_micro = 100000 where org_id = pg_temp.org();
update public.channel_identities set permission_source = null where contact_id = pg_temp.v('d3');
insert into public.messages (id, org_id, conversation_id, direction, kind, body, sent_via, state, occurred_at, provider_id)
select gen_random_uuid(), pg_temp.org(), cv.id, 'out', 'template', 'x', 'api', 'sent', now(), 'wamid.S' || x
  from public.conversations cv, generate_series(1, 2) x where cv.contact_id = pg_temp.v('d1');
update public.spend_days set estimated_usd_micro = 0, confirmed_usd_micro = 0, confirmed_est_usd_micro = 0
 where org_id = pg_temp.org();
select public.spend_add(pg_temp.org(), m.id, 90000, false) from public.messages m where m.provider_id = 'wamid.S1';
select is((select count(*)::int from public.platform_audit where org_id = pg_temp.org() and action = 'spend_80'), 1, '3.11 one alert at 80%');
select is((public.engine_send_check((pg_temp.send_of('g_mkt', 'd3')).id, 'send')) ->> 'reason', 'spend_cap', '3.12 a paid send waits at the cap');
update public.conversations set free_ends_at = now() + interval '2 days' where contact_id = pg_temp.v('d3');
select is((public.engine_send_check((pg_temp.send_of('g_mkt', 'd3')).id, 'send')) ->> 'result', 'ok', '3.13 a free send still goes');
select public.spend_add(pg_temp.org(), m.id, 20000, false) from public.messages m where m.provider_id = 'wamid.S2';
select public.spend_add(pg_temp.org(), m.id, 30000, true) from public.messages m where m.provider_id = 'wamid.S2';
select is((select count(*)::int from public.platform_audit where org_id = pg_temp.org() and action in ('spend_80', 'spend_100')), 2,
  '3.14 one alert at 100%, none repeated');
select is((select spend_today_usd_micro from public.messaging_settings where org_id = pg_temp.org()), 120000::bigint,
  '3.15 the owner''s line uses Meta''s price where it is known');
update public.messaging_settings set daily_spend_cap_usd_micro = 5000000 where org_id = pg_temp.org();
-- Test mode: only test numbers; side effects are "would do" lines.
select pg_temp.flow('t_flow', 'care', 5, jsonb_build_array(
  jsonb_build_object('step_key', 'tg', 'kind', 'tag', 'tag_id', pg_temp.v('tag_yes'), 'next_key', 'm1'),
  jsonb_build_object('step_key', 'm1', 'kind', 'message', 'method', 'wa_auto', 'template_id', pg_temp.v('t_remind'))), null, false);
select pg_temp.person('d5', '+201000017105');
select public.engine_enter(pg_temp.v('f_t_flow'), pg_temp.v('d5'), 'rule', null, '{}'::jsonb, true);
select pg_temp.tick();
select is((select state || ':' || reason from pg_temp.send_of('t_flow', 'd5')), 'skipped:test_only', '3.16 a test with no test number sends nothing');
select ok(not exists (select 1 from public.contact_tags where contact_id = pg_temp.v('d5') and tag_id = pg_temp.v('tag_yes'))
          and (select test_log from pg_temp.run('t_flow', 'd5')) @> '[{"would": "tag_add"}]', '3.17 a test run tags nobody: "would do"');
update public.messaging_settings set test_numbers = '+201000017999' where org_id = pg_temp.org();
select public.engine_enter(pg_temp.v('f_t_flow'), pg_temp.v('d5'), 'rule', null, '{}'::jsonb, true);
select pg_temp.tick();
select is((public.engine_render((pg_temp.send_of('t_flow', 'd5')).id)) ->> 'to', '201000017999', '3.18 a test goes to the test number only');
-- Template not approved: by hand, then a call task.
select pg_temp.msg_flow('g_fb', pg_temp.v('t_later'), 'wa_manual', 'call_task');
select pg_temp.person('d6', '+201000017106');
select public.engine_enter(pg_temp.v('f_g_fb'), pg_temp.v('d6'), 'member', null, '{}'::jsonb, false);
select pg_temp.tick();
select is((select string_agg(method || ':' || state, ',' order by attempt) from public.flow_sends where run_id = (pg_temp.run('g_fb', 'd6')).id),
  'wa_auto:fell_back,wa_manual:manual_pending', '3.19 a template not approved falls back to a manual send');
update public.messages set state = 'failed', failure_code = 'manual_no_whatsapp'
 where send_id = (select id from public.flow_sends where run_id = (pg_temp.run('g_fb', 'd6')).id and attempt = 2);
select is((select count(*)::int from public.flow_tasks where run_id = (pg_temp.run('g_fb', 'd6')).id and status = 'open'), 1,
  '3.20 "has no WhatsApp" becomes a call task');
-- The coach's blocking and warning codes (the same cases as flow_checks_test.dart).
select pg_temp.flow('c_sms', 'sales', 5, jsonb_build_array(
  jsonb_build_object('step_key', 'm1', 'kind', 'message', 'method', 'sms', 'template_id', pg_temp.v('t_remind'))), null, false);
select ok(exists (select 1 from public.check_flow((select draft_version_id from public.flows where id = pg_temp.v('f_c_sms'))) c
                   where c.code = 'method_not_ready' and c.severity = 'block'), '3.21 SMS with no ready fallback blocks');
update public.flows set state = 'active' where id = pg_temp.v('f_c_sms');
select is((select state || ':' || activation_problem from public.flows where id = pg_temp.v('f_c_sms')), 'draft:method_not_ready',
  '3.22 activation is refused and the problem named');
select pg_temp.flow('c_mkt', 'care', 5, jsonb_build_array(
  jsonb_build_object('step_key', 'm1', 'kind', 'message', 'method', 'wa_auto', 'template_id', pg_temp.v('t_promo'))), null, false);
select is((select string_agg(c.code, ',' order by c.code) from public.check_flow((select draft_version_id from public.flows where id = pg_temp.v('f_c_mkt'))) c),
  'care_not_from_treatment,marketing_in_care,no_goal', '3.23 warnings: marketing in care, no goal, not from a treatment');
select pg_temp.flow('c_loop', 'sales', 5, jsonb_build_array(
  jsonb_build_object('step_key', 'b1', 'kind', 'branch', 'next_key', 'b1', 'else_key', 'e1', 'condition',
    jsonb_build_object('all', jsonb_build_array(jsonb_build_object('field', 'replied', 'op', 'is', 'value', true)))),
  jsonb_build_object('step_key', 'e1', 'kind', 'end')), 'appointment_booked', false);
select ok(exists (select 1 from public.check_flow((select draft_version_id from public.flows where id = pg_temp.v('f_c_loop'))) c
                   where c.code = 'loop' and c.severity = 'block'), '3.24 a circle with no wait blocks');

-- Fallbacks and Meta's error codes (T027, research R7; migration 20261220100370_engine_safety).
select pg_temp.flow('g_sms', 'care', 5, jsonb_build_array(
  jsonb_build_object('step_key', 'm1', 'kind', 'message', 'method', 'sms', 'fallback1', 'call_task',
                     'template_id', pg_temp.v('t_remind'), 'task_title_en', 'Call', 'next_key', 'e1'),
  jsonb_build_object('step_key', 'e1', 'kind', 'end')), 'appointment_booked');
select pg_temp.person('f1', '+201000017201');
select public.engine_enter(pg_temp.v('f_g_sms'), pg_temp.v('f1'), 'member', null, '{}'::jsonb, false);
select pg_temp.tick();
select is((select string_agg(method || ':' || state, ',' order by attempt) from public.flow_sends where run_id = (pg_temp.run('g_sms', 'f1')).id),
  'sms:fell_back,call_task:task_open', '3.25 SMS is not ready: the send falls through to its call task');
select is((select flow_id from public.flow_tasks where run_id = (pg_temp.run('g_sms', 'f1')).id), pg_temp.v('f_g_sms'),
  '3.26 the call task names its flow');
select is((select flow_id from public.messages where sent_via = 'manual' and run_id = (pg_temp.run('g_fb', 'd6')).id), pg_temp.v('f_g_fb'),
  '3.27 the manual send names its flow');
select pg_temp.person('f2', '+201000017202');
select public.engine_enter(pg_temp.v('f_g_mkt'), pg_temp.v('f2'), 'member', null, '{}'::jsonb, false);
select pg_temp.tick();
select is((public.engine_send_result((pg_temp.send_of('g_mkt', 'f2')).id, null, 'meta_131049', null)) ->> 'result', 'skipped',
  '3.28 131049 with no fallback: skipped, not failed');
select ok((select state || ':' || reason from pg_temp.send_of('g_mkt', 'f2')) = 'skipped:marketing_limit'
          and (select marketing_held_until > now() + interval '23 hours' from public.channel_identities where contact_id = pg_temp.v('f2')),
  '3.29 marketing to that person is held for 24 hours');
select pg_temp.person('f3', '+201000017203');
select public.engine_enter(pg_temp.v('f_g_mkt'), pg_temp.v('f3'), 'member', null, '{}'::jsonb, false);
select pg_temp.tick();
select public.engine_send_result((pg_temp.send_of('g_mkt', 'f3')).id, null, 'meta_131050', null);
select is((select state || ':' || reason from pg_temp.send_of('g_mkt', 'f3'))
          || '/' || (select permission_source from public.channel_identities where contact_id = pg_temp.v('f3')),
  'skipped:meta_opt_out/meta_opt_out', '3.30 131050 stops marketing to that number only');
select pg_temp.template('sess', null, 'approved', 'session');
select pg_temp.flow('g_sess', 'care', 5, jsonb_build_array(
  jsonb_build_object('step_key', 'm1', 'kind', 'message', 'method', 'wa_auto', 'template_id', pg_temp.v('t_remind'),
                     'session_template_id', pg_temp.v('t_sess'), 'next_key', 'e1'),
  jsonb_build_object('step_key', 'e1', 'kind', 'end')), 'appointment_booked');
select pg_temp.person('f4', '+201000017204');
update public.conversations set window_ends_at = now() + interval '2 hours' where contact_id = pg_temp.v('f4');
select public.engine_enter(pg_temp.v('f_g_sess'), pg_temp.v('f4'), 'member', null, '{}'::jsonb, false);
select pg_temp.tick();
select is((select template_id from pg_temp.send_of('g_sess', 'f4')), pg_temp.v('t_sess'),
  '3.31 inside the window the conversation message is chosen');
select is((public.engine_send_result((pg_temp.send_of('g_sess', 'f4')).id, null, 'meta_131047', null)) ->> 'result', 'retry',
  '3.32 131047: the window closed at Meta, the send goes again');
select is((public.engine_send_check((pg_temp.send_of('g_sess', 'f4')).id, 'send')) ->> 'template_id', pg_temp.v('t_remind')::text,
  '3.33 as the step''s template');
select pg_temp.person('f5', '+201000017205');
select pg_temp.person('f6', '+201000017206');
select public.engine_enter(pg_temp.v('f_g_util'), pg_temp.v(x), 'member', null, '{}'::jsonb, false) from unnest(array['f5', 'f6']) x;
select pg_temp.tick();
select public.engine_send_result((pg_temp.send_of('g_util', x)).id, null, 'meta_132001', null) from unnest(array['f5', 'f6']) x;
select is((select status_reason from public.message_templates where id = pg_temp.v('t_remind'))
          || '/' || (select count(*) from public.platform_audit where org_id = pg_temp.org() and action = 'template_error'),
  'meta_132001/1', '3.34 132xxx marks the template and tells the Synapse team once a day');
update public.message_templates set status_reason = null where id = pg_temp.v('t_remind');
-- Replies (decision 4): any button is a button; "talk to someone" and free text hand over; "stop" reaches its rules.
select pg_temp.person('f7', '+201000017207');
select public.engine_enter(pg_temp.v('f_g_util'), pg_temp.v('f7'), 'member', null, '{}'::jsonb, false);
select pg_temp.tick();
create function pg_temp.reply(p_person text, p_body text, p_payload text) returns void language sql as $$
  insert into public.messages (id, org_id, conversation_id, direction, kind, body, sent_via, state, occurred_at, reply_payload)
  select gen_random_uuid(), pg_temp.org(), cv.id, 'in', case when p_payload is null then 'text' else 'button' end, p_body,
         'api', 'received', clock_timestamp(), p_payload
    from public.conversations cv where cv.contact_id = pg_temp.v(p_person);
  select public.engine_on_reply(m.conversation_id, m.id) from public.messages m
    join public.conversations cv on cv.id = m.conversation_id
   where cv.contact_id = pg_temp.v(p_person) and m.direction = 'in' order by m.occurred_at desc limit 1;
$$;
select pg_temp.reply('f7', 'Book', 'msg:' || gen_random_uuid() || ':book');
select isnt((select status from pg_temp.run('g_util', 'f7')), 'handed_over', '3.35 an Inbox button is a button: no hand-over');
select pg_temp.reply('f7', 'Talk to someone', 'msg:' || gen_random_uuid() || ':talk_to_someone');
select is((select status || '/' || end_reason from pg_temp.run('g_util', 'f7')), 'handed_over/talk_to_someone',
  '3.36 "talk to someone" hands the person to reception');
select pg_temp.rule('on_stop', 'stop', 5, jsonb_build_array(jsonb_build_object('type', 'tag', 'tag_id', pg_temp.v('tag_t5'))));
select pg_temp.reply('f7', 'STOP', null);
select ok(exists (select 1 from public.engine_queue q where q.org_id = pg_temp.org() and q.contact_id = pg_temp.v('f7')
                    and q.event_key = 'stop'), '3.37 a "stop" reply reaches the rules that listen to it');

-- The coach's server parity (T041; the same cases as flow_checks_test.dart 3.38-3.43; 3.40 needs migration
-- 20261220100450_engine_coach). Nobody enters these flows: they are checked, never run.
insert into fx values ('t_swap1', gen_random_uuid()), ('t_swap2', gen_random_uuid()), ('t_chat_old', gen_random_uuid());
insert into public.message_templates (id, org_id, key, version, kind, category, status, body)
values (pg_temp.v('t_swap1'), pg_temp.org(), 'swap', 1, 'template', 'utility', 'archived', 'Old text'),
       (pg_temp.v('t_swap2'), pg_temp.org(), 'swap', 2, 'template', 'utility', 'approved', 'New text');
insert into public.message_templates (id, org_id, key, kind, status, body)
values (pg_temp.v('t_chat_old'), pg_temp.org(), 'chat_old', 'session', 'archived', 'Hello');
select pg_temp.flow('c_swap', 'sales', 5, jsonb_build_array(
  jsonb_build_object('step_key', 'm1', 'kind', 'message', 'method', 'wa_auto', 'template_id', pg_temp.v('t_swap1'))),
  'appointment_booked', false);
select ok(not exists (select 1 from public.check_flow((select draft_version_id from public.flows where id = pg_temp.v('f_c_swap'))) c
                       where c.code = 'method_not_ready'),
  '3.38 a step on an archived version that a newer approved version replaced is ready');
select pg_temp.flow('c_chat', 'sales', 5, jsonb_build_array(
  jsonb_build_object('step_key', 'm1', 'kind', 'message', 'method', 'wa_auto', 'template_id', pg_temp.v('t_later'),
                     'session_template_id', pg_temp.v('t_chat_old'))), 'appointment_booked', false);
select ok(exists (select 1 from public.check_flow((select draft_version_id from public.flows where id = pg_temp.v('f_c_chat'))) c
                   where c.code = 'method_not_ready' and c.severity = 'block'),
  '3.39 an archived conversation message is not a ready way to send');
select pg_temp.flow('c_task', 'sales', 5, jsonb_build_array(
  jsonb_build_object('step_key', 't1', 'kind', 'task', 'task_title_en', '   ')), 'appointment_booked', false);
select ok(exists (select 1 from public.check_flow((select draft_version_id from public.flows where id = pg_temp.v('f_c_task'))) c
                   where c.code = 'malformed' and c.step_id is not null),
  '3.40 a task step whose title is only spaces is malformed');
select pg_temp.flow('c_care', 'care', 5, jsonb_build_array(
  jsonb_build_object('step_key', 'm1', 'kind', 'message', 'method', 'wa_auto', 'template_id', pg_temp.v('t_remind'))),
  'appointment_booked', false);
insert into public.rules (id, org_id, key, event_key, priority, actions, conditions, state)
values (gen_random_uuid(), pg_temp.org(), 'care_leave', 'service_recorded', 5,
        jsonb_build_array(jsonb_build_object('type', 'leave_flow', 'flow_id', pg_temp.v('f_c_care'))), '{"all": []}', 'draft');
select ok(exists (select 1 from public.check_flow((select draft_version_id from public.flows where id = pg_temp.v('f_c_care'))) c
                   where c.code = 'care_not_from_treatment'),
  '3.41 a service rule that only names the care flow does not start it from a treatment');
insert into public.rules (id, org_id, key, event_key, priority, actions, conditions, state)
values (gen_random_uuid(), pg_temp.org(), 'care_enter', 'service_recorded', 5,
        jsonb_build_array(jsonb_build_object('type', 'enter_flow', 'flow_id', pg_temp.v('f_c_care'))), '{"all": []}', 'draft');
select ok(not exists (select 1 from public.check_flow((select draft_version_id from public.flows where id = pg_temp.v('f_c_care'))) c
                       where c.code = 'care_not_from_treatment'),
  '3.42 a service rule (any state) that enters the care flow starts it from a treatment');
select pg_temp.flow('c_ya', 'sales', 5, jsonb_build_array(jsonb_build_object('step_key', 'e1', 'kind', 'end')),
  'appointment_booked', false);
select pg_temp.flow('c_xa', 'sales', 5, jsonb_build_array(
  jsonb_build_object('step_key', 'g1', 'kind', 'goto_flow', 'target_flow_id', pg_temp.v('f_c_ya'))), 'appointment_booked');
update public.flows set state = 'archived' where id = pg_temp.v('f_c_xa');
select public.save_flow_version(pg_temp.v('f_c_ya'), jsonb_build_array(
  jsonb_build_object('step_key', 'g1', 'kind', 'goto_flow', 'target_flow_id', pg_temp.v('f_c_xa'))), null);
select ok(exists (select 1 from public.check_flow((select draft_version_id from public.flows where id = pg_temp.v('f_c_ya'))) c
                   where c.code = 'loop' and c.severity = 'block'),
  '3.43 a "go to flow" circle through an archived flow blocks');

-- (4) AI (M1's settings; T053 adds 4.3-4.27: selection, claims and checks; needs 20261220100500_engine_ai).
select is((select column_default from information_schema.columns
            where table_schema = 'public' and table_name = 'ai_settings' and column_name = 'enabled'), 'false',
  '4.1 AI rating ships off (the Synapse team switches it on)');
select is((select column_default from information_schema.columns
            where table_schema = 'public' and table_name = 'engagement_settings' and column_name = 'intent_weight'), '0',
  '4.2 the AI rating does not join the temperature yet');

-- T053 (migration 20261220100500_engine_ai): the rating selection, its exclusions, the claim lock, the result checks
-- in SQL, a hand rating that holds, the temperature's weights and a low confidence ignored until checked, Rate now.
-- A message written as the writers write it (count, time), then the rating selection.
create function pg_temp.say(p_person text, p_dir text, p_n int default 1, p_at timestamptz default now() - interval '2 days')
returns void language plpgsql as $$
declare v_cv uuid := (select id from public.conversations where contact_id = pg_temp.v(p_person));
begin
  for i in 1 .. p_n loop
    insert into public.messages (id, org_id, conversation_id, direction, kind, body, sent_via, state, occurred_at)
    values (gen_random_uuid(), pg_temp.org(), v_cv, p_dir, 'text', 'hello ' || i, 'api',
            case when p_dir = 'in' then 'received' else 'sent' end, p_at + make_interval(secs => i));
  end loop;
  update public.conversations set message_count = message_count + p_n,
         last_message_at = greatest(coalesce(last_message_at, p_at), p_at + make_interval(secs => p_n))
   where id = v_cv;
  perform public.ai_mark(v_cv);
end $$;
create function pg_temp.cv(p_person text) returns public.conversations language sql as $$
  select * from public.conversations where contact_id = pg_temp.v(p_person)
$$;

select pg_temp.person('ai1', '+201000017501');
select pg_temp.say('ai1', 'in');
select ok((pg_temp.cv('ai1')).rating = 'cold' and (pg_temp.cv('ai1')).rating_source = 'automatic'
          and not (pg_temp.cv('ai1')).needs_rating,
  '4.3 one message: the automatic lowest rating, never the AI (FR-047)');
select pg_temp.person('ai2', '+201000017502');
select pg_temp.say('ai2', 'out', 3);
select ok((pg_temp.cv('ai2')).rating_source = 'automatic' and not (pg_temp.cv('ai2')).needs_rating
          and exists (select 1 from public.conversation_ratings r where r.conversation_id = (pg_temp.cv('ai2')).id
                        and r.source = 'automatic'),
  '4.4 only the clinic wrote: automatic, kept in the history, not rated');
select pg_temp.say('ai2', 'in');
select ok((pg_temp.cv('ai2')).needs_rating and (pg_temp.cv('ai2')).rating_priority = 1,
  '4.5 the person answered: waits for the AI (FR-046)');
select pg_temp.person('ai3', '+201000017503');
insert into fx values ('touch_ai3', gen_random_uuid());
insert into public.ad_touches (id, org_id, contact_id, channel, ad_id, touched_at)
values (pg_temp.v('touch_ai3'), pg_temp.org(), pg_temp.v('ai3'), 'whatsapp', 'AD-17', now() - interval '3 days');
update public.conversations set first_touch_id = pg_temp.v('touch_ai3') where contact_id = pg_temp.v('ai3');
select pg_temp.say('ai3', 'in');
select pg_temp.say('ai3', 'out');
select is((pg_temp.cv('ai3')).rating_priority, 2::smallint, '4.6 an ad lead goes first (priority 2)');
select pg_temp.person('ai4', '+201000017504');
update public.contacts set do_not_message = true where id = pg_temp.v('ai4');
select pg_temp.say('ai4', 'in');
select pg_temp.say('ai4', 'out');
select pg_temp.person('ai5', '+201000017505');
update public.channel_identities set permission = 'withdrawn' where contact_id = pg_temp.v('ai5');
select pg_temp.say('ai5', 'in');
select pg_temp.say('ai5', 'out');
select ok(not (pg_temp.cv('ai4')).needs_rating and not (pg_temp.cv('ai5')).needs_rating,
  '4.7 "do not message" and "stop" are never rated');

-- The claim: the AI switched on with a key (both rolled back with the test).
update public.ai_settings set enabled = false where id = 1;
select ok(public.ai_claim_batch(pg_temp.org(), false) ->> 'state' in ('off', 'no_key'),
  '4.8 with the AI off or no key, nothing is claimed');
update public.ai_settings set enabled = true, paused_until = null,
       key_secret_id = vault.create_secret('test-key-not-real-0123456789', 'pgtap_017_gemini_' || gen_random_uuid(), 'pgTAP')
 where id = 1;
insert into fx select 'claim1', (select (x ->> 'conversation_id')::uuid
  from jsonb_array_elements(public.ai_claim_batch(pg_temp.org(), false) -> 'items') x
  where (x ->> 'conversation_id')::uuid = (pg_temp.cv('ai2')).id);
select ok(pg_temp.v('claim1') is not null and (pg_temp.cv('ai2')).rating_claim_at is not null,
  '4.9 a waiting conversation of an ended clinic day is claimed');
select ok(not exists (select 1 from jsonb_array_elements(coalesce(public.ai_claim_batch(pg_temp.org(), false) -> 'items', '[]'))
                       x where (x ->> 'conversation_id')::uuid = (pg_temp.cv('ai2')).id),
  '4.10 a claimed conversation is not claimed again for 5 minutes');
select is(public.ai_save_rating((pg_temp.cv('ai2')).id, (pg_temp.cv('ai2')).last_message_at,
  '{"grade":"hot","score":101,"service_key":"unclear","concerns":0,"confidence":"high","reason":"x"}', 'gemini-3.1-flash-lite'),
  'invalid', '4.11 a score of 101 is refused in SQL too');
select ok((pg_temp.cv('ai2')).rating_claim_at is null and (pg_temp.cv('ai2')).needs_rating,
  '4.12 a refused result goes back to the queue');
update public.conversations set rating_claim_at = now() where contact_id = pg_temp.v('ai2');
select is(public.ai_save_rating((pg_temp.cv('ai2')).id, (pg_temp.cv('ai2')).last_message_at,
  jsonb_build_object('grade', 'hot', 'score', 80, 'service_key', 'item', 'item_id', gen_random_uuid(), 'concerns', 1,
                     'confidence', 'high', 'reason', 'x'), 'gemini-3.1-flash-lite'),
  'invalid', '4.13 a service that is not one of the clinic''s is refused');
update public.conversations set rating_claim_at = now() where contact_id = pg_temp.v('ai2');
select is(public.ai_save_rating((pg_temp.cv('ai2')).id, (pg_temp.cv('ai2')).last_message_at,
  '{"grade":"cold","score":10,"service_key":"general_checkup","concerns":5,"confidence":"high","reason":"سأل فقط"}',
  'gemini-3.1-flash-lite'), 'saved', '4.14 a good result is saved');
select ok((pg_temp.cv('ai2')).rating_source = 'ai' and (pg_temp.cv('ai2')).ai_score = 10
          and (pg_temp.cv('ai2')).ai_concerns = 5 and not (pg_temp.cv('ai2')).needs_rating
          and exists (select 1 from public.conversation_ratings r where r.conversation_id = (pg_temp.cv('ai2')).id
                        and r.source = 'ai' and r.score = 10),
  '4.15 the conversation carries the rating and the history keeps it');

-- The temperature (decision 6): engagement Ready (90) and an AI score of 10 at 50/50 make 50: Interested.
update public.channel_identities set last_reply_at = now(), median_reply_secs = 60 where contact_id = pg_temp.v('ai2');
select is(public.temperature_of(pg_temp.v('ai2')), 'hot', '4.16 weight 0: engagement alone (until trial T5)');
update public.engagement_settings set intent_weight = 50 where org_id = pg_temp.org();
select is(public.temperature_of(pg_temp.v('ai2')), 'warm', '4.17 50% intent + 50% engagement: 50 is Interested');
update public.conversations set ai_confidence = 'low', rating_checked = false where contact_id = pg_temp.v('ai2');
select is(public.temperature_of(pg_temp.v('ai2')), 'hot', '4.18 a low-confidence rating is ignored until checked');

-- A hand rating (merge_row, as the owner of A): manual, checked, holds until more than five new messages.
set local role authenticated;
set local request.jwt.claims to '{"sub":"a1700000-0000-4000-8000-00000000000a","role":"authenticated"}';
select lives_ok(format($q$select public.merge_row('conversations', %L, 'PATCH',
  '{"rating":"warm","ai_service_key":"unclear","ai_concerns":2,"ai_reason":"called back"}'::jsonb, now())$q$,
  (pg_temp.cv('ai2')).id), '4.19 a member with inbox.view changes the rating by hand');
reset role;
reset request.jwt.claims;
select ok((pg_temp.cv('ai2')).rating = 'warm' and (pg_temp.cv('ai2')).rating_source = 'manual'
          and (pg_temp.cv('ai2')).rating_checked and (pg_temp.cv('ai2')).ai_score is null
          and exists (select 1 from public.conversation_ratings r where r.conversation_id = (pg_temp.cv('ai2')).id
                        and r.source = 'manual' and r.by_member is not null),
  '4.20 the hand rating is kept with its member in the history');
select pg_temp.say('ai2', 'in', 5, now());
select ok(not (pg_temp.cv('ai2')).needs_rating, '4.21 a hand rating holds through five new messages');
select pg_temp.say('ai2', 'in', 1, now() + interval '1 minute');
select ok((pg_temp.cv('ai2')).needs_rating, '4.22 the sixth new message asks for the next AI rating (FR-053)');

-- Rate now: a member of the clinic, its daily limit; a member of another clinic cannot.
update public.ai_settings set rate_now_daily = 1 where id = 1;
set local role authenticated;
set local request.jwt.claims to '{"sub":"a1700000-0000-4000-8000-00000000000a","role":"authenticated"}';
select is((public.engine_rate_now(null, (pg_temp.cv('ai3')).id) ->> 'queued')::int, 1, '4.23 Rate now puts the conversation first');
select throws_ok(format($q$select public.engine_rate_now(null, %L)$q$, (pg_temp.cv('ai2')).id), 'P0001', 'limit_reached',
  '4.24 the clinic''s daily Rate now limit holds');
set local request.jwt.claims to '{"sub":"b1700000-0000-4000-8000-00000000000b","role":"authenticated"}';
select throws_ok(format($q$select public.engine_rate_now(null, %L)$q$, (pg_temp.cv('ai3')).id), 'P0001', 'not_allowed',
  '4.25 a member of another clinic cannot rate this clinic''s conversations');
reset role;
reset request.jwt.claims;
select is((pg_temp.cv('ai3')).rating_priority, 3::smallint, '4.26 Rate now is priority 3');
select ok(not has_function_privilege('authenticated', 'public.ai_claim_batch(uuid, boolean)', 'execute')
          and not has_function_privilege('authenticated', 'public.ai_save_rating(uuid, timestamptz, jsonb, text)', 'execute')
          and not has_function_privilege('authenticated', 'public.ai_key()', 'execute'),
  '4.27 claiming, saving and the key are server only');

-- The clinic's own switch under the platform, and the AI call log (20270110100000_ai_log).
select ok((select es.ai_platform_on from public.engagement_settings es where es.org_id = pg_temp.org()),
  '4.28 the clinic''s row mirrors the platform side (AI on with a key)');
update public.engagement_settings set ai_rating = false where org_id = pg_temp.org();
select ok(public.ai_claim_batch(pg_temp.org(), true) ->> 'state' = 'off'
          and not exists (select 1 from public.conversations cv where cv.org_id = pg_temp.org() and cv.needs_rating),
  '4.29 the clinic switched off: nothing waits for the AI and nothing is claimed');
set local role authenticated;
set local request.jwt.claims to '{"sub":"a1700000-0000-4000-8000-00000000000a","role":"authenticated"}';
select throws_ok(format($q$select public.engine_rate_now(null, %L)$q$, (pg_temp.cv('ai2')).id), 'P0001', 'ai_off',
  '4.30 Rate now is refused while the clinic''s switch is off');
select lives_ok(format($q$select public.merge_row('engagement_settings', %L, 'PATCH', '{"ai_rating":true}'::jsonb, now())$q$,
  (select es.id from public.engagement_settings es where es.org_id = pg_temp.org())),
  '4.31 the owner turns the clinic''s switch on from a device (merge_row, tags.manage)');
reset role;
reset request.jwt.claims;
select ok((select es.ai_rating from public.engagement_settings es where es.org_id = pg_temp.org())
          and (pg_temp.cv('ai2')).needs_rating,
  '4.32 on again: the waiting conversations are selected again');
update public.ai_settings set enabled = false where id = 1;
select ok(not (select es.ai_platform_on from public.engagement_settings es where es.org_id = pg_temp.org()),
  '4.33 the platform switched off reaches the clinic''s row (the app shows the switch off)');
insert into fx select 'call1', public.ai_call_log(jsonb_build_object(
  'purpose', 'conversation_rating', 'subject_kind', 'conversation',
  'subject_ids', jsonb_build_array((pg_temp.cv('ai2')).id), 'org_ids', jsonb_build_array(pg_temp.org()),
  'model', 'gemini-3.1-flash-lite', 'item_count', 1, 'outcome', 'ok', 'http_status', 200, 'latency_ms', 900,
  'source', jsonb_build_object('items', jsonb_build_array(jsonb_build_object('label', 'c1', 'msgs', '[["in","hello 1"]]'::jsonb)),
                               'services', '[{"key":"s1","name":"Cleaning"}]'::jsonb),
  'request', '{"contents":[]}'::jsonb, 'response', '{"candidates":[]}'::jsonb,
  'meta', jsonb_build_object('items', jsonb_build_array(jsonb_build_object('label', 'c1', 'conversation_id', (pg_temp.cv('ai2')).id)),
                             'results', '[{"id":"c1","grade":"cold","service":"s1"}]'::jsonb)));
select ok(exists (select 1 from public.ai_calls c where c.id = pg_temp.v('call1') and c.deleted_at is null
                    and c.retention_until > now() + interval '364 days' and c.org_ids = array[pg_temp.org()]),
  '4.34 a Gemini call is logged in full, kept a year, linked to its conversation and clinic');
select ok(not has_table_privilege('authenticated', 'public.ai_calls', 'select')
          and not has_table_privilege('authenticated', 'public.ai_call_reviews', 'select')
          and not has_function_privilege('authenticated', 'public.ai_call_log(jsonb)', 'execute'),
  '4.35 the log is server only');
set local role authenticated;
set local request.jwt.claims to '{"sub":"a1700000-0000-4000-8000-00000000000a","role":"authenticated"}';
select throws_ok($q$select public.ai_calls_list()$q$, 'P0001', 'not_allowed',
  '4.36 a clinic member cannot read the AI log (platform admins only)');
reset role;
reset request.jwt.claims;
select public.ai_review_set(pg_temp.v('call1'), (pg_temp.cv('ai2')).id, 'cold', 's1', 'just asked');
select ok((select (a ->> 'agree')::int = 1 and (a ->> 'n')::int = 1 and (a -> 'by_grade' -> 'cold' ->> 'agree')::int = 1
                  and (a ->> 'service_agree')::int = 1
             from jsonb_array_elements(public.ai_agreement(null, null, pg_temp.org())) a where a ->> 'model' = 'all'),
  '4.37 a reviewer''s grade is kept and counted in the agreement');

-- (5) Isolation and permissions, as the owner of clinic B.
select is((select permissions ->> 'automation.manage' from public.role_templates() where key = 'branch_manager'), null,
  '5.1 a branch manager views automation and does not manage it (decision 8)');
set local role authenticated;
set local request.jwt.claims to '{"sub":"b1700000-0000-4000-8000-00000000000b","role":"authenticated"}';
select is((select count(*)::int from public.flows where org_id = pg_temp.org())
        + (select count(*)::int from public.flow_versions where org_id = pg_temp.org())
        + (select count(*)::int from public.flow_steps where org_id = pg_temp.org())
        + (select count(*)::int from public.rules where org_id = pg_temp.org())
        + (select count(*)::int from public.message_templates where org_id = pg_temp.org())
        + (select count(*)::int from public.messaging_settings where org_id = pg_temp.org())
        + (select count(*)::int from public.flow_tasks where org_id = pg_temp.org())
        + (select count(*)::int from public.flow_runs where org_id = pg_temp.org())
        + (select count(*)::int from public.flow_step_stats where org_id = pg_temp.org()), 0,
  '5.2 B reads none of A''s flows, versions, steps, rules, templates, settings, tasks, runs or numbers');
select is((select count(*)::int from public.flow_runs where org_id = pg_temp.v('orgB')), 0, '5.3 runs need automation.view (none in B)');
select throws_ok(format($q$select public.merge_row('flows', %L, 'PATCH', '{"name_en":"x"}'::jsonb, now())$q$, pg_temp.v('f_race')),
  'P0001', 'not_allowed', '5.4 B cannot change A''s flow');
reset role;
reset request.jwt.claims;
select is((public.engine_render((pg_temp.send_of('g_util', 'd4')).id)) ->> 'connection_id', pg_temp.v('connA')::text,
  '5.5 a send of A uses A''s connection');

-- (6) Presets and the platform (T042, migration 20261220100600_engine_platform): a blueprint uses keys, never ids;
-- applying it to another clinic makes new rows there (flows paused, rules and templates draft, tags reused by key);
-- the daily cap is changed only by the Synapse team (decision 2).
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'p6_saved', (public.preset_save(pg_temp.org(), pg_temp.v('f_race'), 'p6_race_copy') ->> 'id')::uuid;
select ok((select content::text from public.presets where id = pg_temp.v('p6_saved')) not like '%' || pg_temp.org()::text || '%'
          and (select content::text from public.presets where id = pg_temp.v('p6_saved')) not like '%' || pg_temp.v('f_race')::text || '%'
          and (select content -> 'flows' -> 0 ->> 'key' from public.presets where id = pg_temp.v('p6_saved')) = 'race',
  '6.1 a preset saved from a clinic flow names keys, never the clinic''s ids');
insert into fx select 'p6_bp', (public.preset_save_blueprint(jsonb_build_object(
  'key', 'p6_blueprint', 'name_en', 'P6 blueprint', 'content', jsonb_build_object(
    'wording_status', 'draft',
    'tags', jsonb_build_array(jsonb_build_object('key', 'p6_reused', 'name_en', 'Reused'),
                              jsonb_build_object('key', 'p6_new', 'name_en', 'New')),
    'templates', jsonb_build_array(jsonb_build_object('key', 'p6_tpl', 'kind', 'template', 'category', 'utility',
                                     'body', 'Hello {{first_name}}', 'buttons', '[]'::jsonb)),
    'flows', jsonb_build_array(jsonb_build_object('key', 'p6_flow', 'name_en', 'P6 flow', 'kind', 'care', 'steps',
      jsonb_build_array(jsonb_build_object('step_key', 'tag_it', 'kind', 'tag', 'next_key', 'send', 'tag_key', 'p6_new', 'tag_action', 'add'),
                        jsonb_build_object('step_key', 'send', 'kind', 'message', 'next_key', 'end', 'method', 'wa_auto', 'template_key', 'p6_tpl'),
                        jsonb_build_object('step_key', 'end', 'kind', 'end')))),
    'rules', jsonb_build_array(jsonb_build_object('key', 'p6_rule', 'event_key', 'no_show',
      'conditions', jsonb_build_object('all', jsonb_build_array(jsonb_build_object('field', 'tags', 'op', 'has_none', 'value', jsonb_build_array('p6_reused')))),
      'actions', jsonb_build_array(jsonb_build_object('type', 'tag', 'tag_key', 'p6_reused'),
                                   jsonb_build_object('type', 'enter_flow', 'flow_key', 'p6_flow'))))))) ->> 'id')::uuid;
insert into public.tags (id, org_id, key, name_en) values (gen_random_uuid(), pg_temp.v('orgB'), 'p6_reused', 'Reused in B');
create temp table p6_out as select public.preset_apply(pg_temp.v('orgB'), pg_temp.v('p6_bp')) j;
grant all on p6_out to public;
select ok((select count(*) from public.flows f where f.org_id = pg_temp.v('orgB') and f.key = 'p6_flow' and f.state = 'paused'
            and f.preset_id = pg_temp.v('p6_bp') and f.draft_version_id is not null and f.current_version_id is null) = 1
          and (select count(*) from public.flow_steps s join public.flows f on f.draft_version_id = s.version_id
                where f.org_id = pg_temp.v('orgB') and f.key = 'p6_flow' and s.org_id = pg_temp.v('orgB')) = 3,
  '6.2 the preset''s flow is made paused in the target clinic with its steps');
select ok((select count(*) from public.rules r where r.org_id = pg_temp.v('orgB') and r.key = 'p6_rule' and r.state = 'draft'
            and r.actions @> jsonb_build_array(jsonb_build_object('type', 'enter_flow',
                  'flow_id', (select f.id from public.flows f where f.org_id = pg_temp.v('orgB') and f.key = 'p6_flow')))) = 1
          and (select count(*) from public.message_templates t where t.org_id = pg_temp.v('orgB') and t.key = 'p6_tpl'
                and t.status = 'draft' and t.version = 1) = 1,
  '6.3 its rule is a draft entering the new flow, its template a draft, all in the target clinic');
select ok((select count(*) from public.tags t where t.org_id = pg_temp.v('orgB') and t.key = 'p6_reused' and t.deleted_at is null) = 1
          and (select j -> 'tags_reused' from p6_out) = '["p6_reused"]'::jsonb
          and (select r.conditions #>> '{all,0,value,0}' from public.rules r where r.org_id = pg_temp.v('orgB') and r.key = 'p6_rule')
              = (select t.id::text from public.tags t where t.org_id = pg_temp.v('orgB') and t.key = 'p6_reused'),
  '6.4 a tag the clinic already has is reused by key, and conditions name its id');
select ok(not exists (select 1 from public.flows f where f.org_id = pg_temp.v('orgB') and f.key = 'p6_flow'
                        and f.id in (select x.id from public.flows x where x.org_id = pg_temp.org()))
          and (select public.preset_apply(pg_temp.v('orgB'), pg_temp.v('p6_bp')) -> 'flows' -> 0 ->> 'key') = 'p6_flow_2',
  '6.5 new ids every time: applied again, the keys get a suffix');
select is(public.spend_set_cap(pg_temp.v('orgB'), 7.5, 'pgTAP'), 7500000::bigint,
  '6.6 the Synapse team sets a clinic''s daily cap (USD 7.50)');
reset request.jwt.claims;
set local role authenticated;
set local request.jwt.claims to '{"sub":"b1700000-0000-4000-8000-00000000000b","role":"authenticated"}';
select throws_ok(format($q$select public.spend_set_cap(%L, 100)$q$, pg_temp.v('orgB')), 'P0001', 'not_allowed',
  '6.7 a clinic member (the owner) cannot change the daily cap');
select throws_ok(format($q$select public.preset_apply(%L, %L)$q$, pg_temp.v('orgB'), pg_temp.v('p6_bp')), 'P0001', 'not_allowed',
  '6.8 a clinic member cannot apply a preset');
reset role;
reset request.jwt.claims;
select ok((select daily_spend_cap_usd_micro from public.messaging_settings where org_id = pg_temp.v('orgB')) = 7500000
          and exists (select 1 from public.platform_audit a where a.action = 'spend_cap_set' and a.org_id = pg_temp.v('orgB')),
  '6.9 only the Synapse team''s change stands, with its platform_audit row');

select * from finish();
rollback;
