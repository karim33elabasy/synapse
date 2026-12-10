-- staff_tasks_create: the owner and the branch manager (tasks.manage) can create a task through merge_row (the
-- upload path of the task sheet); a role without it is refused with not_allowed and nothing is stored;
-- the sheet's own row (assigned to a role, branch set) is accepted for the owner.
begin;
select plan(5);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;
insert into auth.users (id, email) values
  ('a0000000-0000-4000-8000-00000000000a', 'pgtap.a@staff.synapse.invalid'),
  ('a1000000-0000-4000-8000-0000000000a1', 'recep.a@staff.synapse.invalid'),
  ('a2000000-0000-4000-8000-0000000000a2', 'acct.a@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Clinic A', '[{"name":"Main","code":"AA"}]'::jsonb,
  'a0000000-0000-4000-8000-00000000000a', 'Owner A', 'pgtap.a');
reset request.jwt.claims;
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select f.v, 'a1000000-0000-4000-8000-0000000000a1',
       (select r.id from public.roles r where r.org_id = f.v and r.key = 'branch_manager'), 'Manager A', 'recep.a'
from fx f where f.k = 'orgA';
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select f.v, 'a2000000-0000-4000-8000-0000000000a2',
       (select r.id from public.roles r where r.org_id = f.v and r.key = 'receptionist'), 'Recep A', 'acct.a'
from fx f where f.k = 'orgA';
insert into fx select 'branchA', id from public.branches where org_id = (select v from fx where k = 'orgA');
insert into fx select 'roleRec', id from public.roles where org_id = (select v from fx where k = 'orgA') and key = 'receptionist';
create function pg_temp.f(k text) returns uuid language sql stable as $$ select v from fx where k = $1 $$;
grant execute on function pg_temp.f(text) to public;

create function pg_temp.task(p_id uuid) returns jsonb language sql stable as $$
  select jsonb_build_object('org_id', pg_temp.f('orgA'), 'branch_id', pg_temp.f('branchA'), 'title', 'Call the lab',
    'assign_to', 'role', 'assignee_role_id', pg_temp.f('roleRec'), 'due_date', current_date::text,
    'urgent', false, 'status', 'open') $$;
grant execute on function pg_temp.task(uuid) to public;

set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select lives_ok($$select public.merge_row('staff_tasks', gen_random_uuid(), 'PUT', pg_temp.task(null), now())$$,
  '1: the owner creates a task (to a role, in a branch)');
select is((select count(*) from public.staff_tasks where title = 'Call the lab'), 1::bigint, '2: it is stored');

set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select lives_ok($$select public.merge_row('staff_tasks', gen_random_uuid(), 'PUT',
  pg_temp.task(null) || '{"title":"Second"}'::jsonb, now())$$, '3: a branch manager (tasks.manage) creates one');

set local request.jwt.claims to '{"sub":"a2000000-0000-4000-8000-0000000000a2","role":"authenticated"}';
select throws_ok($$select public.merge_row('staff_tasks', gen_random_uuid(), 'PUT',
  pg_temp.task(null) || '{"title":"Third"}'::jsonb, now())$$, 'P0001', 'not_allowed',
  '4: a receptionist (no tasks.manage by default) is refused with not_allowed');
reset role;
select is((select count(*) from public.staff_tasks where title = 'Third'), 0::bigint, '5: nothing stored for the refused one');

select * from finish();
rollback;
