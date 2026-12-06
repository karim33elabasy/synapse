-- support_settings: migration 20270511010000. The platform admin writes the support block (checked and audited);
-- a clinic owner cannot; every signed-in member reads it. All numbers, emails and links are made up.
begin;
select plan(24);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

insert into auth.users (id, email) values
  ('a1000000-0000-4000-8000-0000000000a1', 'pgtap.support.owner@staff.synapse.invalid'),
  ('f1000000-0000-4000-8000-0000000000f1', 'pgtap.support.admin@staff.synapse.invalid');
insert into public.platform_admins (user_id) values ('f1000000-0000-4000-8000-0000000000f1');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Support Clinic', '[{"name":"Main","code":"SP"}]'::jsonb,
  'a1000000-0000-4000-8000-0000000000a1', 'Owner S', 'pgtap.support');
reset request.jwt.claims;

-- A clinic member (not the owner) of the same clinic.
insert into auth.users (id, email) values ('b1000000-0000-4000-8000-0000000000b1', 'pgtap.support.member@staff.synapse.invalid');
insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
select o.v, 'b1000000-0000-4000-8000-0000000000b1',
       (select r.id from public.roles r where r.org_id = o.v and r.key <> 'owner' order by r.key limit 1),
       'Member S', 'pgtap.support.member'
  from fx o where o.k = 'org';

-- 1. The platform admin saves a full block.
set local role authenticated;
set local request.jwt.claims to '{"sub":"f1000000-0000-4000-8000-0000000000f1","role":"authenticated"}';
select lives_ok($$ select public.platform_support_set('{
  "phones": [{"label": "Sales", "number": "+201001234567"}, {"label": "Hotline", "number": "19999"},
             {"label": "Riyadh", "number": "+966501234567"}],
  "whatsapp": [{"label": "Support", "number": "+201112223334"}, {"label": "Dubai", "number": "+971501234567"}],
  "emails": [{"label": "Support", "address": "support@example.com"}],
  "availability_en": "Sat to Thu, 9 am to 6 pm", "availability_ar": "السبت إلى الخميس",
  "message_en": "Closed on public holidays.", "message_ar": "",
  "social": {"facebook": "https://www.facebook.com/example", "x": "https://x.com/example", "tiktok": ""}
}'::jsonb) $$, '1. the platform admin saves the support block');
select is((select jsonb_array_length(value -> 'phones') from public.platform_settings where key = 'support_contact'), 3,
  '2. three phones are stored');
select is((select value -> 'social' from public.platform_settings where key = 'support_contact'),
  '{"facebook": "https://www.facebook.com/example", "x": "https://x.com/example"}'::jsonb,
  '3. an empty link is left out');
select is(public.platform_support_get() ->> 'availability_en', 'Sat to Thu, 9 am to 6 pm', '4. the admin reads it back');
reset role;
select is((select count(*)::integer from public.platform_audit
            where action = 'support_set' and admin_id = 'f1000000-0000-4000-8000-0000000000f1'), 1,
  '5. the save is audited');

-- 6-17. Bad values are refused with invalid_value.
set local role authenticated;
set local request.jwt.claims to '{"sub":"f1000000-0000-4000-8000-0000000000f1","role":"authenticated"}';
select throws_ok($$ select public.platform_support_set('{"phones": [{"label": "x", "number": "01001234567"}]}') $$,
  'P0001', 'invalid_value', '6. a number without the country code');
select throws_ok($$ select public.platform_support_set('{"phones": [{"label": "x", "number": "+20100123456"}]}') $$,
  'P0001', 'invalid_value', '7. an Egyptian mobile one digit short');
select throws_ok($$ select public.platform_support_set('{"whatsapp": [{"label": "x", "number": "+20223456789"}]}') $$,
  'P0001', 'invalid_value', '8. an Egyptian landline is not a WhatsApp number');
select throws_ok($$ select public.platform_support_set('{"whatsapp": [{"label": "x", "number": "19999"}]}') $$,
  'P0001', 'invalid_value', '9. a hotline is not a WhatsApp number');
select throws_ok($$ select public.platform_support_set('{"phones": [{"label": "x", "number": "+96550123"}]}') $$,
  'P0001', 'invalid_value', '10. a Kuwaiti number one digit short');
select throws_ok($$ select public.platform_support_set('{"emails": [{"label": "x", "address": "not-an-email"}]}') $$,
  'P0001', 'invalid_value', '11. a bad email');
select throws_ok($$ select public.platform_support_set('{"social": {"facebook": "http://facebook.com/example"}}') $$,
  'P0001', 'invalid_value', '12. a link that is not https');
select throws_ok($$ select public.platform_support_set('{"social": {"instagram": "https://example.com/x"}}') $$,
  'P0001', 'invalid_value', '13. an Instagram link on another host');
select throws_ok($$ select public.platform_support_set('{"social": {"myspace": "https://myspace.com/x"}}') $$,
  'P0001', 'invalid_value', '14. an unknown network');
select throws_ok($$ select public.platform_support_set('{"phone": "+201001234567"}') $$,
  'P0001', 'invalid_value', '15. an unknown key');
select throws_ok($$ select public.platform_support_set(jsonb_build_object('message_en', repeat('a', 501))) $$,
  'P0001', 'invalid_value', '16. a message over 500 characters');
select throws_ok($$ select public.platform_support_set('{"phones": [{"number": "+201001234567"},{"number": "+201001234567"},
  {"number": "+201001234567"},{"number": "+201001234567"},{"number": "+201001234567"},{"number": "+201001234567"}]}') $$,
  'P0001', 'invalid_value', '17. more than five phones');
select lives_ok($$ select public.platform_support_set('{"phones": [{"number": "+97412345678"}, {"number": "+96612345678"},
  {"number": "+9668001234567"}, {"number": "+97317123456"}, {"number": "+96824123456"}]}') $$,
  '18. Gulf numbers (Qatar, Saudi landline and toll-free, Bahrain, Oman) are accepted');

-- 19-21. The clinic owner can neither save nor read through the admin functions, nor write the row directly.
set local request.jwt.claims to '{"sub":"a1000000-0000-4000-8000-0000000000a1","role":"authenticated"}';
select throws_ok($$ select public.platform_support_set('{}'::jsonb) $$, 'P0001', 'not_allowed',
  '19. a clinic owner cannot save');
select throws_ok($$ select public.platform_support_get() $$, 'P0001', 'not_allowed',
  '20. a clinic owner cannot use the admin read');
do $d$ begin
  update public.platform_settings set value = '{}'::jsonb where key = 'support_contact';
exception when insufficient_privilege then null;
end $d$;
reset role;
select is((select jsonb_array_length(value -> 'phones') from public.platform_settings where key = 'support_contact'), 5,
  '21. a direct update by the owner changes nothing (no write policy)');

-- 22-23. Members read the support row (and still the licence contact), never other keys.
set local role authenticated;
set local request.jwt.claims to '{"sub":"b1000000-0000-4000-8000-0000000000b1","role":"authenticated"}';
select is((select count(*)::integer from public.platform_settings where key = 'support_contact'), 1,
  '22. a clinic member reads the support row');
select is((select count(*)::integer from public.platform_settings
            where key not in ('support_contact', 'licence_contact')), 0,
  '23. a clinic member reads no other platform setting');
reset role;

-- 24. Anonymous callers cannot run the admin functions.
select ok(not has_function_privilege('anon', 'public.platform_support_set(jsonb)', 'execute'),
  '24. anon cannot call platform_support_set');

select * from finish();
rollback;
