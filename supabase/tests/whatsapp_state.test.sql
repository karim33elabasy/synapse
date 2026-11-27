-- Review A item 14: a click never overrides real WhatsApp evidence; "Couldn't send" changes nothing
-- about the number; "wrote on WhatsApp" and "no WhatsApp" are never both true.
-- Run after 20270210100300_whatsapp_state_precedence.
begin;
select plan(7);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

insert into auth.users (id, email) values
  ('ae000000-0000-4000-8000-00000000000a', 'wa.a@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('WA A', '[{"name":"Main","code":"WA"}]'::jsonb,
  'ae000000-0000-4000-8000-00000000000a', 'Owner W', 'wa.a');
reset request.jwt.claims;

insert into public.contacts (id, org_id, code, full_name, phone_e164, lifecycle)
select v.id::uuid, (select v from fx where k = 'org'), v.code, v.nm, v.ph, 'active'
from (values ('ce000000-0000-4000-8000-000000000001', 'WA-A-000001', 'Afaf', '+201003330001'),
             ('ce000000-0000-4000-8000-000000000002', 'WA-A-000002', 'Silent', '+201003330002')) as v(id, code, nm, ph);
-- Afaf wrote to us yesterday (confirmed); Silent never did.
insert into public.channel_identities (id, org_id, channel, address, contact_id, wa_state, last_inbound_at)
select v.id::uuid, (select v from fx where k = 'org'), 'whatsapp', v.addr, v.c::uuid, v.st, v.inb::timestamptz
from (values ('ce100000-0000-4000-8000-000000000001', '+201003330001', 'ce000000-0000-4000-8000-000000000001', 'confirmed', (now() - interval '1 day')::text),
             ('ce100000-0000-4000-8000-000000000002', '+201003330002', 'ce000000-0000-4000-8000-000000000002', 'unknown', null)) as v(id, addr, c, st, inb);
insert into public.conversations (id, org_id, identity_id, contact_id)
select v.id::uuid, (select v from fx where k = 'org'), v.i::uuid, v.c::uuid
from (values ('ce200000-0000-4000-8000-000000000001', 'ce100000-0000-4000-8000-000000000001', 'ce000000-0000-4000-8000-000000000001'),
             ('ce200000-0000-4000-8000-000000000002', 'ce100000-0000-4000-8000-000000000002', 'ce000000-0000-4000-8000-000000000002')) as v(id, i, c);
insert into public.messages (id, org_id, conversation_id, direction, sent_via, state, occurred_at, body)
select v.id::uuid, (select v from fx where k = 'org'), v.conv::uuid, 'out', 'manual', 'manual_pending', now(), 'hi'
from (values ('ce300000-0000-4000-8000-000000000001', 'ce200000-0000-4000-8000-000000000001'),
             ('ce300000-0000-4000-8000-000000000002', 'ce200000-0000-4000-8000-000000000001'),
             ('ce300000-0000-4000-8000-000000000003', 'ce200000-0000-4000-8000-000000000002')) as v(id, conv);

set local role authenticated;
set local request.jwt.claims to '{"sub":"ae000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select lives_ok($$ select public.mark_manual_message('ce300000-0000-4000-8000-000000000001', 'not_sent') $$,
  '1: "Couldn''t send" is accepted');
select lives_ok($$ select public.mark_manual_message('ce300000-0000-4000-8000-000000000002', 'no_whatsapp') $$,
  '2: "no WhatsApp" on a person who wrote yesterday is accepted');
select lives_ok($$ select public.mark_manual_message('ce300000-0000-4000-8000-000000000003', 'no_whatsapp') $$,
  '3: "no WhatsApp" on a silent number is accepted');
reset role; reset request.jwt.claims;

select is((select failure_code from public.messages where id = 'ce300000-0000-4000-8000-000000000001'), 'manual_not_sent',
  '4: "Couldn''t send" closes the message without blaming the number');
select is((select wa_state from public.channel_identities where id = 'ce100000-0000-4000-8000-000000000001'), 'confirmed',
  '5: a click never overrides a person who wrote to us');
select is((select wa_state from public.channel_identities where id = 'ce100000-0000-4000-8000-000000000002'), 'none',
  '6: a silent number becomes "no WhatsApp"');
-- Afaf's number says "none" by some other path: the two tags never both show.
update public.channel_identities set wa_state = 'none', wa_state_by = 'failures'
 where id = 'ce100000-0000-4000-8000-000000000001';
select is(public._engine_computed_tag('ce000000-0000-4000-8000-000000000001', 'wrote_on_whatsapp')
          and public._engine_computed_tag('ce000000-0000-4000-8000-000000000001', 'no_whatsapp'), false,
  '7: "wrote on WhatsApp" and "no WhatsApp" are exclusive');

select * from finish();
rollback;
