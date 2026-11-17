-- Slice 010 T025: a branch-scoped role (roles.limits.branch_ids) sets policies only inside its branches;
-- apply-down clears only rows under the node that was set; set_booking_policy_branches is all or nothing.
begin;
select plan(18);
create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.f(p text) returns uuid language sql as $$ select v from fx where k = p $$;
grant execute on function pg_temp.f(text) to public;

insert into auth.users (id, email) values
  ('a0000000-0000-4000-8000-00000000000a', 'pgtap.a@staff.synapse.invalid'),
  ('b3000000-0000-4000-8000-0000000000b3', 'mgr.a@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Clinic A',
  '[{"name":"Main","code":"AA"},{"name":"East","code":"AB"},{"name":"West","code":"AC"}]'::jsonb,
  'a0000000-0000-4000-8000-00000000000a', 'Owner A', 'pgtap.a');
reset request.jwt.claims;

insert into fx select 'brA', id from public.branches where org_id = pg_temp.f('orgA') and name = 'Main';
insert into fx select 'brB', id from public.branches where org_id = pg_temp.f('orgA') and name = 'East';
insert into fx select 'brC', id from public.branches where org_id = pg_temp.f('orgA') and name = 'West';
insert into fx select 'dept1', gen_random_uuid();
insert into fx select 'dept2', gen_random_uuid();
insert into public.departments (id, org_id, name) values
  (pg_temp.f('dept1'), pg_temp.f('orgA'), 'Dental'), (pg_temp.f('dept2'), pg_temp.f('orgA'), 'Skin');
insert into fx select 'docIn', gen_random_uuid();
insert into fx select 'docOut', gen_random_uuid();
insert into fx select 'docAll', gen_random_uuid();
insert into fx select 'docSkin', gen_random_uuid();
insert into public.doctors (id, org_id, name, department_id, branch_ids) values
  (pg_temp.f('docIn'), pg_temp.f('orgA'), 'Dr In', pg_temp.f('dept1'), jsonb_build_array(pg_temp.f('brA'))),
  (pg_temp.f('docOut'), pg_temp.f('orgA'), 'Dr Out', pg_temp.f('dept1'), jsonb_build_array(pg_temp.f('brC'))),
  (pg_temp.f('docAll'), pg_temp.f('orgA'), 'Dr All', pg_temp.f('dept1'), null),
  (pg_temp.f('docSkin'), pg_temp.f('orgA'), 'Dr Skin', pg_temp.f('dept2'), jsonb_build_array(pg_temp.f('brA')));

-- The branch manager role covers Main and East only.
update public.roles set limits = limits || jsonb_build_object('branch_ids', jsonb_build_array(pg_temp.f('brA'), pg_temp.f('brB'))),
                        permissions = permissions || '{"booking.settings": true}'::jsonb
 where org_id = pg_temp.f('orgA') and key = 'branch_manager';
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select pg_temp.f('orgA'), 'b3000000-0000-4000-8000-0000000000b3',
       (select r.id from public.roles r where r.org_id = pg_temp.f('orgA') and r.key = 'branch_manager'),
       'Mgr A', 'mgr.a';

create function pg_temp.live(p_level text, p_scope uuid, p_key text) returns boolean language sql as $$
  select exists (select 1 from public.booking_policy_settings s
                  where s.org_id = pg_temp.f('orgA') and s.level = p_level and s.key = p_key and s.deleted_at is null
                    and coalesce(s.branch_id, s.department_id, s.doctor_id) is not distinct from p_scope) $$;
grant execute on function pg_temp.live(text, uuid, text) to public;

set local role authenticated;
set local request.jwt.claims to '{"sub":"b3000000-0000-4000-8000-0000000000b3","role":"authenticated"}';
select throws_ok($$select public.set_booking_policy(pg_temp.f('orgA'), 'institution', null, null, null, 'slot_minutes', '20'::jsonb)$$,
  'P0001', 'out_of_scope', '1: scoped manager cannot set the institution level');
select throws_ok($$select public.set_booking_policy(pg_temp.f('orgA'), 'department', null, pg_temp.f('dept1'), null, 'slot_minutes', '20'::jsonb)$$,
  'P0001', 'out_of_scope', '2: scoped manager cannot set a department (it applies in every branch)');
select throws_ok($$select public.set_booking_policy(pg_temp.f('orgA'), 'branch', pg_temp.f('brC'), null, null, 'slot_minutes', '20'::jsonb)$$,
  'P0001', 'out_of_scope', '3: scoped manager cannot set another branch');
select lives_ok($$select public.set_booking_policy(pg_temp.f('orgA'), 'branch', pg_temp.f('brA'), null, null, 'slot_minutes', '20'::jsonb)$$,
  '4: scoped manager sets their own branch');
select throws_ok($$select public.set_booking_policy(pg_temp.f('orgA'), 'doctor', null, null, pg_temp.f('docOut'), 'slot_minutes', '20'::jsonb)$$,
  'P0001', 'out_of_scope', '5: a doctor of another branch is out of scope');
select throws_ok($$select public.set_booking_policy(pg_temp.f('orgA'), 'doctor', null, null, pg_temp.f('docAll'), 'slot_minutes', '20'::jsonb)$$,
  'P0001', 'out_of_scope', '6: a doctor of every branch is out of scope');
select lives_ok($$select public.set_booking_policy(pg_temp.f('orgA'), 'doctor', null, null, pg_temp.f('docIn'), 'slot_minutes', '25'::jsonb)$$,
  '7: a doctor only in their branch is in scope');
select is((public.set_booking_policy_branches(pg_temp.f('orgA'), array[pg_temp.f('brA'), pg_temp.f('brB'), pg_temp.f('brA')],
           'late_after_min', '15'::jsonb) ->> 'changed'), '2', '8: one call sets each chosen branch once');
select throws_ok($$select public.set_booking_policy_branches(pg_temp.f('orgA'), array[pg_temp.f('brA'), pg_temp.f('brC')], 'follow_up_days', '10'::jsonb)$$,
  'P0001', 'out_of_scope', '9: any branch out of scope refuses the whole call');
select ok(not pg_temp.live('branch', pg_temp.f('brA'), 'follow_up_days'), '10: nothing was kept from the refused call');
select throws_ok($$select public.set_booking_policy_branches(pg_temp.f('orgA'), '{}'::uuid[], 'follow_up_days', '10'::jsonb)$$,
  'P0001', 'bad_scope', '11: an empty branch list is refused');

-- Apply-down only reaches rows under the node.
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select public.set_booking_policy(pg_temp.f('orgA'), 'doctor', null, null, pg_temp.f('docOut'), 'slot_minutes', '30'::jsonb);
select public.set_booking_policy(pg_temp.f('orgA'), 'department', null, pg_temp.f('dept1'), null, 'slot_minutes', '30'::jsonb);
select public.set_booking_policy(pg_temp.f('orgA'), 'doctor', null, null, pg_temp.f('docAll'), 'slot_minutes', '30'::jsonb);
set local request.jwt.claims to '{"sub":"b3000000-0000-4000-8000-0000000000b3","role":"authenticated"}';
select public.set_booking_policy(pg_temp.f('orgA'), 'branch', pg_temp.f('brA'), null, null, 'slot_minutes', '15'::jsonb, 'all');
select ok(not pg_temp.live('doctor', pg_temp.f('docIn'), 'slot_minutes'), '12: apply-down clears the doctor of that branch');
select ok(pg_temp.live('doctor', pg_temp.f('docOut'), 'slot_minutes'), '13: apply-down keeps a doctor of another branch');
select ok(pg_temp.live('doctor', pg_temp.f('docAll'), 'slot_minutes')
          and pg_temp.live('department', pg_temp.f('dept1'), 'slot_minutes'),
          '14: a scoped manager does not clear clinic-wide doctors or departments');

set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select public.set_booking_policy(pg_temp.f('orgA'), 'branch', pg_temp.f('brC'), null, null, 'slot_minutes', '15'::jsonb, 'all');
select ok(not pg_temp.live('doctor', pg_temp.f('docOut'), 'slot_minutes')
          and not pg_temp.live('doctor', pg_temp.f('docAll'), 'slot_minutes')
          and not pg_temp.live('department', pg_temp.f('dept1'), 'slot_minutes'),
          '15: the owner clears that branch''s doctors, all-branch doctors and departments');
select public.set_booking_policy(pg_temp.f('orgA'), 'doctor', null, null, pg_temp.f('docSkin'), 'late_after_min', '5'::jsonb);
select public.set_booking_policy(pg_temp.f('orgA'), 'doctor', null, null, pg_temp.f('docIn'), 'late_after_min', '5'::jsonb);
select public.set_booking_policy(pg_temp.f('orgA'), 'department', null, pg_temp.f('dept1'), null, 'late_after_min', '10'::jsonb, 'all');
select ok(not pg_temp.live('doctor', pg_temp.f('docIn'), 'late_after_min'), '16: department apply-down clears its own doctors');
select ok(pg_temp.live('doctor', pg_temp.f('docSkin'), 'late_after_min'), '17: department apply-down keeps doctors of other departments');
select lives_ok($$select public.set_booking_policy(pg_temp.f('orgA'), 'institution', null, null, null, 'slot_minutes', '20'::jsonb)$$,
  '18: a member covering all branches still sets the institution level');

select * from finish();
rollback;
