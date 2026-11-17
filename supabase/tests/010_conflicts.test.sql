-- Slice 010 T030: conflict detection, deterministic ids, re-open and day_passed close (conflict-cases.json).
begin;
select plan(9);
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

reset role;
select lives_ok($$select pg_temp.mk('fixed_time', 1, null, '10:00', '10:30'); select pg_temp.mk('fixed_time', 2, null, '10:15', '10:45');
  select pg_temp.mk('fixed_time', 3, null, '11:00', '11:30')$$, '1: three timed bookings, two overlap');
select is(pg_temp.open_n('time_clash'), 1::bigint, '2: one time_clash');
insert into fx select 'clash', id from public.booking_conflicts where org_id = pg_temp.f('orgA') and kind = 'time_clash';
update public.appointments set status = 'cancelled' where org_id = pg_temp.f('orgA') and contact_id = 'c0000000-0000-4000-8000-000000000002';
select is(pg_temp.open_n('time_clash'), 0::bigint, '3: cancelling one closes the clash');
update public.appointments set status = 'booked' where org_id = pg_temp.f('orgA') and contact_id = 'c0000000-0000-4000-8000-000000000002';
select is((select count(*) from public.booking_conflicts where org_id = pg_temp.f('orgA') and kind = 'time_clash'
  and id = pg_temp.f('clash') and status = 'open'), 1::bigint, '4: same deterministic id re-opens');

set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select lives_ok($$select public.set_booking_policy(pg_temp.f('orgA'), 'institution', null, null, null, 'period_max', '3'::jsonb)$$,
  '5: period_max 3');
reset role;
select lives_ok($$select pg_temp.mk('period', 1); select pg_temp.mk('period', 2); select pg_temp.mk('period', 3)$$, '6: three period bookings fit');
select is(pg_temp.open_n('over_limit'), 0::bigint, '7: no over_limit at the maximum');
select pg_temp.mk('period', 4);
select is(pg_temp.open_n('over_limit'), 1::bigint, '8: the fourth opens over_limit');

update public.booking_conflicts set date = current_date - 2 where org_id = pg_temp.f('orgA') and kind = 'over_limit';
select public.close_past_booking_conflicts();
select is((select closed_reason from public.booking_conflicts where org_id = pg_temp.f('orgA') and kind = 'over_limit' limit 1),
  'day_passed', '9: a past open conflict closes as day_passed');

select * from finish();
rollback;
