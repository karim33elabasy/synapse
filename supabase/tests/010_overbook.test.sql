-- Slice 010 T031: overbooking needs allow_over, plus permission or an approved overbook approval.
begin;
select plan(7);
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
create function pg_temp.extra_put(p_id uuid) returns text language sql as $$
  select (public.merge_row('appointments', p_id, 'PUT', jsonb_build_object(
    'org_id', pg_temp.f('orgA'), 'branch_id', pg_temp.f('branchA'), 'doctor_id', pg_temp.f('docA'),
    'contact_id', 'c0000000-0000-4000-8000-000000000003', 'kind', 'new', 'date', (current_date + 7)::text,
    'starts', '12:00', 'ends', '12:30', 'status', 'booked', 'booking_mode', 'fixed_time', 'is_extra', true,
    'extra_reason_code', 'vip', 'extra_by', pg_temp.f('recepA'), 'extra_approval_id', case when p_id = pg_temp.f('ap3') then pg_temp.f('appr') end), now()))::text $$;
grant execute on function pg_temp.extra_put(uuid) to public;
insert into fx select 'ap1', gen_random_uuid();
insert into fx select 'ap2', gen_random_uuid();
insert into fx select 'appr', gen_random_uuid();
insert into fx select 'ap3', gen_random_uuid();

set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select throws_ok($$select pg_temp.extra_put(pg_temp.f('ap1'))$$, 'P0001', 'overbook_off', '1: allow_over false refuses even the owner');
select lives_ok($$select public.set_booking_policy(pg_temp.f('orgA'), 'institution', null, null, null, 'allow_over', 'true'::jsonb)$$, '2: allow_over on');
select lives_ok($$select pg_temp.extra_put(pg_temp.f('ap1'))$$, '3: the owner (appointments.overbook) overbooks');

set local request.jwt.claims to '{"sub":"a2000000-0000-4000-8000-0000000000a2","role":"authenticated"}';
select throws_ok($$select pg_temp.extra_put(pg_temp.f('ap2'))$$, 'P0001', 'overbook_forbidden', '4: receptionist without approval refused');
reset role;
insert into public.approvals (id, org_id, branch_id, kind, entity, entity_id, requested_by, reason, status, decided_by, decided_at, expires_on)
values (pg_temp.f('appr'), pg_temp.f('orgA'), pg_temp.f('branchA'), 'overbook', 'appointments', pg_temp.f('ap3'),
        pg_temp.f('recepA'), 'VIP patient', 'approved', pg_temp.f('ownerA'), now(), current_date);
set local role authenticated;
set local request.jwt.claims to '{"sub":"a2000000-0000-4000-8000-0000000000a2","role":"authenticated"}';
select lives_ok($$select pg_temp.extra_put(pg_temp.f('ap3'))$$, '5: an approved overbook approval lets the receptionist through');
reset role;
select throws_ok($$insert into public.approvals (id, org_id, branch_id, kind, entity, entity_id, requested_by, reason, expires_on, amount_minor)
  values (gen_random_uuid(), pg_temp.f('orgA'), pg_temp.f('branchA'), 'overbook', 'appointments', gen_random_uuid(), pg_temp.f('recepA'), 'VIP patient', current_date, 100)$$,
  '23514', null, '6: overbook approvals carry no money');
select is((select count(*) from public.audit_log where action = 'appointment_overbooked' and org_id = pg_temp.f('orgA')
            and actor_member_id is not null and reason = 'vip'),
          2::bigint, '7: each accepted overbook leaves an audit row with its actor and reason');

select * from finish();
rollback;
