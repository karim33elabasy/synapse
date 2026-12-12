-- Slice 009 merge_contacts, merge_contact/merge_row profile guards and patients rules (T026).
begin;
select plan(26);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

insert into auth.users (id, email) values
  ('a0000000-0000-4000-8000-00000000000a', 'pgtap.a@staff.synapse.invalid'),
  ('a1000000-0000-4000-8000-0000000000a1', 'recep.a@staff.synapse.invalid'),
  ('a2000000-0000-4000-8000-0000000000a2', 'nurse.a@staff.synapse.invalid'),
  ('b0000000-0000-4000-8000-00000000000b', 'pgtap.b@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Clinic A', '[{"name":"Main","code":"AA"}]'::jsonb,
  'a0000000-0000-4000-8000-00000000000a', 'Owner A', 'pgtap.a');
insert into fx select 'orgB', public.create_clinic('Clinic B', '[{"name":"Main","code":"BB"}]'::jsonb,
  'b0000000-0000-4000-8000-00000000000b', 'Owner B', 'pgtap.b');
reset request.jwt.claims;

insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select f.v, 'a1000000-0000-4000-8000-0000000000a1',
       (select r.id from public.roles r where r.org_id = f.v and r.key = 'receptionist'),
       'Recep A', 'recep.a'
from fx f where f.k = 'orgA';
-- A member whose role has patients.view but not patients.alerts.view.
insert into public.roles (id, org_id, key, name, is_system, permissions)
select gen_random_uuid(), f.v, null, 'viewer_only', false, '{"patients.view": true}'::jsonb
from fx f where f.k = 'orgA';
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select f.v, 'a2000000-0000-4000-8000-0000000000a2',
       (select r.id from public.roles r where r.org_id = f.v and r.name = 'viewer_only'),
       'Nurse A', 'nurse.a'
from fx f where f.k = 'orgA';
insert into fx select 'branchA', id from public.branches where org_id = (select v from fx where k = 'orgA');
insert into fx select 'ownerA', id from public.members where sign_in_name = 'pgtap.a';


create or replace function pg_temp.mid(a uuid, b uuid) returns uuid language sql as
$$ select public._uuid_v5('merge' || least(a, b)::text || greatest(a, b)::text) $$;
grant execute on function pg_temp.mid(uuid, uuid) to public;

insert into public.contacts (id, org_id, code, full_name, phone_e164, gender, lifecycle, first_branch_id, created_at)
select v.id::uuid, f.v, v.code, v.nm, v.ph, v.g, 'active', (select x.v from fx x where x.k = 'branchA'), v.ts::timestamptz
from fx f, (values
  ('c1000000-0000-4000-8000-000000000001', 'AA-A-000101', 'Old Mona', '+201001110001', 'female', '2024-01-12'),
  ('c1000000-0000-4000-8000-000000000002', 'AA-A-000102', 'Mona New', '+201001110002', 'female', '2025-03-01'),
  ('c1000000-0000-4000-8000-000000000003', 'AA-A-000103', 'Mona Third', '+201001110003', 'female', '2025-06-01'),
  ('c1000000-0000-4000-8000-000000000004', 'AA-A-000104', 'Plain Four', '+201001110004', 'female', '2025-06-02'),
  ('c1000000-0000-4000-8000-000000000005', 'AA-A-000105', 'Male Five', '+201001110005', 'male', '2025-06-03'),
  ('c1000000-0000-4000-8000-000000000006', 'AA-A-000106', 'Male Six', '+201001110006', 'male', '2025-06-04'),
  ('c1000000-0000-4000-8000-000000000007', 'AA-A-000107', 'Queue Seven', '+201001110007', 'male', '2025-06-05'),
  ('c1000000-0000-4000-8000-000000000008', 'AA-A-000108', 'Queue Eight', '+201001110008', 'male', '2025-06-06'),
  ('c1000000-0000-4000-8000-000000000009', 'AA-A-000109', 'Child Nine', '+201001110009', 'male', '2025-06-07')
) as v(id, code, nm, ph, g, ts) where f.k = 'orgA';
update public.contacts set guardian_contact_id = 'c1000000-0000-4000-8000-000000000002'
 where id = 'c1000000-0000-4000-8000-000000000009';

-- F10: the merged patient has two conversations (two channels); both must follow the merge.
insert into public.channel_identities (id, org_id, channel, address, contact_id)
select 'ce100000-0000-4000-8000-0000000000a1', f.v, 'whatsapp', '201001110002', 'c1000000-0000-4000-8000-000000000002'
  from fx f where f.k = 'orgA';
insert into public.channel_identities (id, org_id, channel, address, contact_id)
select 'ce100000-0000-4000-8000-0000000000a2', f.v, 'messenger', 'psid-mona-new', 'c1000000-0000-4000-8000-000000000002'
  from fx f where f.k = 'orgA';
insert into public.conversations (id, org_id, identity_id, contact_id)
select 'cc100000-0000-4000-8000-0000000000a1', f.v, 'ce100000-0000-4000-8000-0000000000a1', 'c1000000-0000-4000-8000-000000000002'
  from fx f where f.k = 'orgA';
insert into public.conversations (id, org_id, identity_id, contact_id)
select 'cc100000-0000-4000-8000-0000000000a2', f.v, 'ce100000-0000-4000-8000-0000000000a2', 'c1000000-0000-4000-8000-000000000002'
  from fx f where f.k = 'orgA';

insert into public.payers (id, org_id, kind, name)
select 'e1000000-0000-4000-8000-0000000000b1', f.v, 'insurance', 'B Insurance' from fx f where f.k = 'orgB';
insert into public.patient_flags (id, org_id, name)
select 'e2000000-0000-4000-8000-0000000000a1', f.v, 'PgTap Flag' from fx f where f.k = 'orgA';
insert into public.contact_flags (id, org_id, contact_id, flag_id)
select 'e3000000-0000-4000-8000-0000000000a1', f.v, 'c1000000-0000-4000-8000-000000000002', 'e2000000-0000-4000-8000-0000000000a1'
from fx f where f.k = 'orgA';
insert into public.contact_alerts (id, org_id, contact_id, kind, text, recorded_at)
select 'e4000000-0000-4000-8000-0000000000a1', f.v, 'c1000000-0000-4000-8000-000000000002', 'allergy', 'penicillin', now()
from fx f where f.k = 'orgA';

insert into public.departments (id, org_id, name)
select 'd1000000-0000-4000-8000-0000000000a1', f.v, 'Dept' from fx f where f.k = 'orgA';
insert into public.doctors (id, org_id, name, department_id)
select 'd2000000-0000-4000-8000-0000000000a1', f.v, 'Dr A', 'd1000000-0000-4000-8000-0000000000a1' from fx f where f.k = 'orgA';
insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, kind, date, starts, ends, status)
select 'd3000000-0000-4000-8000-0000000000a1', f.v, (select x.v from fx x where x.k = 'branchA'),
  'd2000000-0000-4000-8000-0000000000a1', 'c1000000-0000-4000-8000-000000000007', 'new', current_date, '10:00', '10:30', 'booked'
from fx f where f.k = 'orgA';
insert into public.queue_tickets (id, org_id, appointment_id, branch_id, doctor_id, contact_id, date, ticket_no, due_key, status)
select 'd4000000-0000-4000-8000-0000000000a1', f.v, 'd3000000-0000-4000-8000-0000000000a1', (select x.v from fx x where x.k = 'branchA'),
  'd2000000-0000-4000-8000-0000000000a1', 'c1000000-0000-4000-8000-000000000007', current_date, 'A-1', 600, 'waiting'
from fx f where f.k = 'orgA';

-- Receptionist: no patients.merge.
set local role authenticated;
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select throws_ok($$ select public.merge_contacts(pg_temp.mid('c1000000-0000-4000-8000-000000000001','c1000000-0000-4000-8000-000000000002'),
  'c1000000-0000-4000-8000-000000000001','c1000000-0000-4000-8000-000000000002','{}'::jsonb,'dup',now()) $$,
  '42501', null, '1: receptionist cannot merge');
reset role; reset request.jwt.claims;

set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select throws_ok($$ select public.merge_contacts(gen_random_uuid(), gen_random_uuid(),
  'c1000000-0000-4000-8000-000000000001','{}'::jsonb,'dup',now()) $$, 'P0001', 'not_found', '2: unknown contact');
select throws_ok($$ select public.merge_contacts(gen_random_uuid(),
  'c1000000-0000-4000-8000-000000000001','c1000000-0000-4000-8000-000000000002','{}'::jsonb,'dup',now()) $$,
  '22023', null, '3: wrong merge id');
select throws_ok($$ select public.merge_contacts(pg_temp.mid('c1000000-0000-4000-8000-000000000007','c1000000-0000-4000-8000-000000000008'),
  'c1000000-0000-4000-8000-000000000007','c1000000-0000-4000-8000-000000000008','{}'::jsonb,'dup',now()) $$,
  'P0012', null, '4: open ticket blocks merge');
select is((public.merge_contacts(pg_temp.mid('c1000000-0000-4000-8000-000000000001','c1000000-0000-4000-8000-000000000002'),
  'c1000000-0000-4000-8000-000000000002','c1000000-0000-4000-8000-000000000001','{}'::jsonb,'dup',now()) ->> 'survivor_id'),
  'c1000000-0000-4000-8000-000000000001', '5: older contact survives');
reset role; reset request.jwt.claims;

select is((select merged_into_id::text from public.contacts where id = 'c1000000-0000-4000-8000-000000000002'),
  'c1000000-0000-4000-8000-000000000001', '6: merged row points at the survivor');

set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select is((public.merge_contacts(pg_temp.mid('c1000000-0000-4000-8000-000000000001','c1000000-0000-4000-8000-000000000002'),
  'c1000000-0000-4000-8000-000000000001','c1000000-0000-4000-8000-000000000002','{}'::jsonb,'dup',now()) ->> 'already'),
  'true', '7: repeat is idempotent');
select is((public.merge_contacts(pg_temp.mid('c1000000-0000-4000-8000-000000000001','c1000000-0000-4000-8000-000000000002'),
  'c1000000-0000-4000-8000-000000000002','c1000000-0000-4000-8000-000000000001','{}'::jsonb,'dup',now()) ->> 'already'),
  'true', '8: reverse order is idempotent');
reset role; reset request.jwt.claims;

select is((select count(*)::int from public.contact_alerts where contact_id = 'c1000000-0000-4000-8000-000000000001' and deleted_at is null), 1, '9: alert moved to survivor');
select is((select count(*)::int from public.contact_flags where contact_id = 'c1000000-0000-4000-8000-000000000001' and deleted_at is null), 1, '10: flag moved to survivor');
select is((select count(*)::int from public.contact_flags where contact_id = 'c1000000-0000-4000-8000-000000000002' and deleted_at is null), 0, '11: old flag retired');
select is((select guardian_contact_id::text from public.contacts where id = 'c1000000-0000-4000-8000-000000000009'),
  'c1000000-0000-4000-8000-000000000001', '12: guardian link repointed');
select is((select count(*)::int from public.conversations where contact_id = 'c1000000-0000-4000-8000-000000000001'
  and id in ('cc100000-0000-4000-8000-0000000000a1', 'cc100000-0000-4000-8000-0000000000a2')), 2,
  '13b: both conversations of the merged patient follow the merge (F10)');
select is((select count(*)::int from public.audit_log where action = 'patient_merged' and entity_id = 'c1000000-0000-4000-8000-000000000001'), 1, '13: merge audited once');

set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select throws_ok($$ select public.merge_contact('c1000000-0000-4000-8000-000000000002', 'PATCH', '{"area":"x"}'::jsonb, now()) $$,
  'P0009', null, '14: merged contact cannot be edited');
select throws_ok(format($$ select public.merge_row('contact_flags', gen_random_uuid(), 'PUT',
  jsonb_build_object('org_id', %L, 'contact_id', 'c1000000-0000-4000-8000-000000000002', 'flag_id', 'e2000000-0000-4000-8000-0000000000a1'), now()) $$, (select v from fx where k = 'orgA')),
  'P0009', null, '15: flag on merged contact refused');
select is((public.merge_contacts(pg_temp.mid('c1000000-0000-4000-8000-000000000001','c1000000-0000-4000-8000-000000000003'),
  'c1000000-0000-4000-8000-000000000002','c1000000-0000-4000-8000-000000000003','{}'::jsonb,'dup',now()) ->> 'survivor_id'),
  'c1000000-0000-4000-8000-000000000001', '16: chain resolves to the root');
select lives_ok($$ select public.merge_contact('c1000000-0000-4000-8000-000000000004', 'PATCH',
  '{"national_id":"29001011234567","email":"a@b.co"}'::jsonb, now()) $$, '17a: profile columns accepted');
select throws_ok(format($$ select public.merge_contact('c1000000-0000-4000-8000-000000000004', 'PATCH',
  jsonb_build_object('payer_id', %L), now()) $$, 'e1000000-0000-4000-8000-0000000000b1'),
  'P0001', 'not_allowed', '18: payer from another clinic refused');
select throws_ok(format($$ select public.merge_row('contact_alerts', gen_random_uuid(), 'PUT',
  jsonb_build_object('org_id', %L, 'contact_id', 'c1000000-0000-4000-8000-000000000005', 'kind', 'pregnancy', 'text', 'x', 'recorded_at', '2026-01-01T00:00:00Z', 'recheck_on', '2026-09-01'), now()) $$, (select v from fx where k = 'orgA')),
  'P0011', null, '19: pregnancy needs a female patient');
select lives_ok(format($$ select public.merge_row('contact_alerts', 'e4000000-0000-4000-8000-0000000000a2', 'PUT',
  jsonb_build_object('org_id', %L, 'contact_id', 'c1000000-0000-4000-8000-000000000001', 'kind', 'chronic', 'text', 'SECRETTEXT', 'recorded_at', '2026-01-01T00:00:00Z'), now()) $$, (select v from fx where k = 'orgA')), '20a: alert saved');
reset role; reset request.jwt.claims;
select is((select count(*)::int from public.audit_log where action = 'alert_added' and diff::text not like '%SECRETTEXT%' and diff ->> 'kind' = 'chronic'), 1, '20: alert audit holds the kind only');

set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select lives_ok(format($$ select public.set_clinic_rules(%L, '{"patients":{"adult_age":18,"national_id_check":"loose","hijri":true}}'::jsonb) $$, (select v from fx where k = 'orgA')), '21: valid patients rules saved');
select throws_ok(format($$ select public.set_clinic_rules(%L, '{"patients":{"adult_age":30}}'::jsonb) $$, (select v from fx where k = 'orgA')), '22023', null, '22: adult_age out of range');
select throws_ok(format($$ select public.set_clinic_rules(%L, '{"patients":{"bogus":1}}'::jsonb) $$, (select v from fx where k = 'orgA')), '22023', null, '23: unknown patients key');
reset role; reset request.jwt.claims;

delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at)
select f.v, 'active', current_date - 400, current_date - 30, 'a0000000-0000-4000-8000-00000000000a', now() - interval '400 days' from fx f where f.k = 'orgA';
set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select throws_ok($$ select public.merge_contacts(pg_temp.mid('c1000000-0000-4000-8000-000000000005','c1000000-0000-4000-8000-000000000006'),
  'c1000000-0000-4000-8000-000000000005','c1000000-0000-4000-8000-000000000006','{}'::jsonb,'dup',now()) $$,
  'P0001', 'licence_ended', '24: expired licence blocks merge');
reset role; reset request.jwt.claims;

select * from finish();
rollback;
