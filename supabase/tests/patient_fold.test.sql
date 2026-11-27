-- Review A item 15: one fold routine for every merge path, a required merge reason in the audit row,
-- and root-aware automation (contact_ids_of). Run after 20270210100200_one_fold_routine.
begin;
select plan(12);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

insert into auth.users (id, email) values
  ('af000000-0000-4000-8000-00000000000a', 'fold.a@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Fold A', '[{"name":"Main","code":"FA"}]'::jsonb,
  'af000000-0000-4000-8000-00000000000a', 'Owner F', 'fold.a');
reset request.jwt.claims;
insert into fx select 'branch', id from public.branches where org_id = (select v from fx where k = 'org');

insert into public.contacts (id, org_id, code, full_name, phone_e164, lifecycle, first_branch_id, created_at)
select v.id::uuid, (select v from fx where k = 'org'), v.code, v.nm, v.ph, v.lc, (select v from fx where k = 'branch'), v.ts::timestamptz
from (values
  ('cf000000-0000-4000-8000-000000000001', 'FA-A-000001', 'Old Huda', '+201002220001', 'active', '2024-01-01'),
  ('cf000000-0000-4000-8000-000000000002', 'FA-A-000002', 'Huda Again', '+201002220002', 'active', '2025-01-01'),
  ('cf000000-0000-4000-8000-000000000003', 'FA-A-000003', 'Lead Afaf', '+201002220003', 'lead', '2025-02-01'),
  ('cf000000-0000-4000-8000-000000000004', 'FA-A-000004', 'Afaf', '+201002220004', 'active', '2024-02-01'),
  ('cf000000-0000-4000-8000-000000000005', 'FA-A-000005', 'Lead WA', '+201002220005', 'lead', '2025-03-01'),
  ('cf000000-0000-4000-8000-000000000006', 'FA-A-000006', 'Patient WA', '+201002220006', 'active', '2024-03-01')
) as v(id, code, nm, ph, lc, ts);

insert into public.departments (id, org_id, name)
select 'df000000-0000-4000-8000-000000000001', v, 'Dept' from fx where k = 'org';
insert into public.doctors (id, org_id, name, department_id)
select 'df000000-0000-4000-8000-000000000002', v, 'Dr F', 'df000000-0000-4000-8000-000000000001' from fx where k = 'org';
-- The survivor's last visit a year ago; the twin's a month ago.
insert into public.visits (id, org_id, contact_id, branch_id, doctor_id, visited_at)
select gen_random_uuid(), (select v from fx where k = 'org'), x.c::uuid, (select v from fx where k = 'branch'),
       'df000000-0000-4000-8000-000000000002', now() - x.ago::interval
from (values ('cf000000-0000-4000-8000-000000000001', '12 months'),
             ('cf000000-0000-4000-8000-000000000002', '1 month')) as x(c, ago);

create or replace function pg_temp.mid(a uuid, b uuid) returns uuid language sql as
$$ select public._uuid_v5('merge' || least(a, b)::text || greatest(a, b)::text) $$;
grant execute on function pg_temp.mid(uuid, uuid) to public;

set local role authenticated;
set local request.jwt.claims to '{"sub":"af000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select throws_ok($$ select public.merge_contacts(pg_temp.mid('cf000000-0000-4000-8000-000000000001','cf000000-0000-4000-8000-000000000002'),
  'cf000000-0000-4000-8000-000000000001','cf000000-0000-4000-8000-000000000002','{}'::jsonb,' ',now()) $$,
  'P0001', 'reason_required', '1: a merge without a reason is refused');
select lives_ok($$ select public.merge_contacts(pg_temp.mid('cf000000-0000-4000-8000-000000000001','cf000000-0000-4000-8000-000000000002'),
  'cf000000-0000-4000-8000-000000000001','cf000000-0000-4000-8000-000000000002','{}'::jsonb,'registered twice',now()) $$,
  '2: a merge with a reason works');
select lives_ok($$ select public.link_lead('cf000000-0000-4000-8000-000000000003', 'cf000000-0000-4000-8000-000000000004') $$,
  '3: a lead is linked');
reset role; reset request.jwt.claims;

select is((select reason from public.audit_log where action = 'patient_merged'
            and entity_id = 'cf000000-0000-4000-8000-000000000001'), 'registered twice', '4: the reason is in the audit row');
select is((select diff ->> 'reason' from public.audit_log where action = 'patient_merged'
            and entity_id = 'cf000000-0000-4000-8000-000000000001'), 'registered twice', '5: and in its diff');
select is((select count(*)::int from public.contact_ids_of('cf000000-0000-4000-8000-000000000001')), 2,
  '6: contact_ids_of returns the survivor and its twin');
select is(public._engine_computed_tag('cf000000-0000-4000-8000-000000000001', 'no_visit_6m'), false,
  '7: the twin''s recent visit counts: no "no visit for 6 months" tag');
select is((select mode from public.contact_merges where merged_id = 'cf000000-0000-4000-8000-000000000003'), 'lead_link',
  '8: linking a lead writes a ledger row');
select is((select count(*)::int from public.audit_log where action = 'patient_merged'
            and entity_id = 'cf000000-0000-4000-8000-000000000004' and diff ->> 'mode' = 'lead_link'), 1,
  '9: and an audit row');

-- The automatic WhatsApp fold (system, no member).
select lives_ok($$ select public._fold_contact((select v from fx where k = 'org'), 'cf000000-0000-4000-8000-000000000006',
  'cf000000-0000-4000-8000-000000000005', null, 'auto_wa', 'auto: the WhatsApp number matched a patient', '[]'::jsonb, now(),
  pg_temp.mid('cf000000-0000-4000-8000-000000000005','cf000000-0000-4000-8000-000000000006')) $$, '10: the automatic fold runs');
select is((select count(*)::int from public.audit_log where action = 'patient_merged'
            and entity_id = 'cf000000-0000-4000-8000-000000000006' and diff ->> 'mode' = 'auto_wa'), 1,
  '11: the automatic fold is audited');
select is((select count(*)::int from public.events where contact_id = 'cf000000-0000-4000-8000-000000000006'
            and event_type_key = 'lead_linked'), 1, '12: and leaves a timeline event');

select * from finish();
rollback;
