-- Two clinics cannot read or write each other's patients and history (constitution IV,
-- FR-032, FR-033, SC-007). Covers contacts and events; tenancy_isolation covers the rest.
begin;
select plan(17);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

insert into auth.users (id, email) values
  ('a0000000-0000-4000-8000-00000000000a', 'pgtap.a@staff.synapse.invalid'),
  ('b0000000-0000-4000-8000-00000000000b', 'pgtap.b@staff.synapse.invalid'),
  ('d0000000-0000-4000-8000-00000000000d', 'gone.a@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Clinic A', '[{"name":"Main","code":"AA"}]'::jsonb,
  'a0000000-0000-4000-8000-00000000000a', 'Owner A', 'pgtap.a');
insert into fx select 'orgB', public.create_clinic('Clinic B', '[{"name":"Main","code":"BB"}]'::jsonb,
  'b0000000-0000-4000-8000-00000000000b', 'Owner B', 'pgtap.b');
reset request.jwt.claims;

insert into public.members (org_id, user_id, role_id, display_name, sign_in_name, is_active, disabled_reason)
select f.v, 'd0000000-0000-4000-8000-00000000000d',
       (select r.id from public.roles r where r.org_id = f.v and r.key = 'receptionist'),
       'Gone A', 'gone.a', false, 'left'
from fx f where f.k = 'orgA';
insert into fx select 'ownerA', id from public.members where sign_in_name = 'pgtap.a';
insert into fx select 'ownerB', id from public.members where sign_in_name = 'pgtap.b';
insert into fx select 'branchA', id from public.branches where org_id = (select v from fx where k = 'orgA');
insert into fx select 'branchB', id from public.branches where org_id = (select v from fx where k = 'orgB');

-- One patient and one event in each clinic, written as the table owner.
insert into public.contacts (id, org_id, code, full_name, phone_e164, created_by, updated_by)
select 'c0000000-0000-4000-8000-00000000000a', f.v, 'AA-A-1', 'Patient of A', '+201000000001', o.v, o.v
from fx f, fx o where f.k = 'orgA' and o.k = 'ownerA';
insert into public.contacts (id, org_id, code, full_name, phone_e164, created_by, updated_by)
select 'c0000000-0000-4000-8000-00000000000b', f.v, 'BB-A-1', 'Patient of B', '+201000000002', o.v, o.v
from fx f, fx o where f.k = 'orgB' and o.k = 'ownerB';
insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, actor_member_id, updated_by, created_by)
select 'e0000000-0000-4000-8000-00000000000a', f.v, 'c0000000-0000-4000-8000-00000000000a', 'contact_created', now(), o.v, o.v, o.v
from fx f, fx o where f.k = 'orgA' and o.k = 'ownerA';
insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, actor_member_id, updated_by, created_by)
select 'e0000000-0000-4000-8000-00000000000b', f.v, 'c0000000-0000-4000-8000-00000000000b', 'contact_created', now(), o.v, o.v, o.v
from fx f, fx o where f.k = 'orgB' and o.k = 'ownerB';

-- The Owner of clinic A.
set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';

select is((select count(*) from public.contacts)::int, 1, 'A reads only its own patient');
select is((select full_name from public.contacts), 'Patient of A', 'and it is the right one');
select is((select count(*) from public.events)::int, 1, 'A reads only its own history');
select is_empty($$ select 1 from public.contacts where id = 'c0000000-0000-4000-8000-00000000000b' $$, 'A cannot read B''s patient by id');
select is_empty($$ select 1 from public.events where org_id = (select v from fx where k = 'orgB') $$, 'A cannot read B''s history');
select is_empty($$ select 1 from public.contacts where phone_e164 = '+201000000002' $$, 'A cannot find B''s patient by phone');
select is_empty($$ select 1 from public.contacts where search_text like '%patient of b%' $$, 'A cannot find B''s patient by name');

-- Writing into B, by any route.
select throws_ok(
  format($$ select public.merge_contact('c0000000-0000-4000-8000-00000000000b', 'PATCH', jsonb_build_object('area', 'hacked'), now()) $$),
  'P0001', 'not_allowed', 'A cannot change B''s patient through merge_contact');
select throws_ok(
  format($$ select public.merge_contact(gen_random_uuid(), 'PUT', jsonb_build_object('org_id', %L, 'code', 'BB-X-1', 'full_name', 'Planted', 'phone_e164', '+201000000009'), now()) $$, (select v from fx where k = 'orgB')),
  'P0001', 'not_allowed', 'A cannot create a patient in B through merge_contact');
select is_empty($$ update public.contacts set area = 'hacked' where id = 'c0000000-0000-4000-8000-00000000000b' returning 1 $$, 'A cannot update B''s patient directly');
select throws_ok(
  format($$ insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, actor_member_id, updated_by) values (gen_random_uuid(), %L, 'c0000000-0000-4000-8000-00000000000b', 'contact_updated', now(), %L, %L) $$,
    (select v from fx where k = 'orgB'), (select v from fx where k = 'ownerA'), (select v from fx where k = 'ownerA')),
  '42501', null, 'A cannot write an event into B''s history');
select throws_ok(
  format($$ insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, actor_member_id, updated_by) values (gen_random_uuid(), %L, 'c0000000-0000-4000-8000-00000000000b', 'contact_updated', now(), %L, %L) $$,
    (select v from fx where k = 'orgA'), (select v from fx where k = 'ownerA'), (select v from fx where k = 'ownerA')),
  '42501', null, 'A cannot attach an event of A to B''s patient');
select throws_ok(
  format($$ insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, actor_member_id, updated_by) values (gen_random_uuid(), %L, 'c0000000-0000-4000-8000-00000000000a', 'contact_updated', now(), %L, %L) $$,
    (select v from fx where k = 'orgA'), (select v from fx where k = 'ownerB'), (select v from fx where k = 'ownerB')),
  '42501', null, 'a row naming another member as its author is refused');
select throws_ok(
  format($$ select public.merge_contact('c0000000-0000-4000-8000-00000000000a', 'PATCH', jsonb_build_object('area', 'x', 'updated_by', %L), now()) $$, (select v from fx where k = 'ownerB')),
  'P0001', 'actor_mismatch', 'a change that names another member is refused');

-- A disabled member reads and writes nothing.
set local request.jwt.claims to '{"sub":"d0000000-0000-4000-8000-00000000000d","role":"authenticated"}';
select is_empty($$ select 1 from public.contacts $$, 'a disabled member reads no patients');
select is_empty($$ select 1 from public.events $$, 'a disabled member reads no history');
select throws_ok(
  format($$ select public.merge_contact('c0000000-0000-4000-8000-00000000000a', 'PATCH', jsonb_build_object('area', 'x'), now()) $$),
  'P0001', 'not_allowed', 'a disabled member cannot change a patient');

select * from finish();
rollback;
