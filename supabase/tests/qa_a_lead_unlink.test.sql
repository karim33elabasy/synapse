-- QA round F1: a fold names its actor, a desk registration is not folded silently, an unlink restores the lead.
begin;
select plan(15);
create temp table fx (k text primary key, v uuid);
grant all on fx to public;
insert into auth.users (id, email) values
  ('af100000-0000-4000-8000-00000000000a', 'unlink.a@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Unlink A', '[{"name":"Main","code":"UA"}]'::jsonb,
  'af100000-0000-4000-8000-00000000000a', 'Owner U', 'unlink.a');
reset request.jwt.claims;
insert into fx select 'branch', id from public.branches where org_id = (select v from fx where k = 'org');
insert into fx select 'owner', id from public.members where org_id = (select v from fx where k = 'org') limit 1;

-- a lead with a conversation, then patients registered with the same phone and name
insert into public.contacts (id, org_id, code, full_name, phone_e164, lifecycle, first_branch_id)
select v.id::uuid, (select v from fx where k = 'org'), v.code, v.nm, v.ph, v.lc, (select v from fx where k = 'branch')
from (values
  ('cf100000-0000-4000-8000-000000000001', 'UA-L-000001', 'Karim Adel', '+201003330001', 'lead'),
  ('cf100000-0000-4000-8000-000000000011', 'UA-L-000002', 'Mona Fawzy', '+201003330002', 'lead')
) as v(id, code, nm, ph, lc);

-- the patient registered by the owner in the app (created_by set): no silent fold
insert into public.contacts (id, org_id, code, full_name, phone_e164, lifecycle, first_branch_id, created_by)
values ('cf100000-0000-4000-8000-000000000002', (select v from fx where k = 'org'), 'UA-A-000001', 'Karim Adel',
        '+201003330001', 'active', (select v from fx where k = 'branch'), (select v from fx where k = 'owner'));
select is((select lifecycle from public.contacts where id = 'cf100000-0000-4000-8000-000000000001'), 'lead',
  '1: a patient registered by a member does not absorb the lead on its own');

-- a patient created by the system (no member): folds, with no actor
insert into public.contacts (id, org_id, code, full_name, phone_e164, lifecycle, first_branch_id)
values ('cf100000-0000-4000-8000-000000000012', (select v from fx where k = 'org'), 'UA-A-000002', 'Mona Fawzy',
        '+201003330002', 'active', (select v from fx where k = 'branch'));
select is((select lifecycle from public.contacts where id = 'cf100000-0000-4000-8000-000000000011'), 'merged',
  '2: a system-made patient still folds the matching lead');

insert into public.channel_identities (id, org_id, channel, address, contact_id)
values ('ce100000-0000-4000-8000-000000000001', (select v from fx where k = 'org'), 'whatsapp', '201003330001',
        'cf100000-0000-4000-8000-000000000001');
insert into public.conversations (id, org_id, identity_id, contact_id)
values ('cc100000-0000-4000-8000-000000000001', (select v from fx where k = 'org'),
        'ce100000-0000-4000-8000-000000000001', 'cf100000-0000-4000-8000-000000000001');

-- the owner links the first lead explicitly (as the register sheet does after "Link")
set local role authenticated;
set local request.jwt.claims to '{"sub":"af100000-0000-4000-8000-00000000000a","role":"authenticated"}';
select lives_ok($$ select public.link_lead('cf100000-0000-4000-8000-000000000001', 'cf100000-0000-4000-8000-000000000002') $$,
  '3: the explicit link works');
reset role; reset request.jwt.claims;
select is((select actor_member_id from public.audit_log where action = 'patient_merged'
            and entity_id = 'cf100000-0000-4000-8000-000000000002'),
          (select v from fx where k = 'owner'), '4: the audit row names the member who linked');
select is((select contact_id from public.conversations where id = 'cc100000-0000-4000-8000-000000000001'),
          'cf100000-0000-4000-8000-000000000002'::uuid, '5: the lead''s conversation moved to the patient');
select is((select actor_member_id from public.audit_log where action = 'patient_merged'
            and entity_id = 'cf100000-0000-4000-8000-000000000012' and diff ->> 'mode' = 'auto_wa'), null,
  '6: the system fold has no actor (nobody to name)');

set local role authenticated;
set local request.jwt.claims to '{"sub":"af100000-0000-4000-8000-00000000000a","role":"authenticated"}';
select is((select count(*)::int from public.lead_folds_of('cf100000-0000-4000-8000-000000000002')), 1,
  '7: the patient file can list the fold to undo');
select throws_ok($$ select public.unlink_lead(public._uuid_v5('merge' || least('cf100000-0000-4000-8000-000000000001'::uuid, 'cf100000-0000-4000-8000-000000000002'::uuid)::text || greatest('cf100000-0000-4000-8000-000000000001'::uuid, 'cf100000-0000-4000-8000-000000000002'::uuid)::text), ' ') $$, 'P0001', 'reason_required', '8: an unlink needs a reason');
select lives_ok($$ select public.unlink_lead(public._uuid_v5('merge' || least('cf100000-0000-4000-8000-000000000001'::uuid, 'cf100000-0000-4000-8000-000000000002'::uuid)::text || greatest('cf100000-0000-4000-8000-000000000001'::uuid, 'cf100000-0000-4000-8000-000000000002'::uuid)::text), 'different people') $$, '9: the owner unlinks it');
reset role; reset request.jwt.claims;
select is((select lifecycle || '/' || coalesce(merged_into_id::text, '-') from public.contacts
            where id = 'cf100000-0000-4000-8000-000000000001'), 'lead/-', '10: the lead is a lead again');
select is((select contact_id from public.conversations where id = 'cc100000-0000-4000-8000-000000000001'),
          'cf100000-0000-4000-8000-000000000001'::uuid, '11: and its conversation is back');
select is((select count(*)::int from public.audit_log where action = 'lead_unlinked' and reason = 'different people'),
          1, '12: the unlink is in the audit log');

-- two leads of one person (WhatsApp and Messenger) joined: the survivor stays a lead, and it can be undone
insert into public.contacts (id, org_id, code, full_name, phone_e164, lifecycle, first_branch_id)
select v.id::uuid, (select v from fx where k = 'org'), v.code, v.nm, v.ph, 'lead', (select v from fx where k = 'branch')
from (values
  ('cf100000-0000-4000-8000-0000000000a1', 'UA-L-000011', 'Hoda Said', '+201003330021'),
  ('cf100000-0000-4000-8000-0000000000a2', 'UA-L-000012', 'Hoda Said', '+201003330022')
) as v(id, code, nm, ph);
set local role authenticated;
set local request.jwt.claims to '{"sub":"af100000-0000-4000-8000-00000000000a","role":"authenticated"}';
select lives_ok($$ select public.link_lead('cf100000-0000-4000-8000-0000000000a2', 'cf100000-0000-4000-8000-0000000000a1') $$,
  '13: a lead is linked to another lead of the same person');
reset role; reset request.jwt.claims;
select is((select lifecycle from public.contacts where id = 'cf100000-0000-4000-8000-0000000000a1'), 'lead',
  '14: two leads joined are still one lead (not turned into a patient)');
select is((select lifecycle from public.contacts where id = 'cf100000-0000-4000-8000-0000000000a2'), 'merged',
  '15: and the second one is folded into it');
select * from finish();
rollback;
