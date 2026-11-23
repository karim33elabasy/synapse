-- specs/016 server contract: receiving WhatsApp, tenancy of the growth tables, leads, engagement and
-- temperature, and tags. Run with tool/pgtap_wrap.py through the Supabase MCP (nothing is kept).
begin;
select plan(30);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

insert into auth.users (id, email) values
  ('a1600000-0000-4000-8000-00000000000a', 'g16.a@staff.synapse.invalid'),
  ('b1600000-0000-4000-8000-00000000000b', 'g16.b@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Growth A', '[{"name":"Main","code":"GA"}]'::jsonb,
  'a1600000-0000-4000-8000-00000000000a', 'Owner A', 'g16.a');
insert into fx select 'orgB', public.create_clinic('Growth B', '[{"name":"Main","code":"GB"}]'::jsonb,
  'b1600000-0000-4000-8000-00000000000b', 'Owner B', 'g16.b');
reset request.jwt.claims;

insert into fx values ('connA', gen_random_uuid()), ('connB', gen_random_uuid());
insert into public.channel_connections (id, org_id, phone_number_id, status)
select (select v from fx where k = 'connA'), v, 'PN-A16', 'connected' from fx where k = 'orgA';
insert into public.channel_connections (id, org_id, phone_number_id, status)
select (select v from fx where k = 'connB'), v, 'PN-B16', 'connected' from fx where k = 'orgB';

-- A notice with one message: (phone number id, sender digits, message id, text, unix time, referral or null).
create function pg_temp.msg(p_pn text, p_from text, p_id text, p_text text, p_ts bigint, p_ref jsonb default null)
returns jsonb language sql as $$
  select jsonb_build_object('entry', jsonb_build_array(jsonb_build_object('changes', jsonb_build_array(jsonb_build_object(
    'field', 'messages', 'value', jsonb_build_object(
      'metadata', jsonb_build_object('phone_number_id', p_pn),
      'contacts', jsonb_build_array(jsonb_build_object('wa_id', p_from, 'profile', jsonb_build_object('name', 'Lead ' || p_from))),
      'messages', jsonb_build_array(jsonb_build_object('id', p_id, 'from', p_from, 'timestamp', p_ts::text, 'type', 'text',
        'text', jsonb_build_object('body', p_text)) || coalesce(jsonb_build_object('referral', p_ref), '{}'::jsonb))))))))
$$;
create function pg_temp.st(p_pn text, p_id text, p_status text, p_ts bigint, p_code text default null)
returns jsonb language sql as $$
  select jsonb_build_object('entry', jsonb_build_array(jsonb_build_object('changes', jsonb_build_array(jsonb_build_object(
    'field', 'messages', 'value', jsonb_build_object(
      'metadata', jsonb_build_object('phone_number_id', p_pn),
      'statuses', jsonb_build_array(jsonb_build_object('id', p_id, 'status', p_status, 'timestamp', p_ts::text)
        || case when p_code is null then '{}'::jsonb
                else jsonb_build_object('errors', jsonb_build_array(jsonb_build_object('code', p_code::int))) end)))))))
$$;
-- An outbound API message in a conversation, already sent with provider id p_pid at p_at.
create function pg_temp.out_msg(p_conv uuid, p_pid text, p_at timestamptz)
returns void language sql as $$
  insert into public.messages (id, org_id, conversation_id, direction, body, sent_via, state, provider_id, sent_at, occurred_at)
  select gen_random_uuid(), c.org_id, c.id, 'out', 'hello', 'api', 'sent', p_pid, p_at, p_at
  from public.conversations c where c.id = p_conv
$$;
create function pg_temp.conv(p_org text, p_addr text) returns uuid language sql as $$
  select c.id from public.conversations c join public.channel_identities i on i.id = c.identity_id
  where i.org_id = (select v from fx where k = p_org) and i.address = p_addr
$$;
create function pg_temp.now_s(p_minus interval default '0'::interval) returns bigint language sql as $$
  select extract(epoch from now() - p_minus)::bigint
$$;

-- (1) The same notice twice gives one message; an older status changes nothing.
select is(public.wa_ingest((select v from fx where k = 'connA'), pg_temp.msg('PN-A16', '201000001601', 'wamid.G1', 'hi', pg_temp.now_s('10 minutes')))->>'result',
  'stored', 'a new message is stored');
select is(public.wa_ingest((select v from fx where k = 'connA'), pg_temp.msg('PN-A16', '201000001601', 'wamid.G1', 'hi', pg_temp.now_s('10 minutes')))->>'result',
  'duplicate', 'the same message again is a duplicate');
select is((select count(*)::int from public.messages where provider_id = 'wamid.G1'), 1, 'one message kept');
select pg_temp.out_msg(pg_temp.conv('orgA', '+201000001601'), 'wamid.O1', now() - interval '5 minutes');
select public.wa_ingest((select v from fx where k = 'connA'), pg_temp.st('PN-A16', 'wamid.O1', 'read', pg_temp.now_s()));
select public.wa_ingest((select v from fx where k = 'connA'), pg_temp.st('PN-A16', 'wamid.O1', 'delivered', pg_temp.now_s()));
select is((select state from public.messages where provider_id = 'wamid.O1'), 'read', 'a delivered status after read keeps read');
select isnt((select delivered_at from public.messages where provider_id = 'wamid.O1'), null, 'read fills the delivered time');

-- (2) Clinic B's number at clinic A's address is dropped; A reads nothing of B.
select is(public.wa_ingest((select v from fx where k = 'connA'), pg_temp.msg('PN-B16', '201000001699', 'wamid.X1', 'x', pg_temp.now_s()))->>'result',
  'dropped', 'a notice for another number is dropped');
select is((select count(*)::int from public.messages where provider_id = 'wamid.X1'), 0, 'nothing stored from it');
select public.wa_ingest((select v from fx where k = 'connB'), pg_temp.msg('PN-B16', '201000001602', 'wamid.B1', 'b', pg_temp.now_s()));
insert into public.tags (id, org_id, key, name_en) select gen_random_uuid(), v, 'b_tag', 'B tag' from fx where k = 'orgB';

-- (3) Leads and patients.
select is((select lifecycle from public.contacts c join public.conversations cv on cv.contact_id = c.id
           where cv.id = pg_temp.conv('orgA', '+201000001601')), 'lead', 'an unknown number becomes a lead');
select is((select count(*)::int from public.opportunities o join public.conversations cv on cv.contact_id = o.contact_id
           where cv.id = pg_temp.conv('orgA', '+201000001601') and o.stage = 'lead'), 1, 'the lead has one opportunity');
insert into public.contacts (id, org_id, code, full_name, phone_e164)
select gen_random_uuid(), v, 'P-1603', 'Patient Three', '+201000001603' from fx where k = 'orgA';
select public.wa_ingest((select v from fx where k = 'connA'),
  pg_temp.msg('PN-A16', '201000001603', 'wamid.G3', 'booking', pg_temp.now_s(), '{"source_id":"AD16","ctwa_clid":"C16","headline":"Braces"}'));
select is((select c.code from public.contacts c join public.conversations cv on cv.contact_id = c.id
           where cv.id = pg_temp.conv('orgA', '+201000001603')), 'P-1603', 'a patient''s number is attached to the patient');
select isnt((select first_touch_id from public.contacts where code = 'P-1603'), null, 'the ad becomes the first touch');
insert into public.contacts (id, org_id, code, full_name, phone_e164)
select gen_random_uuid(), v, 'P-1604' || x, 'Shared ' || x, '+201000001604' from fx, generate_series(1, 2) x where k = 'orgA';
select public.wa_ingest((select v from fx where k = 'connA'), pg_temp.msg('PN-A16', '201000001604', 'wamid.G4', 'who', pg_temp.now_s()));
select ok((select needs_person and contact_id is null from public.conversations where id = pg_temp.conv('orgA', '+201000001604')),
  'a shared number asks reception who is writing');
select is((select pending_phone from public.conversations where id = pg_temp.conv('orgA', '+201000001601')), null,
  'no typed number, nothing pending');
select public.wa_ingest((select v from fx where k = 'connA'), pg_temp.msg('PN-A16', '201000001601', 'wamid.G5', 'رقمي ٠١٠٠٠٠٠١٦٠٩', pg_temp.now_s()));
select is((select pending_phone from public.conversations where id = pg_temp.conv('orgA', '+201000001601')), '+201000001609',
  'a number typed in Arabic digits waits for reception');

-- (4) Engagement and temperature.
insert into fx values ('lead1', (select contact_id from public.conversations where id = pg_temp.conv('orgA', '+201000001601')));
select is(public.temperature_of((select v from fx where k = 'lead1')), 'hot', 'a quick reply within two days is hot');
select is(public.engagement_of((select identity_id from public.conversations where id = pg_temp.conv('orgA', '+201000001601'))),
  'engaged', 'a reply in 14 days is engaged');
select public.wa_ingest((select v from fx where k = 'connA'), pg_temp.msg('PN-A16', '201000001605', 'wamid.G6', 'one', pg_temp.now_s()));
select is((select c.temperature from public.contacts c join public.conversations cv on cv.contact_id = c.id
           where cv.id = pg_temp.conv('orgA', '+201000001605')), 'not_yet', 'a single message is not rated yet');
select is((select rating from public.conversations where id = pg_temp.conv('orgA', '+201000001605')), 'cold',
  'a single-message chat gets the lowest rating automatically');
-- Three of our messages read with no reply, the person wrote 20 days ago.
update public.channel_identities set last_inbound_at = now() - interval '20 days', last_reply_at = now() - interval '20 days'
 where id = (select identity_id from public.conversations where id = pg_temp.conv('orgA', '+201000001605'));
select pg_temp.out_msg(pg_temp.conv('orgA', '+201000001605'), 'wamid.R' || x, now() - make_interval(days => x)) from generate_series(1, 3) x;
select public.wa_ingest((select v from fx where k = 'connA'), pg_temp.st('PN-A16', 'wamid.R' || x, 'read', pg_temp.now_s())) from generate_series(1, 3) x;
select is(public.engagement_of((select identity_id from public.conversations where id = pg_temp.conv('orgA', '+201000001605'))),
  'reads_no_reply', 'three read and unanswered is "reads, no reply"');
select public.wa_ingest((select v from fx where k = 'connA'), pg_temp.msg('PN-A16', '201000001605', 'wamid.G7', 'stop', pg_temp.now_s()));
select is((select c.temperature from public.contacts c join public.conversations cv on cv.contact_id = c.id
           where cv.id = pg_temp.conv('orgA', '+201000001605')), 'not_interested', '"stop" makes the person not interested');
select is(public.engagement_of((select identity_id from public.conversations where id = pg_temp.conv('orgA', '+201000001605'))),
  'said_no', 'and their engagement "said no"');
select pg_temp.out_msg(pg_temp.conv('orgA', '+201000001603'), 'wamid.F' || x, now()) from generate_series(1, 2) x;
select public.wa_ingest((select v from fx where k = 'connA'), pg_temp.st('PN-A16', 'wamid.F' || x, 'failed', pg_temp.now_s(), '131026')) from generate_series(1, 2) x;
select is((select wa_state from public.channel_identities i join public.conversations cv on cv.identity_id = i.id
           where cv.id = pg_temp.conv('orgA', '+201000001603')), 'none', 'two "not on WhatsApp" failures mark the number');
select is((select temperature from public.contacts where code = 'P-1603'), 'unreachable', 'and the person unreachable');

-- (5) Tags, acting as the owner of clinic A.
insert into fx values ('tagT', gen_random_uuid());
insert into public.tags (id, org_id, key, name_en, kind, default_days)
select (select v from fx where k = 'tagT'), v, 'g16_temp', 'Temporary', 'temporary', 3 from fx where k = 'orgA';
insert into public.tags (id, org_id, key, name_en)
select gen_random_uuid(), v, 'g16_n' || x, 'N' || x from fx, generate_series(1, 101) x where k = 'orgA';
set local role authenticated;
set local request.jwt.claims to '{"sub":"a1600000-0000-4000-8000-00000000000a","role":"authenticated"}';
select is((select count(*)::int from public.conversations where org_id = (select v from fx where k = 'orgB')), 0, 'A sees no conversation of B');
select is((select count(*)::int from public.messages where org_id = (select v from fx where k = 'orgB')), 0, 'A sees no message of B');
select is((select count(*)::int from public.tags where org_id = (select v from fx where k = 'orgB')), 0, 'A sees no tag of B');
select is(public.tag_contact((select v from fx where k = 'lead1'), (select v from fx where k = 'tagT'), now() - interval '1 minute'),
  'added', 'a member adds a tag');
select throws_ok($$ select public.tag_contact((select v from fx where k = 'lead1'), t.id) from public.tags t
                    where t.key like 'g16_n%' order by t.key $$, 'P0001', 'too_many_tags', 'the 101st tag is refused');
reset role;
select is((public.growth_nightly()->>'tags_ended')::int >= 1, true, 'the nightly job ends the temporary tag');
select ok(not exists (select 1 from public.contact_tags where tag_id = (select v from fx where k = 'tagT'))
  and exists (select 1 from public.tag_history where tag_id = (select v from fx where k = 'tagT') and action = 'ended'),
  'an ended tag leaves contact_tags and stays in the history');

select * from finish();
rollback;
