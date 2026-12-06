-- =====================================================================================================================
-- SYNAPSE QA fixtures (readiness review, phase 0) — supabase/qa/seed_qa.sql
--
-- WHAT: two separate QA clinics on the shared dev/staging project, one sign-in per real role in each, and realistic
--       fake data (patients, doctors with schedules, appointments incl. overlaps, visits, invoices incl. 100 % discount,
--       payments, a cash day).
--         * "QA عيادة أ"  dental,          1 branch  (code QAA)
--         * "QA عيادة ب"  multi-specialty, 2 branches (codes QBA, QBB)
--       Roles (role_templates()): owner, branch_manager, receptionist, accountant, cashier, doctor, room_assistant.
--
-- SCOPE / SAFETY:
--   * Touches ONLY rows that belong to the two QA clinics (found by their owner sign-in names `qa-a-owner` and
--     `qa-b-owner`) plus the QA Auth users (`qa-*@staff.synapse.invalid`) and the Vault secret `qa_test_accounts`.
--   * No DELETE / DROP / TRUNCATE / ALTER anywhere. No schema change. Temporary helpers live in `pg_temp` only.
--   * Re-runnable: every id is a deterministic UUID v5 (namespace below), writes go through the app's own RPCs
--     (`create_clinic`, `staff_create_member`, `staff_set_doctor`, `set_my_pin`, `register_device`, `merge_row`,
--     `merge_contact`, `record_money`) which upsert by id, and money rows are skipped when they already exist.
--     Nothing needs cleaning between runs. If a full reset is ever wanted it must be scoped to the two QA org ids
--     (and their Auth users) only — this file deliberately contains no cleanup.
--   * Emails: the app's sign-in door only accepts `<sign-in name>@staff.synapse.invalid` (staff-sign-in, staff-admin,
--     lib/core/auth/data/auth_constants.dart), so QA accounts use that RFC 2606 `.invalid` domain (cannot receive
--     mail) with a `qa-` prefix instead of `@qa.synapse.invalid`, which the app could never sign in with.
--   * Phones are clearly fake (+2010000xxxxx / 0100000xxxx). No channel (WhatsApp/Meta) is connected to the QA
--     clinics, so the growth engine cannot send anything for them.
--
-- SECRETS: passwords and PINs are generated inside the database at run time (gen_random_bytes) for accounts that do
--   not exist yet, and stored only in Supabase Vault as ONE secret `qa_test_accounts` (JSON array of
--   {role, clinic, sign_in_name, email, password, pin}). They are never selected, printed or written to a file.
--   Existing accounts keep their password (the Vault entry is kept).
--   QA accounts are created with must_change_password = false so testers can reuse the Vault password.
--
-- HOW TO RUN: as `postgres` (Supabase SQL editor, `psql`, or the Supabase MCP `execute_sql`), part by part or whole.
--   Each part is one DO block (one transaction). The RPCs read the caller from `request.jwt.claims`, so each block
--   sets the claims of the QA member doing the action (transaction-local), exactly like the app's JWT would.
--   Auth users are inserted into `auth.users` / `auth.identities` the way Supabase's own seed docs do (bcrypt via
--   pgcrypto, confirmed email); no Auth setting is changed (sign-ups stay disabled).
-- =====================================================================================================================

-- ---------------------------------------------------------------------------------------------------------------------
-- Part 0: session helpers (pg_temp only; run this part together with every other part).
-- ---------------------------------------------------------------------------------------------------------------------
create or replace function pg_temp.qa_id(p_key text) returns uuid language sql immutable as $$
  select extensions.uuid_generate_v5('6d1e3f1a-51a0-4c55-9a4c-7b0c2f9e5a11'::uuid, 'synapse-qa:' || p_key)
$$;

create or replace function pg_temp.qa_pbkdf2(p_pin text, p_salt bytea, p_iter int) returns bytea language plpgsql as $$
declare
  u bytea;
  acc bit(256);
  k bytea := convert_to(p_pin, 'UTF8');
begin
  -- PBKDF2-HMAC-SHA256, one 32-byte block (same as lib/core/auth/data/pin_hasher.dart; RFC 6070-style vectors checked).
  u := extensions.hmac(p_salt || '\x00000001'::bytea, k, 'sha256');
  acc := ('x' || encode(u, 'hex'))::bit(256);
  for i in 2..p_iter loop
    u := extensions.hmac(u, k, 'sha256');
    acc := acc # ('x' || encode(u, 'hex'))::bit(256);
  end loop;
  return decode(lpad(to_hex(substring(acc from 1 for 64)::bigint), 16, '0')
             || lpad(to_hex(substring(acc from 65 for 64)::bigint), 16, '0')
             || lpad(to_hex(substring(acc from 129 for 64)::bigint), 16, '0')
             || lpad(to_hex(substring(acc from 193 for 64)::bigint), 16, '0'), 'hex');
end
$$;

create or replace function pg_temp.qa_as(p_user uuid) returns void language sql as $$
  select set_config('request.jwt.claims',
    jsonb_build_object('sub', p_user, 'role', 'authenticated', 'aud', 'authenticated')::text, true)
$$;

-- The QA org of a clinic key ('a' / 'b'), found from its owner's sign-in name (never by name match on other clinics).
create or replace function pg_temp.qa_org(p_k text) returns uuid language sql stable as $$
  select m.org_id from public.members m where m.sign_in_name = 'qa-' || p_k || '-owner'
$$;

-- A QA member id / Auth user id by sign-in name.
create or replace function pg_temp.qa_member(p_name text) returns uuid language sql stable as $$
  select m.id from public.members m where m.sign_in_name = p_name and m.sign_in_name like 'qa-%'
$$;

-- Act as a QA member: the RPCs below read auth.uid() from these claims (transaction-local).
create or replace function pg_temp.qa_act(p_name text) returns void language sql as $$
  select pg_temp.qa_as(pg_temp.qa_id('user:' || p_name))
$$;

-- merge_row as the app's upload does (PUT = create or last-wins update), with a deterministic id.
create or replace function pg_temp.qa_put(p_table text, p_key text, p_k text, p_data jsonb) returns uuid
language plpgsql as $$
begin
  perform public.merge_row(p_table, pg_temp.qa_id(p_key), 'PUT',
    p_data || jsonb_build_object('id', pg_temp.qa_id(p_key), 'org_id', pg_temp.qa_org(p_k)), now());
  return pg_temp.qa_id(p_key);
end
$$;

-- ---------------------------------------------------------------------------------------------------------------------
-- Part 1: Auth users, clinics, members (one per role), PINs, Vault secret.
-- ---------------------------------------------------------------------------------------------------------------------
do $part1$
declare
  c_domain constant text := 'staff.synapse.invalid';
  v_clinics jsonb := '[
    {"k":"a","name":"QA عيادة أ","branches":[{"name":"QA أ - الفرع الرئيسي","code":"QAA"}]},
    {"k":"b","name":"QA عيادة ب","branches":[{"name":"QA ب - فرع مدينة نصر","code":"QBA"},{"name":"QA ب - فرع المعادي","code":"QBB"}]}
  ]';
  v_roles jsonb := '[
    {"key":"owner","slug":"owner","name":"QA مالك العيادة"},
    {"key":"branch_manager","slug":"manager","name":"QA مدير الفرع"},
    {"key":"receptionist","slug":"reception","name":"QA موظفة الاستقبال"},
    {"key":"accountant","slug":"accountant","name":"QA المحاسب"},
    {"key":"cashier","slug":"cashier","name":"QA الخزنة"},
    {"key":"doctor","slug":"doctor","name":"QA د. الطبيب"},
    {"key":"room_assistant","slug":"assistant","name":"QA مساعدة الكشف"}
  ]';
  c jsonb; r jsonb;
  v_name text; v_email text; v_uid uuid; v_pw text; v_pin text; v_salt bytea;
  v_org uuid; v_owner_member uuid; v_owner_uid uuid; v_member uuid;
  v_new jsonb := '[]';
  v_old jsonb; v_secret_id uuid; v_all jsonb;
begin
  for c in select * from jsonb_array_elements(v_clinics) loop
    for r in select * from jsonb_array_elements(v_roles) loop
      v_name := 'qa-' || (c ->> 'k') || '-' || (r ->> 'slug');
      v_email := v_name || '@' || c_domain;
      v_uid := pg_temp.qa_id('user:' || v_name);

      -- 1. Auth user (only when missing; an existing one keeps its password).
      if not exists (select 1 from auth.users u where u.id = v_uid) then
        v_pw := 'Qa-' || translate(encode(extensions.gen_random_bytes(18), 'base64'), '+/=', 'kmz');
        v_salt := extensions.gen_random_bytes(3);
        v_pin := lpad(((get_byte(v_salt, 0) * 65536 + get_byte(v_salt, 1) * 256 + get_byte(v_salt, 2)) % 1000000)::text, 6, '0');
        insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
                                raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
                                confirmation_token, recovery_token, email_change_token_new, email_change)
        values ('00000000-0000-0000-0000-000000000000', v_uid, 'authenticated', 'authenticated', v_email,
                extensions.crypt(v_pw, extensions.gen_salt('bf', 10)), now(),
                '{"provider":"email","providers":["email"]}', '{"qa_fixture":true}', now(), now(), '', '', '', '');
        insert into auth.identities (provider_id, user_id, identity_data, provider, created_at, updated_at)
        values (v_uid::text, v_uid,
                jsonb_build_object('sub', v_uid::text, 'email', v_email, 'email_verified', true, 'phone_verified', false),
                'email', now(), now());
        v_new := v_new || jsonb_build_object('role', r ->> 'key', 'clinic', c ->> 'name', 'sign_in_name', v_name,
                                             'email', v_email, 'password', v_pw, 'pin', v_pin);
      end if;
    end loop;

    -- 2. The clinic, through create_clinic (the path staff-admin / platform-admin use), once.
    v_owner_uid := pg_temp.qa_id('user:qa-' || (c ->> 'k') || '-owner');
    select m.org_id, m.id into v_org, v_owner_member
      from public.members m where m.sign_in_name = 'qa-' || (c ->> 'k') || '-owner';
    if v_org is null then
      perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
      v_org := public.create_clinic(c ->> 'name', c -> 'branches', v_owner_uid, 'QA مالك العيادة',
                                    'qa-' || (c ->> 'k') || '-owner');
      select m.id into v_owner_member from public.members m where m.org_id = v_org and m.user_id = v_owner_uid;
    end if;

    -- 3. One member per other role, through staff_create_member (the SQL behind staff-admin create_member).
    for r in select * from jsonb_array_elements(v_roles) where value ->> 'key' <> 'owner' loop
      v_name := 'qa-' || (c ->> 'k') || '-' || (r ->> 'slug');
      if not exists (select 1 from public.members m where m.sign_in_name = v_name) then
        perform public.staff_create_member(v_org, v_owner_member, pg_temp.qa_id('user:' || v_name),
                                           r ->> 'name', v_name, r ->> 'key');
      end if;
    end loop;
    -- QA accounts keep the Vault password (no forced change on first sign-in). QA clinic rows only.
    update public.members m set must_change_password = false
     where m.org_id = v_org and m.sign_in_name like 'qa-%' and m.must_change_password;
  end loop;

  -- 4. PINs: hashed like the app (PBKDF2-SHA256, 210 000 rounds, 16-byte salt) and set through set_my_pin as the
  --    member themself. Only for accounts created in this run (their PIN is in v_new).
  for r in select * from jsonb_array_elements(v_new) loop
    v_uid := pg_temp.qa_id('user:' || (r ->> 'sign_in_name'));
    v_salt := extensions.gen_random_bytes(16);
    perform pg_temp.qa_as(v_uid);
    perform public.set_my_pin('pbkdf2-sha256$210000$' || encode(v_salt, 'base64') || '$'
                              || encode(pg_temp.qa_pbkdf2(r ->> 'pin', v_salt, 210000), 'base64'));
  end loop;
  perform set_config('request.jwt.claims', '', true);

  -- 5. Vault: one secret `qa_test_accounts`, entries merged by email (new accounts replace nothing else).
  if jsonb_array_length(v_new) > 0 then
    select s.id, s.decrypted_secret::jsonb into v_secret_id, v_old
      from vault.decrypted_secrets s where s.name = 'qa_test_accounts';
    select coalesce(jsonb_agg(e), '[]') into v_all from (
      select e from jsonb_array_elements(coalesce(v_old, '[]')) e
       where not exists (select 1 from jsonb_array_elements(v_new) n where n ->> 'email' = e ->> 'email')
      union all
      select n from jsonb_array_elements(v_new) n) x;
    if v_secret_id is null then
      perform vault.create_secret(v_all::text, 'qa_test_accounts',
        'SYNAPSE readiness QA accounts (fake clinics QA عيادة أ / ب). role, clinic, sign_in_name, email, password, pin.');
    else
      perform vault.update_secret(v_secret_id, v_all::text);
    end if;
  end if;
  raise notice 'qa part1: % new accounts', jsonb_array_length(v_new);
end
$part1$;

-- ---------------------------------------------------------------------------------------------------------------------
-- Part 2: each clinic's PC, specialties, services and prices, doctors with weekly schedules; doctor accounts linked.
--         Acts as the QA owner (register_device, merge_row) — the same RPCs the app's setup screens upload through.
-- ---------------------------------------------------------------------------------------------------------------------
do $part2$
declare
  k text; v_org uuid; v_dev uuid; v_branch uuid; v_branch2 uuid; v_dep uuid; v_doc uuid; v_sch uuid;
  r jsonb; p jsonb; i int;
  v_setup jsonb := '{
    "a": {"deps": [{"key":"dent","name":"أسنان","color":1}],
          "items": [
            {"key":"a-kashf","dep":"dent","name":"كشف أسنان","type":"consultation","min":20,"price":30000},
            {"key":"a-followup","dep":"dent","name":"متابعة","type":"follow_up","min":15,"price":0},
            {"key":"a-filling","dep":"dent","name":"حشو كومبوزيت","type":"procedure","min":40,"price":80000},
            {"key":"a-extract","dep":"dent","name":"خلع ضرس","type":"procedure","min":30,"price":50000},
            {"key":"a-scaling","dep":"dent","name":"تنظيف جير وتلميع","type":"procedure","min":30,"price":60000},
            {"key":"a-rct","dep":"dent","name":"علاج عصب (حشو عصب) ضرس خلفي","type":"session","min":60,"price":250000},
            {"key":"a-crown","dep":"dent","name":"طربوش زيركون","type":"procedure","min":45,"price":450000}],
          "doctors": [
            {"key":"a-doc1","name":"د. أحمد عبد الرحمن الشرقاوي","title":"د.","dep":"dent","gender":"male","branches":[1],
             "periods":[{"wd":6,"s":"17:00","e":"22:00","policy":"fixed_time"},{"wd":1,"s":"17:00","e":"22:00","policy":"fixed_time"},{"wd":3,"s":"17:00","e":"22:00","policy":"fixed_time"}]},
            {"key":"a-doc2","name":"د. منى السيد إبراهيم","title":"د.","dep":"dent","gender":"female","branches":[1],
             "periods":[{"wd":7,"s":"10:00","e":"14:00","policy":"fixed_time"},{"wd":2,"s":"10:00","e":"14:00","policy":"fixed_time"},{"wd":4,"s":"10:00","e":"14:00","policy":"fixed_time"}]}],
          "doctor_account":"a-doc1"},
    "b": {"deps": [{"key":"int","name":"باطنة","color":2},{"key":"ped","name":"أطفال","color":3},{"key":"derm","name":"جلدية","color":4}],
          "items": [
            {"key":"b-int-kashf","dep":"int","name":"كشف باطنة","type":"consultation","min":15,"price":40000},
            {"key":"b-int-ecg","dep":"int","name":"رسم قلب","type":"procedure","min":10,"price":15000},
            {"key":"b-ped-kashf","dep":"ped","name":"كشف أطفال","type":"consultation","min":15,"price":35000},
            {"key":"b-ped-neb","dep":"ped","name":"جلسة بخار (نيبولايزر)","type":"session","min":20,"price":10000},
            {"key":"b-derm-kashf","dep":"derm","name":"كشف جلدية","type":"consultation","min":15,"price":45000},
            {"key":"b-derm-laser","dep":"derm","name":"جلسة ليزر إزالة شعر - منطقة صغيرة","type":"session","min":30,"price":120000},
            {"key":"b-followup","dep":"int","name":"استشارة / متابعة","type":"follow_up","min":10,"price":0}],
          "doctors": [
            {"key":"b-doc1","name":"د. محمود عبد العزيز","title":"د.","dep":"int","gender":"male","branches":[1,2],
             "periods":[{"wd":6,"s":"18:00","e":"21:00","policy":"fixed_time","b":1},{"wd":1,"s":"18:00","e":"21:00","policy":"fixed_time","b":1},{"wd":3,"s":"12:00","e":"15:00","policy":"fixed_time","b":2}]},
            {"key":"b-doc2","name":"د. إيمان فاروق","title":"د.","dep":"ped","gender":"female","branches":[1],
             "periods":[{"wd":7,"s":"16:00","e":"20:00","policy":"fixed_time","b":1},{"wd":2,"s":"16:00","e":"20:00","policy":"fixed_time","b":1},{"wd":4,"s":"16:00","e":"20:00","policy":"fixed_time","b":1}]},
            {"key":"b-doc3","name":"د. شريف أسامة","title":"د.","dep":"derm","gender":"male","branches":[2],
             "periods":[{"wd":6,"s":"11:00","e":"15:00","policy":"fixed_time","b":2},{"wd":2,"s":"11:00","e":"15:00","policy":"fixed_time","b":2},{"wd":5,"s":"11:00","e":"15:00","policy":"fixed_time","b":2}]}],
          "doctor_account":"b-doc1"}
  }';
begin
  for k in select unnest(array['a', 'b']) loop
    v_org := pg_temp.qa_org(k);
    if v_org is null then raise exception 'qa clinic % missing: run part 1', k; end if;
    perform pg_temp.qa_act('qa-' || k || '-owner');
    select b.id into v_branch from public.branches b where b.org_id = v_org order by b.code limit 1;
    select b.id into v_branch2 from public.branches b where b.org_id = v_org order by b.code offset 1 limit 1;

    -- The clinic's PC(s) (once, one per branch): register_device as the owner.
    for i in 1..(case when v_branch2 is null then 1 else 2 end) loop
      if not exists (select 1 from public.devices d where d.org_id = v_org and d.name = 'QA PC ' || i) then
        perform public.register_device(case i when 1 then v_branch else v_branch2 end, 'QA PC ' || i, 'qa-seed');
      end if;
    end loop;
    select d.id into v_dev from public.devices d where d.org_id = v_org and d.name = 'QA PC 1';
    -- Every QA member "signed in" on the clinic's PCs: enroll_member_device as that member (idempotent).
    for r in select to_jsonb(m.sign_in_name) from public.members m where m.org_id = v_org and m.sign_in_name like 'qa-%' loop
      perform pg_temp.qa_act(r #>> '{}');
      perform public.enroll_member_device(d.id) from public.devices d where d.org_id = v_org and d.name like 'QA PC %';
    end loop;
    perform pg_temp.qa_act('qa-' || k || '-owner');

    for r in select * from jsonb_array_elements(v_setup -> k -> 'deps') loop
      perform pg_temp.qa_put('departments', k || ':dep:' || (r ->> 'key'), k, jsonb_build_object(
        'name', r ->> 'name', 'name_i18n', jsonb_build_object('ar', r ->> 'name'), 'color_index', (r ->> 'color')::int,
        'is_active', true, 'device_id', v_dev));
    end loop;
    for r in select * from jsonb_array_elements(v_setup -> k -> 'items') loop
      perform pg_temp.qa_put('catalog_items', k || ':item:' || (r ->> 'key'), k, jsonb_build_object(
        'department_id', pg_temp.qa_id(k || ':dep:' || (r ->> 'dep')), 'kind', 'service', 'service_type', r ->> 'type',
        'name', r ->> 'name', 'name_i18n', jsonb_build_object('ar', r ->> 'name'), 'duration_min', (r ->> 'min')::int,
        'default_price_minor', (r ->> 'price')::bigint, 'is_active', true, 'cost_kind', 'none', 'cost_value', 0,
        'device_id', v_dev));
    end loop;
    for r in select * from jsonb_array_elements(v_setup -> k -> 'doctors') loop
      v_doc := pg_temp.qa_put('doctors', k || ':doc:' || (r ->> 'key'), k, jsonb_build_object(
        'name', r ->> 'name', 'name_i18n', jsonb_build_object('ar', r ->> 'name'), 'title', r ->> 'title',
        'department_id', pg_temp.qa_id(k || ':dep:' || (r ->> 'dep')), 'gender', r ->> 'gender',
        'phone_e164', '+2010000' || lpad((abs(hashtext(r ->> 'key')) % 100000)::text, 5, '0'),
        'branch_ids', (select jsonb_agg(case x::int when 1 then v_branch else v_branch2 end)
                         from jsonb_array_elements_text(r -> 'branches') x),
        'offers_all_of_specialty', true, 'is_active', true, 'device_id', v_dev));
      v_sch := pg_temp.qa_put('doctor_schedules', k || ':sch:' || (r ->> 'key'), k, jsonb_build_object(
        'doctor_id', v_doc, 'kind', 'regular', 'label', 'الجدول الأساسي', 'device_id', v_dev));
      for p in select * from jsonb_array_elements(r -> 'periods') loop
        perform pg_temp.qa_put('doctor_periods', k || ':per:' || (r ->> 'key') || ':' || (p ->> 'wd') || ':' || (p ->> 's'), k,
          jsonb_build_object('schedule_id', v_sch, 'doctor_id', v_doc,
            'branch_id', case coalesce((p ->> 'b')::int, 1) when 1 then v_branch else v_branch2 end,
            'weekday', (p ->> 'wd')::int, 'starts', p ->> 's', 'ends', p ->> 'e', 'policy', p ->> 'policy',
            'room', 'غرفة 1', 'device_id', v_dev));
      end loop;
    end loop;

    -- The doctor account is linked to its doctor (staff_set_doctor, the SQL behind staff-admin set_doctor).
    if (select m.doctor_id from public.members m where m.id = pg_temp.qa_member('qa-' || k || '-doctor')) is null then
      perform public.staff_set_doctor(v_org, pg_temp.qa_member('qa-' || k || '-owner'),
        pg_temp.qa_member('qa-' || k || '-doctor'), pg_temp.qa_id(k || ':doc:' || (v_setup -> k ->> 'doctor_account')));
    end if;
  end loop;
  perform set_config('request.jwt.claims', '', true);
end
$part2$;

-- ---------------------------------------------------------------------------------------------------------------------
-- Part 3: patients, through merge_contact as the QA receptionist (patients.create).
--   A: 60 patients, B: 45 patients. Long 4–5 part Arabic names (one near the 120-character limit), the same names
--   with and without hamza / ى-ي / ة-ه (أحمد/احمد, إيمان/ايمان, مصطفى/مصطفي, فاطمة/فاطمه...), families sharing one
--   phone, a near-duplicate pair for merge tests, "empty profile" patients (name + phone only), and phones in the
--   formats people type (01x, +20, 0020, with spaces) — in `phone2`, plus a few imported rows that kept the raw
--   format in `phone_e164` (source 'import'). All numbers are in the fake range 0100000xxxx / +20100000xxxx.
-- ---------------------------------------------------------------------------------------------------------------------
do $part3$
declare
  k text; v_org uuid; v_dev uuid; v_bcode text; v_dcode text; v_n int; i int;
  v_first text[] := array['أحمد','احمد','محمد','محمود','مصطفى','مصطفي','إبراهيم','ابراهيم','عبد الرحمن','يوسف',
                          'فاطمة','فاطمه','إيمان','ايمان','إسراء','اسراء','آية','ايه','عائشة','عايشة',
                          'مؤمن','مومن','هدى','هدي','أسماء','اسماء','عمر','خالد','نور','سلمى'];
  v_male boolean[] := array[true,true,true,true,true,true,true,true,true,true,
                            false,false,false,false,false,false,false,false,false,false,
                            true,true,false,false,false,false,true,true,false,false];
  v_mid text[] := array['محمد','أحمد','عبد الله','السيد','عبد الفتاح','حسن','حسين','علي','على','إسماعيل','اسماعيل','مصطفى'];
  v_last text[] := array['الشرقاوي','المنياوي','عبد الحميد','أبو العلا','ابو العلا','الدمرداش','السيد أحمد','الجمال',
                         'عبد المقصود','البحيري','الإسكندراني','الاسكندراني','رمضان','الفقي','عثمان'];
  v_area text[] := array['مدينة نصر','المعادي','شبرا','الهرم','مصر الجديدة','حلوان','الزيتون','العباسية'];
  v_name text; v_phone text; v_phone2 text; v_e164 text; v_src text; v_data jsonb; v_seq int;
begin
  for k in select unnest(array['a', 'b']) loop
    v_org := pg_temp.qa_org(k);
    perform pg_temp.qa_act('qa-' || k || '-reception');
    select d.id, d.code, b.code into v_dev, v_dcode, v_bcode
      from public.devices d join public.branches b on b.id = d.branch_id
     where d.org_id = v_org and d.name = 'QA PC 1';
    v_n := case k when 'a' then 60 else 45 end;
    for i in 1..v_n loop
      v_seq := case k when 'a' then 0 else 500 end + i;
      v_name := v_first[1 + (i - 1) % 30] || ' ' || v_mid[1 + (i * 7) % 12] || ' ' || v_mid[1 + (i * 5) % 12]
                || ' ' || v_last[1 + (i * 3) % 15];
      if i % 9 = 0 then v_name := v_name || ' ' || v_last[1 + (i * 11) % 15]; end if;   -- 5-part names
      if i = 7 then   -- near the 120-character limit
        v_name := 'عبد الرحمن محمد عبد الفتاح إسماعيل السيد أبو العلا الشرقاوي عبد المقصود الإسكندراني البحيري الدمرداش';
      end if;
      if i = 12 then v_name := 'أحمد محمد علي الجمال'; end if;   -- near-duplicate pair (12 / 13) for merge tests
      if i = 13 then v_name := 'احمد محمد على الجمال'; end if;
      v_e164 := '+20100000' || lpad(v_seq::text, 4, '0');
      if i in (21, 22, 23) then v_e164 := '+20100000' || lpad((case k when 'a' then 20 else 520 end)::text, 4, '0'); end if; -- one family phone
      if i = 13 then v_e164 := '+20100000' || lpad((v_seq - 1)::text, 4, '0'); end if;  -- same phone as #12
      v_phone := '0' || substr(v_e164, 4);                        -- 0100000xxxx
      v_phone2 := case i % 5
        when 1 then substr(v_phone, 1, 4) || ' ' || substr(v_phone, 5, 3) || ' ' || substr(v_phone, 8)   -- 0100 000 xxxx
        when 2 then '+20 ' || substr(v_e164, 4, 3) || ' ' || substr(v_e164, 7, 3) || ' ' || substr(v_e164, 10) -- +20 100 000 xxxx
        when 3 then '0020' || substr(v_e164, 4)                                                         -- 0020100000xxxx
        else null end;
      v_src := 'walk_in';
      if i in (31, 32, 33, 34) then   -- imported rows that kept the typed format
        v_src := 'import';
        v_e164 := case i when 31 then v_phone when 32 then '+20 ' || substr(v_e164, 4, 3) || ' ' || substr(v_e164, 7, 3) || ' ' || substr(v_e164, 10)
                         when 33 then substr(v_phone, 1, 3) || ' ' || substr(v_phone, 4, 4) || ' ' || substr(v_phone, 8)
                         else '0020' || substr(v_e164, 4) end;
      end if;
      v_data := jsonb_build_object('id', pg_temp.qa_id(k || ':patient:' || i), 'org_id', v_org,
        'code', v_bcode || '-' || v_dcode || '-' || lpad(i::text, 6, '0'),
        'full_name', v_name, 'phone_e164', v_e164, 'source', v_src, 'lifecycle', 'active', 'device_id', v_dev,
        'first_branch_id', (select d.branch_id from public.devices d where d.id = v_dev));
      if i % 10 not in (5, 0) then   -- every 5th patient keeps an "empty profile" (name + phone only)
        v_data := v_data || jsonb_build_object(
          'gender', case when v_male[1 + (i - 1) % 30] then 'male' else 'female' end,
          'birth_date', (date '1950-01-01' + ((i * 977) % 25000))::text,
          'birth_date_is_estimate', i % 4 = 0,
          'area', v_area[1 + i % 8]);
        if v_phone2 is not null then v_data := v_data || jsonb_build_object('phone2', v_phone2); end if;
        if i % 6 = 0 then v_data := v_data || jsonb_build_object('notes', 'QA: مريض تجريبي — حساسية بنسلين (بيانات وهمية)'); end if;
      end if;
      if i in (22, 23) then
        v_data := v_data || jsonb_build_object('family_id', pg_temp.qa_id(k || ':family:1'),
          'family_role', case i when 22 then 'son' else 'daughter' end,
          'guardian_contact_id', pg_temp.qa_id(k || ':patient:21'), 'guardian_relation', 'mother');
      end if;
      if i = 21 then v_data := v_data || jsonb_build_object('family_id', pg_temp.qa_id(k || ':family:1'), 'family_role', 'mother'); end if;
      perform public.merge_contact(pg_temp.qa_id(k || ':patient:' || i), 'PUT', v_data, now());
    end loop;
  end loop;
  perform set_config('request.jwt.claims', '', true);
end
$part3$;

-- ---------------------------------------------------------------------------------------------------------------------
-- Part 4: appointments (incl. overlaps), today's queue, visits, invoices (discounts incl. 100 %), payments, a cash day.
--   Dates are anchored on 2026-12-06 (Cairo), 14 days back to 10 days ahead, on each doctor's working weekdays
--   (ISO weekday, 1 = Monday), so every re-run produces the same rows. Bookings and visits go through merge_row as the
--   QA receptionist; money rows through record_money (insert-only, skipped when the id already exists): invoices as the
--   QA receptionist (the owner above the 10 % discount limit), payments and the cash day as the QA cashier.
--   Back-dated entries raise `late_entry` review flags by design (edit_days_back = 0 for these roles).
-- ---------------------------------------------------------------------------------------------------------------------
create or replace function pg_temp.qa_money(p_table text, p_row jsonb) returns void language plpgsql as $$
begin
  if not exists (select 1 from public.invoices where id = (p_row ->> 'id')::uuid
                 union all select 1 from public.invoice_lines where id = (p_row ->> 'id')::uuid
                 union all select 1 from public.payments where id = (p_row ->> 'id')::uuid
                 union all select 1 from public.cash_days where id = (p_row ->> 'id')::uuid) then
    perform public.record_money(p_table, p_row);
  end if;
end
$$;

do $part4$
declare
  c_anchor constant date := date '2026-12-06';
  c_tz constant text := 'Africa/Cairo';
  k text; v_org uuid; d int; v_day date; per record; slot int; v_n int; v_pat int;
  v_appt uuid; v_status text; v_start time; v_min int; v_item uuid; v_item_price bigint; v_item_name text;
  v_dev uuid; v_dev_code text; v_bcode text; v_dep uuid; v_visit uuid; v_at timestamptz; v_inv uuid; v_line uuid;
  v_inv_no int; v_rcpt_no int; v_disc bigint; v_total bigint; v_author uuid; v_author_name text; v_cashier uuid;
  v_cash_method uuid; v_card_method uuid; v_cash_day uuid; v_drawer uuid; v_paid bigint; v_tkt int;
  v_reception text; v_npat int; v_reason text;
begin
  for k in select unnest(array['a', 'b']) loop
    v_org := pg_temp.qa_org(k);
    v_reception := 'qa-' || k || '-reception';
    v_cashier := pg_temp.qa_member('qa-' || k || '-cashier');
    v_npat := case k when 'a' then 60 else 45 end;
    select id into v_cash_method from public.payment_methods where org_id = v_org and code = 'cash';
    select id into v_card_method from public.payment_methods where org_id = v_org and code = 'card';
    v_n := 0; v_inv_no := 0; v_rcpt_no := 0; v_tkt := 0;

    -- The drawer of the first PC and today's cash day (opened by the cashier).
    perform pg_temp.qa_act('qa-' || k || '-cashier');   -- the drawer is made by whoever opens the day on that PC
    select d2.id into v_dev from public.devices d2 where d2.org_id = v_org and d2.name = 'QA PC 1';
    v_drawer := pg_temp.qa_put('cash_accounts', k || ':drawer:1', k, jsonb_build_object(
      'branch_id', (select branch_id from public.devices where id = v_dev), 'kind', 'drawer', 'device_id', v_dev,
      'is_active', true));
    perform pg_temp.qa_act('qa-' || k || '-cashier');
    v_cash_day := pg_temp.qa_id(k || ':cashday:' || c_anchor);
    perform pg_temp.qa_money('cash_days', jsonb_build_object('id', v_cash_day, 'org_id', v_org,
      'branch_id', (select branch_id from public.devices where id = v_dev), 'cash_account_id', v_drawer,
      'device_id', v_dev, 'business_date', c_anchor, 'opening_minor', 50000, 'opened_by', v_cashier,
      'opened_at', (c_anchor + time '09:00') at time zone c_tz, 'created_by', v_cashier, 'updated_by', v_cashier));

    for d in -14..10 loop
      v_day := c_anchor + d;
      for per in
        select p.doctor_id, p.branch_id, p.starts, p.ends, dr.department_id
          from public.doctor_periods p join public.doctors dr on dr.id = p.doctor_id
         where p.org_id = v_org and p.deleted_at is null and p.weekday = extract(isodow from v_day)::int
         order by p.doctor_id, p.starts
      loop
        select d2.id, d2.code, b.code into v_dev, v_dev_code, v_bcode
          from public.devices d2 join public.branches b on b.id = d2.branch_id
         where d2.org_id = v_org and d2.branch_id = per.branch_id order by d2.code limit 1;
        for slot in 0..(case when d = 0 then 4 else 2 end) loop
          v_n := v_n + 1;
          v_pat := 1 + (v_n * 7) % v_npat;
          -- service: consultation mostly, a procedure every 3rd booking
          select ci.id, ci.default_price_minor, ci.name, ci.duration_min into v_item, v_item_price, v_item_name, v_min
            from public.catalog_items ci
           where ci.org_id = v_org and ci.department_id = per.department_id and ci.kind = 'service'
             and ci.service_type = case when v_n % 3 = 0 then 'procedure' else 'consultation' end
           order by ci.name limit 1;
          if v_item is null then
            select ci.id, ci.default_price_minor, ci.name, ci.duration_min into v_item, v_item_price, v_item_name, v_min
              from public.catalog_items ci where ci.org_id = v_org and ci.department_id = per.department_id
               and ci.service_type = 'consultation' limit 1;
          end if;
          v_min := 20;
          v_start := per.starts::time + make_interval(mins => slot * v_min);
          if v_start + make_interval(mins => v_min) > per.ends::time then exit; end if;
          v_status := case
            when d < 0 then (array['done', 'done', 'done', 'no_show', 'cancelled'])[1 + v_n % 5]
            when d = 0 then (array['done', 'in_room', 'arrived', 'booked', 'confirmed'])[1 + slot % 5]
            else (array['booked', 'confirmed', 'booked'])[1 + v_n % 3] end;
          v_appt := pg_temp.qa_id(k || ':appt:' || v_day || ':' || per.doctor_id || ':' || slot);
          perform pg_temp.qa_act(v_reception);
          perform pg_temp.qa_put('appointments', k || ':appt:' || v_day || ':' || per.doctor_id || ':' || slot, k,
            jsonb_build_object('branch_id', per.branch_id, 'doctor_id', per.doctor_id,
              'contact_id', pg_temp.qa_id(k || ':patient:' || v_pat), 'item_id', v_item,
              'kind', case when v_n % 4 = 0 then 'follow_up' else 'new' end,
              'source', (array['desk', 'phone', 'whatsapp', 'desk'])[1 + v_n % 4],
              'date', v_day, 'starts', to_char(v_start, 'HH24:MI'),
              'ends', to_char(v_start + make_interval(mins => v_min), 'HH24:MI'),
              'status', v_status, 'booking_mode', 'fixed_time',
              'confirm_state', case when v_status = 'confirmed' then 'confirmed' else 'none' end,
              'cancel_reason_code', case when v_status = 'cancelled' then 'patient_asked' end,
              'notes', case when v_n % 10 = 0 then 'QA: ملاحظة حجز تجريبية' end,
              'device_id', v_dev));

          -- Overlap on purpose: a second patient in the exact same slot (first slot of the first future day).
          if d = 1 and slot = 0 then
            perform pg_temp.qa_put('appointments', k || ':appt-overlap:' || v_day || ':' || per.doctor_id, k,
              jsonb_build_object('branch_id', per.branch_id, 'doctor_id', per.doctor_id,
                'contact_id', pg_temp.qa_id(k || ':patient:' || (1 + (v_pat + 3) % v_npat)), 'item_id', v_item,
                'kind', 'new', 'source', 'phone', 'date', v_day, 'starts', to_char(v_start, 'HH24:MI'),
                'ends', to_char(v_start + make_interval(mins => v_min), 'HH24:MI'), 'status', 'booked',
                'booking_mode', 'fixed_time', 'confirm_state', 'none', 'notes', 'QA: حجز متداخل مقصود',
                'device_id', v_dev));
          end if;

          -- Today's queue: arrived / in the room / done.
          if d = 0 and v_status in ('arrived', 'in_room', 'done') then
            v_tkt := v_tkt + 1;
            perform pg_temp.qa_put('queue_tickets', k || ':ticket:' || v_appt, k, jsonb_build_object(
              'appointment_id', v_appt, 'branch_id', per.branch_id, 'doctor_id', per.doctor_id,
              'contact_id', pg_temp.qa_id(k || ':patient:' || v_pat), 'date', v_day, 'ticket_no', v_dev_code || '-' || v_tkt,
              'due_key', extract(epoch from v_start)::double precision, 'booked_on_time', true,
              'status', case v_status when 'arrived' then 'waiting' when 'in_room' then 'in_room' else 'done' end,
              'arrived_at', (v_day + v_start - interval '10 minutes') at time zone c_tz,
              'in_room_at', case when v_status in ('in_room', 'done') then (v_day + v_start) at time zone c_tz end,
              'done_at', case when v_status = 'done' then (v_day + v_start + interval '20 minutes') at time zone c_tz end,
              'device_id', v_dev));
          end if;

          -- Visit, invoice and payment for every finished appointment.
          if v_status = 'done' then
            v_at := (v_day + v_start + interval '15 minutes') at time zone c_tz;
            v_visit := pg_temp.qa_put('visits', k || ':visit:' || v_appt, k, jsonb_build_object(
              'contact_id', pg_temp.qa_id(k || ':patient:' || v_pat), 'branch_id', per.branch_id,
              'doctor_id', per.doctor_id, 'department_id', per.department_id, 'appointment_id', v_appt,
              'visited_at', v_at, 'notes', case when v_n % 5 = 0 then 'QA: زيارة تجريبية' end, 'device_id', v_dev));
            perform pg_temp.qa_put('visit_items', k || ':vitem:' || v_appt, k, jsonb_build_object(
              'visit_id', v_visit, 'item_id', v_item, 'kind', 'service', 'qty', 1, 'device_id', v_dev));

            v_inv_no := v_inv_no + 1;
            v_inv := pg_temp.qa_id(k || ':inv:' || v_appt);
            v_line := pg_temp.qa_id(k || ':invline:' || v_appt);
            -- discounts: every 11th invoice 100 % (owner, reason staff), every 5th 10 % (cashier, family), else none
            v_disc := case when v_inv_no % 11 = 0 then v_item_price
                           when v_inv_no % 5 = 0 then v_item_price / 10 else 0 end;
            v_reason := case when v_inv_no % 11 = 0 then 'staff' when v_disc > 0 then 'family' end;
            -- Invoices need `visits.record` (record_money): the receptionist issues them, the owner when the discount
            -- is above the receptionist's 10 %. NOTE: the first run (2026-12-06) issued them as the cashier, which has
            -- no `visits.record`, so those invoices carry open `no_permission` review flags (kept: money is
            -- insert-only, and they are realistic items for the owner's review screen).
            v_author_name := case when v_inv_no % 11 = 0 then 'qa-' || k || '-owner' else v_reception end;
            v_author := pg_temp.qa_member(v_author_name);
            v_total := v_item_price - v_disc;
            perform pg_temp.qa_act(v_author_name);
            perform pg_temp.qa_money('invoices', jsonb_build_object('id', v_inv, 'org_id', v_org,
              'number', v_bcode || '-' || v_dev_code || '-I' || lpad(v_inv_no::text, 6, '0'),
              'contact_id', pg_temp.qa_id(k || ':patient:' || v_pat), 'branch_id', per.branch_id,
              'doctor_id', per.doctor_id, 'visit_id', v_visit, 'appointment_id', v_appt, 'currency', 'EGP',
              'subtotal_minor', v_item_price, 'line_discount_minor', v_disc, 'invoice_discount_minor', 0,
              'total_minor', v_total, 'line_count', 1, 'issued_at', v_at, 'issued_by', v_author,
              'device_id', v_dev, 'created_by', v_author, 'updated_by', v_author));
            perform pg_temp.qa_money('invoice_lines', jsonb_build_object('id', v_line, 'org_id', v_org,
              'invoice_id', v_inv, 'item_id', v_item, 'description', v_item_name, 'qty', 1,
              'list_price_minor', v_item_price, 'unit_price_minor', v_item_price, 'price_source', 'rule',
              'discount_minor', v_disc, 'discount_reason_code', v_reason, 'invoice_discount_share_minor', 0,
              'total_minor', v_total, 'doctor_id', per.doctor_id, 'sort', 1,
              'device_id', v_dev, 'created_by', v_author, 'updated_by', v_author));
            -- payments: none for a 0 total, half for every 6th, nothing yet for every 13th, else in full
            v_paid := case when v_total = 0 or v_inv_no % 13 = 0 then 0
                           when v_inv_no % 6 = 0 then v_total / 2 else v_total end;
            if v_paid > 0 then
              perform pg_temp.qa_act('qa-' || k || '-cashier');
              v_rcpt_no := v_rcpt_no + 1;
              perform pg_temp.qa_money('payments', jsonb_build_object('id', pg_temp.qa_id(k || ':pay:' || v_appt),
                'org_id', v_org, 'receipt_no', v_bcode || '-' || v_dev_code || '-R' || lpad(v_rcpt_no::text, 6, '0'),
                'group_id', pg_temp.qa_id(k || ':paygroup:' || v_appt), 'kind', 'payment',
                'contact_id', pg_temp.qa_id(k || ':patient:' || v_pat), 'branch_id', per.branch_id,
                'invoice_id', v_inv, 'appointment_id', v_appt,
                'payment_method_id', case when v_inv_no % 4 = 0 then v_card_method else v_cash_method end,
                'reference', case when v_inv_no % 4 = 0 then 'QA-' || lpad(v_inv_no::text, 4, '0') end,
                'amount_minor', v_paid, 'currency', 'EGP', 'received_by', v_cashier,
                'paid_at', v_at + interval '5 minutes',
                'cash_day_id', case when v_day = c_anchor and per.branch_id = (select branch_id from public.devices where id = (select id from public.devices where org_id = v_org and name = 'QA PC 1')) then v_cash_day end,
                'device_id', v_dev, 'created_by', v_cashier, 'updated_by', v_cashier));
            end if;
          end if;
        end loop;
      end loop;
    end loop;
  end loop;
  perform set_config('request.jwt.claims', '', true);
end
$part4$;

-- ---------------------------------------------------------------------------------------------------------------------
-- Part 5: counts (read-only).
-- ---------------------------------------------------------------------------------------------------------------------
select o.name,
  (select count(*) from public.members x where x.org_id = o.id) members,
  (select count(*) from public.contacts x where x.org_id = o.id) patients,
  (select count(*) from public.doctors x where x.org_id = o.id) doctors,
  (select count(*) from public.doctor_periods x where x.org_id = o.id) periods,
  (select count(*) from public.appointments x where x.org_id = o.id) appointments,
  (select count(*) from public.booking_conflicts x where x.org_id = o.id) conflicts,
  (select count(*) from public.queue_tickets x where x.org_id = o.id) tickets,
  (select count(*) from public.visits x where x.org_id = o.id) visits,
  (select count(*) from public.invoices x where x.org_id = o.id) invoices,
  (select count(*) from public.invoices x where x.org_id = o.id and x.total_minor = 0) invoices_100pct,
  (select count(*) from public.payments x where x.org_id = o.id) payments,
  (select count(*) from public.cash_days x where x.org_id = o.id) cash_days
from public.organizations o
where o.id in (select m.org_id from public.members m where m.sign_in_name in ('qa-a-owner', 'qa-b-owner'));
