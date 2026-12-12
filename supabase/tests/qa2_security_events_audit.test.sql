-- QA2 F42: a security note (wrong PIN) also appears in the audit log, without its details.
begin;
select plan(5);
create temp table fx (k text primary key, v uuid);
grant all on fx to public;
insert into auth.users (id, email) values ('ad100000-0000-4000-8000-00000000000a', 'secaudit.a@staff.synapse.invalid');
set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('SecAudit A', '[{"name":"Main","code":"SA"}]'::jsonb,
  'ad100000-0000-4000-8000-00000000000a', 'Owner S', 'secaudit.a');
reset request.jwt.claims;
insert into fx select 'owner', id from public.members where org_id = (select v from fx where k = 'org') limit 1;

select lives_ok($$ insert into public.security_events (id, org_id, member_id, kind, details, created_by, updated_by)
  select 'ad200000-0000-4000-8000-000000000001', f.v, o.v, 'pin_wrong', '{"n": 2, "secret_note": "1234"}'::jsonb, o.v, o.v
    from fx f, fx o where f.k = 'org' and o.k = 'owner' $$, '1: a wrong-PIN note is recorded');
select is((select count(*)::int from public.audit_log where entity = 'security_events'
            and entity_id = 'ad200000-0000-4000-8000-000000000001' and action = 'security_pin_wrong'), 1,
  '2: one audit row for it');
select is((select diff ->> 'kind' from public.audit_log where entity_id = 'ad200000-0000-4000-8000-000000000001'), 'pin_wrong',
  '3: it names the kind');
select is((select (diff ? 'n') or (diff ? 'secret_note') or (diff::text like '%1234%') from public.audit_log
            where entity_id = 'ad200000-0000-4000-8000-000000000001'), false, '4: and never the note''s details');
select is((select actor_member_id from public.audit_log where entity_id = 'ad200000-0000-4000-8000-000000000001'),
  (select v from fx where k = 'owner'), '5: the actor is the member who recorded it');
select * from finish();
rollback;
