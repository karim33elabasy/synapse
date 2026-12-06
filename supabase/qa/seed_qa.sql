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
