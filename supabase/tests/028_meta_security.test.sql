-- specs/028 security review (meta-security-review.md): H1 a phone typed in a chat never links the conversation to the
-- patient who holds it; H2 a connect held for confirmation is taken only by its member for its clinic; H3 a data
-- deletion request is carried out at once and a replay changes nothing; M8 opt-out words; gate + request budget.
-- The same checks ran once against the project inside a rolled-back block (2026-12-09) and passed.
begin;
select plan(11);
create temp table fx (k text primary key, v uuid);
insert into auth.users (id, email) values ('a0280000-0000-4000-8000-00000000001a', 'pgtap.028s@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Clinic 028s', '[{"name":"Main","code":"MS"}]'::jsonb,
  'a0280000-0000-4000-8000-00000000001a', 'Owner', 'pgtap.028s');
insert into fx values ('pat', gen_random_uuid()), ('ident', gen_random_uuid()), ('conv', gen_random_uuid());
insert into public.contacts (id, org_id, code, full_name, phone_e164, lifecycle)
select (select v from fx where k = 'pat'), (select v from fx where k = 'org'), 'T028-1', 'Ahmed Salem', '+201001112223', 'active';
insert into public.channel_identities (id, org_id, channel, address, profile_name)
select (select v from fx where k = 'ident'), (select v from fx where k = 'org'), 'messenger', '9028000111', 'Ahmed S';
insert into public.conversations (id, org_id, identity_id)
select (select v from fx where k = 'conv'), (select v from fx where k = 'org'), (select v from fx where k = 'ident');

-- H1
select isnt(public.meta_person((select v from fx where k = 'org'), jsonb_build_object('conversation_id',
  (select v from fx where k = 'conv'), 'name', 'Ahmed', 'phone', '01001112223')), (select v from fx where k = 'pat'),
  'H1: a phone typed in the chat does not open the patient who holds it');
select is((select claimed_phone from public.conversations where id = (select v from fx where k = 'conv')), '+201001112223',
  'H1: the typed phone is kept as a claim on the conversation');
select isnt((select contact_id from public.channel_identities where id = (select v from fx where k = 'ident')),
  (select v from fx where k = 'pat'), 'H1: the Messenger identity is not linked to the patient');
select is((select count(*)::int from public.flow_tasks t where t.data ->> 'source' = 'ai_claim'
  and t.data ->> 'conversation_id' = (select v from fx where k = 'conv')::text), 1, 'H1: reception gets one "confirm who this is" task');

-- H2
insert into fx values ('sess', gen_random_uuid());
insert into public.meta_connect_sessions (id, org_id, member_id, secret_hash, status, expires_at)
select (select v from fx where k = 'sess'), (select v from fx where k = 'org'),
  (select id from public.members where org_id = (select v from fx where k = 'org') limit 1), repeat('a', 64), 'confirm',
  now() + interval '5 minutes';
select is(public.meta_session_take((select v from fx where k = 'sess'), (select v from fx where k = 'org'), gen_random_uuid()),
  null, 'H2: another member cannot confirm the connection');
select is(public.meta_session_take((select v from fx where k = 'sess'), gen_random_uuid(),
  (select member_id from public.meta_connect_sessions where id = (select v from fx where k = 'sess'))), null,
  'H2: nobody can attach it to another clinic');

-- H3
-- The request and the status check are two calls, as in meta-webhook: a STABLE function (meta_data_status) nested in
-- the same statement would read the snapshot taken before the request wrote its row and see nothing.
create temp table h3 (code text);
select public.meta_data_request('data_deletion', '90280001', 1800000000);
insert into h3 select code from public.meta_data_requests where meta_user_id = '90280001';
select is(public.meta_data_status((select code from h3)) ->> 'status', 'done',
  'H3: a deletion request is carried out at once');
select is(public.meta_data_request('data_deletion', '90280001', 1800000000),
  (select code from public.meta_data_requests where meta_user_id = '90280001'), 'H3: a replayed request changes nothing');

-- M8, gate, budget
select ok(public._is_opt_out(' STOP ') and public._is_opt_out(U&'\0625\0644\063A\0627\0621'), 'M8: stop words withdraw permission');
select ok(not public._is_opt_out('cancel my booking please'), 'M8: a normal sentence is not an opt-out');
select ok(public.ai_rate_take('pgtap_028', 1) and not public.ai_rate_take('pgtap_028', 1),
  'the shared request budget refuses the request over the limit');
select * from finish();
rollback;
