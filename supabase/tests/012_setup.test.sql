-- Slice 012 T073: the owner manages branches within the licence, a used code locks, the last active
-- branch stays on, every change is audited, and staff readiness never shows another clinic.
begin;
select plan(10);
create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.f(p text) returns uuid language sql as $$ select v from fx where k = p $$;
grant execute on function pg_temp.f(text) to public;

insert into auth.users (id, email) values
  ('c0000000-0000-4000-8000-00000000000c', 'pgtap.c@staff.synapse.invalid'),
  ('d0000000-0000-4000-8000-00000000000d', 'pgtap.d@staff.synapse.invalid'),
  ('e0000000-0000-4000-8000-00000000000e', 'nobody@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Clinic C', '[{"name":"Main","code":"CA"}]'::jsonb,
  'c0000000-0000-4000-8000-00000000000c', 'Owner C', 'pgtap.c');
insert into fx select 'orgD', public.create_clinic('Clinic D', '[{"name":"Main","code":"DA"}]'::jsonb,
  'd0000000-0000-4000-8000-00000000000d', 'Owner D', 'pgtap.d');
reset request.jwt.claims;
insert into fx select 'brA', id from public.branches where org_id = pg_temp.f('org') and code = 'CA';
-- Latest row wins; inside one transaction now() is the same, so this row is stamped later.
insert into public.subscriptions (org_id, status, starts_on, ends_on, max_branches, created_by, created_at)
select pg_temp.f('org'), 'active', current_date, current_date + 30, 2,
  'c0000000-0000-4000-8000-00000000000c', now() + interval '1 minute';

set local role authenticated;
set local request.jwt.claims to '{"sub":"e0000000-0000-4000-8000-00000000000e","role":"authenticated"}';
select throws_ok($$select public.manage_branch('add', null, 'Maadi', 'MD')$$, 'P0001', 'not_permitted',
  'a stranger may not add a branch');

set local request.jwt.claims to '{"sub":"c0000000-0000-4000-8000-00000000000c","role":"authenticated"}';
select lives_ok($$insert into fx select 'brB', public.manage_branch('add', null, 'Maadi', 'MD', null, '+201001234567')$$,
  'the owner adds a second branch');
select throws_ok($$select public.manage_branch('add', null, 'Nasr City', 'MD')$$, 'P0001', 'branch_code_taken',
  'a code is unique in the clinic');
select throws_ok($$select public.manage_branch('add', null, 'Nasr City', 'NC')$$, 'P0001', 'branch_limit',
  'the licence allows two branches');
-- (audit_log is not readable through the API for anyone, owner included: read it with the table owner's rights)
reset role;
select is((select count(*)::int from public.audit_log where entity_id = pg_temp.f('brB') and action = 'branch_added'),
  1, 'adding a branch is audited');
set local role authenticated;
set local request.jwt.claims to '{"sub":"c0000000-0000-4000-8000-00000000000c","role":"authenticated"}';

reset role;
update public.branches set code_locked_at = now() where id = pg_temp.f('brB');
set local role authenticated;
set local request.jwt.claims to '{"sub":"c0000000-0000-4000-8000-00000000000c","role":"authenticated"}';
select throws_ok($$select public.manage_branch('edit', pg_temp.f('brB'), null, 'MA')$$, 'P0001', 'branch_code_locked',
  'a code already on receipts cannot change');
select lives_ok($$select public.manage_branch('edit', pg_temp.f('brB'), 'Maadi Branch')$$,
  'a locked branch can still be renamed');
select lives_ok($$select public.manage_branch('set_active', pg_temp.f('brB'), p_active => false)$$,
  'a branch can be turned off');
select throws_ok($$select public.manage_branch('set_active', pg_temp.f('brA'), p_active => false)$$, 'P0001',
  'last_active_branch', 'the only active branch stays on');

select is((select count(*)::int from public.staff_readiness() r
  join public.members m on m.id = r.member_id where m.org_id = pg_temp.f('orgD')), 0,
  'staff readiness never returns another clinic''s members');

select * from finish();
rollback;
