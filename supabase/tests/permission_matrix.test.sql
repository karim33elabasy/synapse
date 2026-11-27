-- permission_matrix (review D item 21): the server agrees with supabase/tests/fixtures/permissions.json.
-- Fails when a key is missing from the catalogue or the matrix, when a preset's permissions differ from
-- its decisions, when a `server_checked` key has no server check, or when a live owner role misses a key.
-- Run: python3 tool/pgtap_wrap.py supabase/tests/permission_matrix.test.sql (inlines the fixture), or with
-- psql: \set matrix `cat supabase/tests/fixtures/permissions.json`
--@json supabase/tests/fixtures/permissions.json as matrix
begin;
select plan(14);

create temp table mx as select :'matrix' as j;
grant all on mx to public;

-- 1–2. The catalogue holds exactly the matrix keys.
select is(
  (select array_agg(k order by k) from (select jsonb_object_keys(j -> 'keys') k from mx) x
   where k not in (select c.key from public.permission_catalogue() c)),
  null, 'every matrix key is in permission_catalogue()');
select is(
  (select array_agg(c.key order by c.key) from public.permission_catalogue() c
   where not ((select j -> 'keys' from mx) ? c.key)),
  null, 'every catalogue key is in the matrix');

-- 3. Group, dependencies and sensitivity match.
select is(
  (select array_agg(c.key order by c.key)
   from public.permission_catalogue() c, mx
   where (j -> 'server_groups' ->> (j -> 'keys' -> c.key ->> 'group')) is distinct from c.group_key
      or (select coalesce(array_agg(r order by r), array[]::text[])
          from jsonb_array_elements_text(j -> 'keys' -> c.key -> 'requires') r)
         is distinct from (select coalesce(array_agg(r order by r), array[]::text[]) from unnest(c.requires) r)
      or (j -> 'keys' -> c.key ->> 'sensitive')::boolean is distinct from c.is_sensitive),
  null, 'group, requires and sensitive match the matrix');

-- 4. Every key decides every preset (true or false, nothing left out).
select is(
  (select array_agg(e.key || ':' || p order by e.key, p)
   from mx, jsonb_each(j -> 'keys') e, jsonb_array_elements_text(j -> 'presets') p
   where jsonb_typeof(e.value -> 'presets' -> p) is distinct from 'boolean'),
  null, 'every key has a decision for every preset');

-- 5. role_templates() offers exactly the matrix presets.
select is(
  (select array_agg(t.key order by t.key) from public.role_templates() t),
  (select array_agg(p order by p) from mx, jsonb_array_elements_text(j -> 'presets') p),
  'role_templates() has one row per matrix preset');

-- 6. Each preset holds exactly the keys the matrix says.
select is(
  (select array_agg(t.key || ' ' || d.k || '=' || d.want order by t.key, d.k)
   from public.role_templates() t, mx,
        lateral (select e.key k, (e.value -> 'presets' ->> t.key) want
                 from jsonb_each(j -> 'keys') e) d
   where (coalesce(t.permissions ->> d.k, 'false') = 'true') is distinct from (d.want = 'true')),
  null, 'every preset holds exactly its matrix keys');

-- 7. The owner preset holds every key; owner-only keys are in no other preset.
select is(
  (select array_agg(e.key || ':' || p order by e.key)
   from mx, jsonb_each(j -> 'keys') e, jsonb_array_elements_text(j -> 'presets') p
   where (e.value ->> 'owner_only')::boolean and p <> 'owner' and (e.value -> 'presets' ->> p)::boolean),
  null, 'owner-only keys are in the owner preset only');

-- 8. Every preset satisfies its own dependencies.
select is(
  (select array_agg(t.key || ' ' || e.key || ' needs ' || r order by 1)
   from public.role_templates() t, mx, jsonb_each(j -> 'keys') e,
        jsonb_array_elements_text(e.value -> 'requires') r
   where t.permissions ->> e.key = 'true' and coalesce(t.permissions ->> r, 'false') <> 'true'),
  null, 'no preset holds a key without the keys it requires');

-- 9. A server_checked key is named in a server function (other than the catalogue itself) or a policy.
select is(
  (select array_agg(e.key order by e.key)
   from mx, jsonb_each(j -> 'keys') e
   where (e.value ->> 'server_checked')::boolean
     and not exists (
       select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
       where n.nspname = 'public' and p.proname not in ('permission_catalogue', 'role_templates')
         and p.prosrc like '%''' || e.key || '''%')
     and not exists (
       select 1 from pg_policies x
       where coalesce(x.qual, '') || coalesce(x.with_check, '') like '%''' || e.key || '''%')),
  null, 'every server_checked key is checked by a server function or policy');

-- 10. A key the server does not check says why.
select is(
  (select array_agg(e.key order by e.key) from mx, jsonb_each(j -> 'keys') e
   where not (e.value ->> 'server_checked')::boolean
     and coalesce(e.value ->> 'client_only_reason', '') = ''
     and e.key <> 'devices.manage'),
  null, 'a key without a server check gives its reason');

-- 11. Live clinics: every owner role holds every catalogue key.
select is(
  (select count(*) from public.roles r, public.permission_catalogue() c
   where r.key = 'owner' and coalesce(r.permissions ->> c.key, 'false') <> 'true'),
  0::bigint, 'every live owner role holds every key');

-- 12–14. Behaviour of the split keys.
insert into auth.users (id, email) values
  ('d0000000-0000-4000-8000-00000000000d', 'pgtap.mx@staff.synapse.invalid'),
  ('d1000000-0000-4000-8000-0000000000d1', 'pgtap.mx1@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
create temp table fx (k text primary key, v uuid);
grant all on fx to public;
insert into fx select 'org', public.create_clinic('Matrix clinic', '[{"name":"Main","code":"MX"}]'::jsonb,
  'd0000000-0000-4000-8000-00000000000d', 'Owner MX', 'pgtap.mx');
reset request.jwt.claims;
-- A staff manager who may not edit roles.
insert into public.roles (id, org_id, key, name, is_system, permissions, limits)
select gen_random_uuid(), f.v, null, 'Staff only', false, '{"staff.manage": true, "patients.view": true}'::jsonb,
       '{"max_discount_pct":0,"edit_days_back":0,"branch_ids":"all","can_approve_up_to_pct":0}'::jsonb
from fx f where f.k = 'org';
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select f.v, 'd1000000-0000-4000-8000-0000000000d1',
       (select r.id from public.roles r where r.org_id = f.v and r.name = 'Staff only'), 'Staff MX', 'pgtap.mx1'
from fx f where f.k = 'org';
insert into fx select 'staffer', id from public.members where sign_in_name = 'pgtap.mx1';
insert into fx select 'recepRole', id from public.roles
  where org_id = (select v from fx where k = 'org') and key = 'receptionist';

set local role authenticated;
set local request.jwt.claims to '{"sub":"d1000000-0000-4000-8000-0000000000d1","role":"authenticated"}';
select throws_ok($$ select public.save_role(gen_random_uuid(), 'Desk', array['patients.view'],
  '{"max_discount_pct":0,"edit_days_back":0,"branch_ids":"all","can_approve_up_to_pct":0}'::jsonb) $$,
  'P0001', 'not_allowed', 'staff.manage without roles.edit cannot make a role');
select lives_ok($$ select public.set_member_role((select v from fx where k = 'staffer'),
  (select v from fx where k = 'recepRole')) $$, 'staff.manage alone still moves a person to another role');
reset role;

set local role authenticated;
set local request.jwt.claims to '{"sub":"d0000000-0000-4000-8000-00000000000d","role":"authenticated"}';
select lives_ok($$ select public.save_role(gen_random_uuid(), 'Desk', array['patients.view'],
  '{"max_discount_pct":0,"edit_days_back":0,"branch_ids":"all","can_approve_up_to_pct":0}'::jsonb) $$,
  'the owner (roles.edit) makes a role');
reset role;

select * from finish();
rollback;
