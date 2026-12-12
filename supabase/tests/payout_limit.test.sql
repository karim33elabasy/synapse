-- Review C item 20 + QA fix B: reception and cashier presets pay doctors up to 2,000 (200000 minor) without review;
-- the limit is part of the preset definition (by KEY, not by is_system), so a new clinic and a new role get it
-- and a live cashier (not a system role) is not left without one. Run after 20270601010000.
begin;
select plan(8);
select is((public.role_template_limits('receptionist') ->> 'max_doctor_payout_minor')::int, 200000, '1: receptionist preset');
select is((public.role_template_limits('cashier') ->> 'max_doctor_payout_minor')::int, 200000, '2: cashier preset');
select is((public.role_template_limits('accountant') ->> 'max_doctor_payout_minor')::int, 0, '3: accountant unchanged');
select is((select count(*)::int from public.roles where key in ('receptionist', 'cashier')
            and deleted_at is null and coalesce(nullif(limits ->> 'max_doctor_payout_minor', '')::bigint, 0) = 0), 0,
  '4: no live reception/cashier role (system or not) is left without a payout limit');
select is((public.role_template_limits(null) ->> 'max_doctor_payout_minor')::int, 200000, '5: a role with no preset gets the default');

insert into auth.users (id, email) values ('a0000000-0000-4000-8000-0000000000c1', 'pgtap.pl@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
create temp table fx (k text primary key, v uuid);
grant all on fx to public;
insert into fx select 'org', public.create_clinic('Payout clinic', '[{"name":"Main","code":"PL"}]'::jsonb,
  'a0000000-0000-4000-8000-0000000000c1', 'Owner PL', 'pgtap.pl');
reset request.jwt.claims;
select is((select (r.limits ->> 'max_doctor_payout_minor')::int from public.roles r
           where r.org_id = (select v from fx where k = 'org') and r.key = 'cashier'), 200000,
  '6: a new clinic''s cashier (not a system role) has the limit');
select is((select (r.limits ->> 'max_doctor_payout_minor')::int from public.roles r
           where r.org_id = (select v from fx where k = 'org') and r.key = 'receptionist'), 200000,
  '7: a new clinic''s receptionist has the limit');
-- A non-system cashier row that lost its limit is repaired by the same rule the migration runs.
update public.roles set limits = limits || '{"max_doctor_payout_minor":0}'::jsonb
 where org_id = (select v from fx where k = 'org') and key = 'cashier';
update public.roles r
   set limits = coalesce(r.limits, '{}'::jsonb) || '{"max_doctor_payout_minor":200000}'::jsonb
 where r.key in ('receptionist', 'cashier') and r.deleted_at is null
   and coalesce(nullif(r.limits ->> 'max_doctor_payout_minor', '')::bigint, 0) = 0;
select is((select (r.limits ->> 'max_doctor_payout_minor')::int from public.roles r
           where r.org_id = (select v from fx where k = 'org') and r.key = 'cashier'), 200000,
  '8: the by-key repair reaches a non-system cashier');
select * from finish();
rollback;
