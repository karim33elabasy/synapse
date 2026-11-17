-- Slice 010 T028: policy resolver precedence (contracts/policy-resolver-cases.json), set_booking_policy apply-down, audit and errors.
begin;
select plan(22);
create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.f(p text) returns uuid language sql as $$ select v from fx where k = p $$;
grant execute on function pg_temp.f(text) to public;

insert into auth.users (id, email) values
  ('a0000000-0000-4000-8000-00000000000a', 'pgtap.a@staff.synapse.invalid'),
  ('d1000000-0000-4000-8000-0000000000d1', 'doc.a@staff.synapse.invalid'),
  ('a2000000-0000-4000-8000-0000000000a2', 'recep.a@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Clinic A', '[{"name":"Main","code":"AA"}]'::jsonb,
  'a0000000-0000-4000-8000-00000000000a', 'Owner A', 'pgtap.a');
reset request.jwt.claims;

insert into fx select 'branchA', id from public.branches where org_id = pg_temp.f('orgA');
insert into fx select 'ownerA', id from public.members where sign_in_name = 'pgtap.a';
insert into fx select 'deptA', gen_random_uuid();
insert into public.departments (id, org_id, name) values (pg_temp.f('deptA'), pg_temp.f('orgA'), 'Dental A');
insert into fx select 'docA', gen_random_uuid();
insert into fx select 'docA2', gen_random_uuid();
insert into public.doctors (id, org_id, name, department_id) values
  (pg_temp.f('docA'), pg_temp.f('orgA'), 'Dr A', pg_temp.f('deptA')),
  (pg_temp.f('docA2'), pg_temp.f('orgA'), 'Dr A2', pg_temp.f('deptA'));
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name, doctor_id)
select pg_temp.f('orgA'), 'd1000000-0000-4000-8000-0000000000d1',
       (select r.id from public.roles r where r.org_id = pg_temp.f('orgA') and r.key = 'doctor'),
       'Dr A', 'doc.a', pg_temp.f('docA');
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select pg_temp.f('orgA'), 'a2000000-0000-4000-8000-0000000000a2',
       (select r.id from public.roles r where r.org_id = pg_temp.f('orgA') and r.key = 'receptionist'),
       'Recep A', 'recep.a';
insert into fx select 'recepA', id from public.members where sign_in_name = 'recep.a';

insert into public.contacts (id, org_id, code, full_name, phone_e164, created_by, updated_by) values
  ('c0000000-0000-4000-8000-000000000001', pg_temp.f('orgA'), 'AA-1', 'Patient 1', '+201000000001', pg_temp.f('ownerA'), pg_temp.f('ownerA')),
  ('c0000000-0000-4000-8000-000000000002', pg_temp.f('orgA'), 'AA-2', 'Patient 2', '+201000000002', pg_temp.f('ownerA'), pg_temp.f('ownerA')),
  ('c0000000-0000-4000-8000-000000000003', pg_temp.f('orgA'), 'AA-3', 'Patient 3', '+201000000003', pg_temp.f('ownerA'), pg_temp.f('ownerA')),
  ('c0000000-0000-4000-8000-000000000004', pg_temp.f('orgA'), 'AA-4', 'Patient 4', '+201000000004', pg_temp.f('ownerA'), pg_temp.f('ownerA'));

-- One regular schedule with one evening period 17:00-21:00 for Dr A.
insert into fx select 'sched', gen_random_uuid();
insert into fx select 'p1', gen_random_uuid();
insert into public.doctor_schedules (id, org_id, doctor_id, kind) values (pg_temp.f('sched'), pg_temp.f('orgA'), pg_temp.f('docA'), 'regular');
insert into public.doctor_periods (id, org_id, schedule_id, doctor_id, branch_id, weekday, starts, ends)
values (pg_temp.f('p1'), pg_temp.f('orgA'), pg_temp.f('sched'), pg_temp.f('docA'), pg_temp.f('branchA'), 1, '17:00', '21:00');

-- mk(): one appointment for Dr A on current_date + 7 (table owner writes; triggers detect conflicts).
create function pg_temp.mk(p_mode text, p_contact int, p_no int default null, p_starts text default null,
                           p_ends text default null, p_extra boolean default false) returns uuid
language plpgsql as $$
declare v_id uuid := gen_random_uuid();
begin
  insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, kind, source, date, starts, ends, status,
                                   booking_mode, period_id, booking_no, is_extra, extra_reason_code, extra_by)
  values (v_id, pg_temp.f('orgA'), pg_temp.f('branchA'), pg_temp.f('docA'),
          ('c0000000-0000-4000-8000-00000000000' || p_contact)::uuid, 'new', 'desk', current_date + 7,
          p_starts, p_ends, 'booked', p_mode,
          case when p_mode in ('period', 'booking_order') then pg_temp.f('p1') end, p_no, p_extra,
          case when p_extra then 'vip' end, case when p_extra then pg_temp.f('ownerA') end);
  return v_id;
end $$;
grant execute on function pg_temp.mk(text, int, int, text, text, boolean) to public;
create function pg_temp.open_n(p_kind text) returns bigint language sql as $$
  select count(*) from public.booking_conflicts where org_id = pg_temp.f('orgA') and kind = p_kind and status = 'open' $$;
grant execute on function pg_temp.open_n(text) to public;

set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';

-- 1-2 institution value, everyone follows.
select lives_ok($$select public.set_booking_policy(pg_temp.f('orgA'), 'institution', null, null, null, 'policy', '"period"'::jsonb)$$,
  '1: institution policy set');
select is(public.resolve_booking_policy(pg_temp.f('orgA'), pg_temp.f('branchA'), pg_temp.f('docA')) -> 'policy',
  '{"v":"period","from":"institution"}'::jsonb, '2: doctor follows institution');

-- 3-4 doctor beats department beats branch beats institution.
select lives_ok($$
  select public.set_booking_policy(pg_temp.f('orgA'), 'branch', pg_temp.f('branchA'), null, null, 'policy', '"mixed"'::jsonb);
  select public.set_booking_policy(pg_temp.f('orgA'), 'department', null, pg_temp.f('deptA'), null, 'policy', '"period"'::jsonb);
  select public.set_booking_policy(pg_temp.f('orgA'), 'doctor', null, null, pg_temp.f('docA'), 'policy', '"booking_order"'::jsonb)$$,
  '3: branch, department and doctor values set');
select is(public.resolve_booking_policy(pg_temp.f('orgA'), pg_temp.f('branchA'), pg_temp.f('docA')) -> 'policy',
  '{"v":"booking_order","from":"doctor"}'::jsonb, '4: doctor wins');

-- 5-6 null value = go back to following.
select lives_ok($$select public.set_booking_policy(pg_temp.f('orgA'), 'doctor', null, null, pg_temp.f('docA'), 'policy', null)$$,
  '5: doctor goes back to following');
select is(public.resolve_booking_policy(pg_temp.f('orgA'), pg_temp.f('branchA'), pg_temp.f('docA')) -> 'policy',
  '{"v":"period","from":"department"}'::jsonb, '6: department is next');

-- 7-8 explicit JSON null period_max means no limit, not follow.
select lives_ok($$
  select public.set_booking_policy(pg_temp.f('orgA'), 'institution', null, null, null, 'period_max', '30'::jsonb);
  select public.set_booking_policy(pg_temp.f('orgA'), 'doctor', null, null, pg_temp.f('docA'), 'period_max', 'null'::jsonb)$$,
  '7: doctor period_max explicit null');
select is(public.resolve_booking_policy(pg_temp.f('orgA'), pg_temp.f('branchA'), pg_temp.f('docA')) -> 'period_max',
  '{"v":null,"from":"doctor"}'::jsonb, '8: null is a value');

-- 9-10 work_mode at doctor level.
select lives_ok($$select public.set_booking_policy(pg_temp.f('orgA'), 'doctor', null, null, pg_temp.f('docA'), 'work_mode', '"doctor_records"'::jsonb)$$,
  '9: work_mode doctor level');
select is(public.resolve_booking_policy(pg_temp.f('orgA'), pg_temp.f('branchA'), pg_temp.f('docA')) -> 'work_mode',
  '{"v":"doctor_records","from":"doctor"}'::jsonb, '10: work_mode from doctor');

-- 11-12 defaults.
select is(public.resolve_booking_policy(pg_temp.f('orgA'), pg_temp.f('branchA'), pg_temp.f('docA2')) -> 'slot_minutes',
  '{"v":30,"from":"default"}'::jsonb, '11: built-in default');
select is(public.resolve_booking_policy(pg_temp.f('orgA'), pg_temp.f('branchA'), pg_temp.f('docA2')) -> 'wait_limit_min',
  '{"v":30,"from":"default"}'::jsonb, '12: wait_limit_min default');

-- 13-14 apply-down all: institution policy rewritten, branch + department rows go back to following.
select is((public.set_booking_policy(pg_temp.f('orgA'), 'institution', null, null, null, 'policy', '"fixed_time"'::jsonb, 'all') ->> 'changed')::int,
  3, '13: institution + branch + department changed');
select is(public.resolve_booking_policy(pg_temp.f('orgA'), pg_temp.f('branchA'), pg_temp.f('docA')) -> 'policy',
  '{"v":"fixed_time","from":"institution"}'::jsonb, '14: all follow institution again');

-- 15-17 apply-down choose: only the listed row follows.
select lives_ok($$
  select public.set_booking_policy(pg_temp.f('orgA'), 'branch', pg_temp.f('branchA'), null, null, 'policy', '"mixed"'::jsonb);
  select public.set_booking_policy(pg_temp.f('orgA'), 'doctor', null, null, pg_temp.f('docA'), 'policy', '"booking_order"'::jsonb);
  insert into fx select 'docRow', id from public.booking_policy_settings
   where doctor_id = pg_temp.f('docA') and key = 'policy' and deleted_at is null$$,
  '15: branch and doctor values set');
select is((public.set_booking_policy(pg_temp.f('orgA'), 'institution', null, null, null, 'policy', '"period"'::jsonb, 'choose',
  array[pg_temp.f('docRow')]) ->> 'changed')::int, 2, '16: institution + the chosen doctor row');
select is(public.resolve_booking_policy(pg_temp.f('orgA'), pg_temp.f('branchA'), pg_temp.f('docA')) -> 'policy',
  '{"v":"mixed","from":"branch"}'::jsonb, '17: unchosen branch row kept');

-- 18 audit rows.
reset role;
select cmp_ok((select count(*) from public.audit_log where org_id = pg_temp.f('orgA') and action = 'booking_policy.set'), '>=', 6::bigint,
  '18: booking_policy.set audited');
select cmp_ok((select count(*) from public.audit_log where org_id = pg_temp.f('orgA') and action = 'booking_policy.follow'), '>=', 4::bigint,
  '19: booking_policy.follow audited');

-- 20-22 refusals (policy-resolver-cases.json "invalid").
set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select throws_ok($$select public.set_booking_policy(pg_temp.f('orgA'), 'department', null, pg_temp.f('deptA'), null, 'work_mode', '"doctor_records"'::jsonb)$$,
  'P0001', 'bad_key', '20: work_mode is not a department key');
select throws_ok($$select public.set_booking_policy(pg_temp.f('orgA'), 'institution', null, null, null, 'slot_minutes', '7'::jsonb)$$,
  'P0001', 'bad_value', '21: slot_minutes 7 refused');
set local request.jwt.claims to '{"sub":"d1000000-0000-4000-8000-0000000000d1","role":"authenticated"}';
select throws_ok($$select public.set_booking_policy(pg_temp.f('orgA'), 'institution', null, null, null, 'policy', '"period"'::jsonb)$$,
  'P0001', 'forbidden', '22: a doctor cannot set policy');

select * from finish();
rollback;
