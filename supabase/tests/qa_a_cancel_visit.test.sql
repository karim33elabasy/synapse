-- QA round F11 (counts read through _person_attended): cancelling a visit recorded in error; it leaves every count; a live invoice blocks it.
begin;
select plan(9);
create temp table fx (k text primary key, v uuid);
grant all on fx to public;
insert into auth.users (id, email) values
  ('af200000-0000-4000-8000-00000000000a', 'cancel.a@staff.synapse.invalid'),
  ('af200000-0000-4000-8000-00000000000b', 'cancel.b@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Cancel A', '[{"name":"Main","code":"CA"}]'::jsonb,
  'af200000-0000-4000-8000-00000000000a', 'Owner C', 'cancel.a');
reset request.jwt.claims;
insert into fx select 'branch', id from public.branches where org_id = (select v from fx where k = 'org');
insert into public.departments (id, org_id, name)
select 'df200000-0000-4000-8000-000000000001', v, 'Dept' from fx where k = 'org';
insert into public.doctors (id, org_id, name, department_id)
select 'df200000-0000-4000-8000-000000000002', v, 'Dr C', 'df200000-0000-4000-8000-000000000001' from fx where k = 'org';
insert into public.contacts (id, org_id, code, full_name, phone_e164, lifecycle, first_branch_id)
select 'cf200000-0000-4000-8000-000000000001', (select v from fx where k = 'org'), 'CA-A-000001', 'Visit Patient',
       '+201004440001', 'active', (select v from fx where k = 'branch');
insert into public.visits (id, org_id, contact_id, branch_id, doctor_id, visited_at)
select x.id::uuid, (select v from fx where k = 'org'), 'cf200000-0000-4000-8000-000000000001',
       (select v from fx where k = 'branch'), 'df200000-0000-4000-8000-000000000002', now() - interval '1 hour'
from (values ('ef200000-0000-4000-8000-000000000001'), ('ef200000-0000-4000-8000-000000000002')) as x(id);

select isnt((select first_at from public._person_attended((select v from fx where k = 'org'),
  array['cf200000-0000-4000-8000-000000000001'::uuid])), null, '1: with visits the patient has attended');

-- a live invoice blocks the cancel
insert into public.invoices (id, org_id, number, contact_id, branch_id, visit_id, currency, subtotal_minor, total_minor,
                             line_count, issued_at, issued_by)
select 'ff200000-0000-4000-8000-000000000001', (select v from fx where k = 'org'), 'CA-A-I000001',
       'cf200000-0000-4000-8000-000000000001', (select v from fx where k = 'branch'),
       'ef200000-0000-4000-8000-000000000002', 'EGP', 10000, 10000, 1, now(), (select id from public.members where org_id = (select v from fx where k = 'org') limit 1);

set local role authenticated;
set local request.jwt.claims to '{"sub":"af200000-0000-4000-8000-00000000000b","role":"authenticated"}';
select throws_ok($$ select public.cancel_visit('ef200000-0000-4000-8000-000000000001', 'entered by mistake') $$,
  '42501', 'not_allowed', '2: someone outside the clinic cannot cancel');
set local request.jwt.claims to '{"sub":"af200000-0000-4000-8000-00000000000a","role":"authenticated"}';
select throws_ok($$ select public.cancel_visit('ef200000-0000-4000-8000-000000000001', ' ') $$,
  'P0001', 'reason_required', '3: a reason is required');
select throws_ok($$ select public.cancel_visit('ef200000-0000-4000-8000-000000000002', 'entered by mistake') $$,
  'P0001', 'visit_has_invoice', '4: a visit with a live invoice cannot be cancelled');
select lives_ok($$ select public.cancel_visit('ef200000-0000-4000-8000-000000000001', 'entered by mistake') $$,
  '5: the owner cancels a visit with no invoice');
reset role; reset request.jwt.claims;
select is((select count(*)::int from public.visits where contact_id = 'cf200000-0000-4000-8000-000000000001'
            and deleted_at is null), 1, '6: the cancelled visit no longer counts');
select is((select count(*)::int from public.audit_log where action = 'visit_cancelled' and reason = 'entered by mistake'),
  1, '7: the cancel is in the audit log');

-- void the only invoice of the other visit, then cancel it: the patient has no live visit left
insert into public.invoice_voids (id, org_id, invoice_id, reason_code, voided_by, voided_at)
select 'fe200000-0000-4000-8000-000000000001', (select v from fx where k = 'org'),
       'ff200000-0000-4000-8000-000000000001', 'entered_in_error', (select id from public.members where org_id = (select v from fx where k = 'org') limit 1), now();
set local role authenticated;
set local request.jwt.claims to '{"sub":"af200000-0000-4000-8000-00000000000a","role":"authenticated"}';
select lives_ok($$ select public.cancel_visit('ef200000-0000-4000-8000-000000000002', 'invoice voided, visit was a mistake') $$,
  '8: once the invoice is voided the visit can be cancelled');
reset role; reset request.jwt.claims;
select is((select first_at from public._person_attended((select v from fx where k = 'org'),
  array['cf200000-0000-4000-8000-000000000001'::uuid])), null,
  '9: with every visit cancelled the patient has not attended in the counts');
select * from finish();
rollback;
