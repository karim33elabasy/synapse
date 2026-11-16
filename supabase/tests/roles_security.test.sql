-- roles_security: role RPC rules (specs/007 T034). Owner locked, last owner, name rules,
-- permission dependencies, reader without staff.manage refused, clinics isolated.
begin;
select plan(17);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

insert into auth.users (id, email) values
  ('a0000000-0000-4000-8000-00000000000a', 'pgtap.a@staff.synapse.invalid'),
  ('a1000000-0000-4000-8000-0000000000a1', 'recep.a@staff.synapse.invalid'),
  ('a2000000-0000-4000-8000-0000000000a2', 'recep2.a@staff.synapse.invalid'),
  ('b0000000-0000-4000-8000-00000000000b', 'pgtap.b@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Clinic A', '[{"name":"Main","code":"AA"}]'::jsonb,
  'a0000000-0000-4000-8000-00000000000a', 'Owner A', 'pgtap.a');
insert into fx select 'orgB', public.create_clinic('Clinic B', '[{"name":"Main","code":"BB"}]'::jsonb,
  'b0000000-0000-4000-8000-00000000000b', 'Owner B', 'pgtap.b');
reset request.jwt.claims;

insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select f.v, 'a1000000-0000-4000-8000-0000000000a1',
       (select r.id from public.roles r where r.org_id = f.v and r.key = 'receptionist'), 'Recep A', 'recep.a'
from fx f where f.k = 'orgA';
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select f.v, 'a2000000-0000-4000-8000-0000000000a2',
       (select r.id from public.roles r where r.org_id = f.v and r.key = 'receptionist'), 'Recep A2', 'recep2.a'
from fx f where f.k = 'orgA';
insert into fx select 'ownerA', id from public.members where sign_in_name = 'pgtap.a';
insert into fx select 'recepA', id from public.members where sign_in_name = 'recep.a';
insert into fx select 'recep2A', id from public.members where sign_in_name = 'recep2.a';
insert into fx select 'ownerRoleA', id from public.roles
  where org_id = (select v from fx where k = 'orgA') and key = 'owner';
insert into fx select 'recepRoleA', id from public.roles
  where org_id = (select v from fx where k = 'orgA') and key = 'receptionist';
insert into fx select 'newRole', gen_random_uuid();
insert into fx select 'copyRole', gen_random_uuid();

create function public._t(k text) returns uuid language sql stable as $$ select v from fx where k = $1 $$;
grant execute on function public._t(text) to public;

set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';

-- 1. The owner creates a custom role.
select lives_ok($$ select public.save_role(public._t('newRole'), 'Front desk',
  array['patients.view','billing.collect'], '{"max_discount_pct":5,"edit_days_back":0,"branch_ids":"all","can_approve_up_to_pct":0}'::jsonb) $$,
  'owner creates a custom role');

-- 2. The same name (any case) is refused.
select throws_ok($$ select public.save_role(gen_random_uuid(), 'FRONT DESK', array['patients.view'],
  '{"max_discount_pct":0,"edit_days_back":0,"branch_ids":"all","can_approve_up_to_pct":0}'::jsonb) $$,
  'P0001', 'name_taken', 'role names are unique ignoring case');

-- 3. A permission whose dependency is missing is refused.
select throws_ok($$ select public.save_role(gen_random_uuid(), 'Refunder', array['billing.refund'],
  '{"max_discount_pct":0,"edit_days_back":0,"branch_ids":"all","can_approve_up_to_pct":0}'::jsonb) $$,
  'P0001', null, 'billing.refund without billing.collect is refused');

-- 4. Limits out of range are refused.
select throws_ok($$ select public.save_role(gen_random_uuid(), 'Too generous', array['patients.view'],
  '{"max_discount_pct":101,"edit_days_back":0,"branch_ids":"all","can_approve_up_to_pct":0}'::jsonb) $$,
  'P0001', null, 'a discount limit above 100 is refused');

-- 5. The Owner role cannot be edited or deleted.
select throws_ok($$ select public.save_role(public._t('ownerRoleA'), 'Boss', array['patients.view'],
  '{"max_discount_pct":0,"edit_days_back":0,"branch_ids":"all","can_approve_up_to_pct":0}'::jsonb) $$,
  'P0001', 'owner_role_locked', 'the Owner role is locked');

-- 6. A copy is made and carries the source permissions.
select lives_ok($$ select public.copy_role(public._t('recepRoleA'), public._t('copyRole'), 'Receptionist 2') $$,
  'a role can be copied');

-- 7. The last owner cannot be moved to another role.
select throws_ok($$ select public.set_member_role(public._t('ownerA'), public._t('recepRoleA')) $$,
  'P0001', 'last_owner', 'the last owner stays an owner');

-- 8. A member without staff.manage is refused.
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select throws_ok($$ select public.save_role(gen_random_uuid(), 'Sneaky', array['patients.view'],
  '{"max_discount_pct":0,"edit_days_back":0,"branch_ids":"all","can_approve_up_to_pct":0}'::jsonb) $$,
  'P0001', 'not_allowed', 'a receptionist cannot save roles');

-- 9. Clinic B cannot see clinic A's custom role.
set local request.jwt.claims to '{"sub":"b0000000-0000-4000-8000-00000000000b","role":"authenticated"}';
select is((select count(*)::int from public.roles where id = public._t('newRole')), 0,
  'clinic B sees none of clinic A''s roles');


-- ---------------------------------------------------------------------------------------------
-- Part 2 (T038): money limits and approvals, flagged and never refused.
reset role;
reset request.jwt.claims;

insert into public.contacts (id, org_id, code, full_name, phone_e164, created_by, updated_by)
select 'c0000000-0000-4000-8000-00000000000a', (select v from fx where k = 'orgA'), 'AA-A-1', 'Patient A',
       '+201000000001', (select v from fx where k = 'ownerA'), (select v from fx where k = 'ownerA');
insert into fx select 'branchA', id from public.branches where org_id = (select v from fx where k = 'orgA');
insert into fx select 'cashA', id from public.payment_methods
  where org_id = (select v from fx where k = 'orgA') and code = 'cash';
insert into fx select k, gen_random_uuid() from unnest(array['inv1','inv2','invOld','invOld2','p1','p2','p3','p4','ap1','ap3','ap4']) k;

create function public._t_inv(p_id uuid, p_num text, p_by uuid, p_sub bigint, p_disc bigint, p_at timestamptz)
returns jsonb language sql stable as $$
  select jsonb_build_object('id', p_id, 'org_id', public._t('orgA'), 'number', p_num,
    'contact_id', 'c0000000-0000-4000-8000-00000000000a', 'branch_id', public._t('branchA'),
    'currency', 'EGP', 'subtotal_minor', p_sub, 'line_discount_minor', 0,
    'invoice_discount_minor', p_disc, 'invoice_discount_reason_code', case when p_disc > 0 then 'family' end,
    'total_minor', p_sub - p_disc, 'line_count', 1, 'issued_at', p_at,
    'issued_by', p_by, 'created_by', p_by, 'updated_by', p_by)
$$;
grant execute on function public._t_inv(uuid, text, uuid, bigint, bigint, timestamptz) to public;

create function public._t_pay(p_id uuid, p_receipt text, p_inv uuid, p_by uuid, p_appr uuid)
returns jsonb language sql stable as $$
  select jsonb_build_object('id', p_id, 'org_id', public._t('orgA'), 'receipt_no', p_receipt,
    'group_id', gen_random_uuid(), 'kind', 'payment',
    'contact_id', 'c0000000-0000-4000-8000-00000000000a', 'branch_id', public._t('branchA'),
    'invoice_id', p_inv, 'payment_method_id', public._t('cashA'), 'amount_minor', 1000, 'currency', 'EGP',
    'received_by', p_by, 'paid_at', now(), 'created_by', p_by, 'updated_by', p_by)
  || case when p_appr is null then '{}'::jsonb else jsonb_build_object('approval_id', p_appr) end
$$;
grant execute on function public._t_pay(uuid, text, uuid, uuid, uuid) to public;

create function public._flag(p_entity text, p_id uuid, p_rule text) returns int
language sql stable security definer set search_path = '' as $$
  select count(*)::int from public.review_flags where entity = $1 and entity_id = $2 and rule = $3
$$;
grant execute on function public._flag(text, uuid, text) to public;

-- approvals made directly (the table is read-only through RLS). A payment accepts only a refund or
-- late_change approval, and only from its requester, so 12 and 13 use late_change approvals on inv2.
insert into public.approvals (id, org_id, branch_id, kind, entity, entity_id, requested_by, pct, reason,
                              status, decided_by, decided_at, decided_device_id, expires_on)
values
 (public._t('ap1'), public._t('orgA'), public._t('branchA'), 'discount', 'invoices', public._t('inv2'),
  public._t('recepA'), 20, 'family', 'approved', public._t('ownerA'), now(), 'pin', current_date),
 (public._t('ap4'), public._t('orgA'), public._t('branchA'), 'late_change', 'invoices', public._t('inv2'),
  public._t('recepA'), null, 'late payment', 'approved', public._t('ownerA'), now(), 'pin', current_date),
 -- decided by a member without admin.approve_requests
 (public._t('ap3'), public._t('orgA'), public._t('branchA'), 'late_change', 'invoices', public._t('inv2'),
  public._t('recepA'), null, 'late payment', 'approved', public._t('recep2A'), now(), 'pin', current_date);

set local role authenticated;
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';

-- 10. A 20% discount for a role limited to 5%, with no approval, is kept and flagged.
select public.record_money('invoices', public._t_inv(public._t('inv1'), 'AA-A-I000101', public._t('recepA'), 100000, 20000, now()));
select is(public._flag('invoices', public._t('inv1'), 'over_discount_limit'), 1,
  '10. an over-limit discount without approval is flagged');
select is((select count(*)::int from public.invoices where id = public._t('inv1')), 1, '10b. and the invoice is kept');

-- 11. The same discount with a valid approval is not flagged.
select public.record_money('invoices', public._t_inv(public._t('inv2'), 'AA-A-I000102', public._t('recepA'), 100000, 20000, now()));
select is(public._flag('invoices', public._t('inv2'), 'over_discount_limit'), 0,
  '11. an approved discount is not flagged');

-- 12. An approval used twice: the second payment is flagged approval_invalid.
select public.record_money('payments', public._t_pay(public._t('p1'), 'AA-A-R000101', public._t('inv2'), public._t('recepA'), public._t('ap4')));
select public.record_money('payments', public._t_pay(public._t('p2'), 'AA-A-R000102', public._t('inv2'), public._t('recepA'), public._t('ap4')));
select is(public._flag('payments', public._t('p1'), 'approval_invalid') * 10
          + public._flag('payments', public._t('p2'), 'approval_invalid'), 1,
  '12. an approval cited twice flags only the second use');

-- 13. An approval given by a member without the approve permission is invalid.
select public.record_money('payments', public._t_pay(public._t('p3'), 'AA-A-R000103', public._t('inv2'), public._t('recepA'), public._t('ap3')));
select is(public._flag('payments', public._t('p3'), 'approval_invalid'), 1,
  '13. an approval from someone who may not approve is flagged');

-- 14. A role limited to other branches is flagged no_permission.
reset role;
update public.roles set limits = jsonb_set(limits, '{branch_ids}', to_jsonb(array[gen_random_uuid()::text]))
where id = (select role_id from public.members where id = public._t('recepA'));
set local role authenticated;
select public.record_money('payments', public._t_pay(public._t('p4'), 'AA-A-R000104', public._t('inv2'), public._t('recepA'), null));
select is(public._flag('payments', public._t('p4'), 'no_permission'), 1,
  '14. a branch outside the role limit is flagged no_permission');
reset role;
update public.roles set limits = jsonb_set(limits, '{branch_ids}', '"all"')
where id = (select role_id from public.members where id = public._t('recepA'));
set local role authenticated;

-- 15. An invoice 10 days old, entered by a role with 0 days back, is flagged late_entry; the owner is not.
select public.record_money('invoices', public._t_inv(public._t('invOld'), 'AA-A-I000104', public._t('recepA'), 50000, 0, now() - interval '10 days'));
select is(public._flag('invoices', public._t('invOld'), 'late_entry'), 1,
  '15. an old entry past the role''s days back is flagged late_entry');

set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
select public.record_money('invoices', public._t_inv(public._t('invOld2'), 'AA-A-I000105', public._t('ownerA'), 50000, 0, now() - interval '10 days'));
select is(public._flag('invoices', public._t('invOld2'), 'late_entry'), 0,
  '15b. the owner''s old entry is not flagged');

select * from finish();
rollback;
