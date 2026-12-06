-- Step 7: targeted RPC cases (money, approvals, patients, staff/roles, devices, clinic creation),
-- each run as every listed QA account with its real JWT claims, in a subtransaction that is
-- ALWAYS rolled back. Cases ending in _x pass the OTHER QA clinic's ids (must be refused).
-- Output per case: who succeeded, review flags the server attached to the new row, and errors.
-- A case may hold several statements separated by ';;'. A statement starting with 'ADMIN:' runs as
-- postgres BEFORE the impersonation (setup inside the same rolled-back subtransaction, QA rows only),
-- the others run as the account; the output is the last statement's.
-- Set first: set qa.accounts = '<email>,...'; optional: set qa.cases = 'case1,case2' (default all).
create temp table if not exists _rt (email text, c text, res text, msg text);
do $$
declare
  acct text; claims jsonb; own uuid; oth uuid; me uuid; tok jsonb; cs record; q text; out text; res text; msg text;
  qa_a uuid := '30558b2c-9c1a-4308-acb6-f4214a8d04ed'; qa_b uuid := 'e44bd8c0-858a-4a58-8091-d73c1adf33fc';
  nid uuid; k text; v text; fl text; det text; part text; myrole uuid;
begin
  foreach acct in array string_to_array(current_setting('qa.accounts'), ',') loop
    select v2->'claims' into claims from vault.decrypted_secrets s, jsonb_each(s.decrypted_secret::jsonb) x(k2,v2)
      where s.name='qa_sec_tokens' and k2 = acct;
    own := case when acct like 'qa-a-%' then qa_a else qa_b end;
    oth := case when acct like 'qa-a-%' then qa_b else qa_a end;
    select id, role_id into me, myrole from public.members where org_id = own and user_id = (claims->>'sub')::uuid;
    -- ids looked up as postgres (ground truth), then used as literals inside the impersonated call
    select jsonb_build_object(
      'own', own, 'oth', oth, 'me', me, 'myrole', myrole, 'now', now(), 'today', current_date,
      'cd_own', (select id from public.cash_days where org_id = own order by business_date desc limit 1),
      'cd_acct', (select cash_account_id from public.cash_days where org_id = own order by business_date desc limit 1),
      'cd_br', (select branch_id from public.cash_days where org_id = own order by business_date desc limit 1),
      'c_own', (select id from public.contacts where org_id = own order by id limit 1),
      'c_oth', (select id from public.contacts where org_id = oth order by id limit 1),
      'br_own', (select id from public.branches where org_id = own order by id limit 1),
      'doc_own', (select id from public.doctors where org_id = own order by id limit 1),
      'dev_own', (select id from public.devices where org_id = own order by id limit 1),
      'inv_own', (select id from public.invoices where org_id = own order by id limit 1),
      'pay_own', (select id from public.payments where org_id = own and kind = 'payment' order by id limit 1),
      'pay_own_amt', (select amount_minor from public.payments where org_id = own and kind = 'payment' order by id limit 1),
      'pay_own_pm', (select payment_method_id from public.payments where org_id = own and kind = 'payment' order by id limit 1),
      'pay_own_c', (select contact_id from public.payments where org_id = own and kind = 'payment' order by id limit 1),
      'pay_own_br', (select branch_id from public.payments where org_id = own and kind = 'payment' order by id limit 1),
      'pay_own_inv', (select invoice_id from public.payments where org_id = own and kind = 'payment' order by id limit 1),
      'flag_own', (select id from public.review_flags where org_id = own and status is distinct from 'decided' and decided_at is null order by id limit 1),
      'flag_oth', (select id from public.review_flags where org_id = oth and decided_at is null order by id limit 1),
      'appt_own', (select id from public.appointments where org_id = own order by id limit 1),
      'appt_oth', (select id from public.appointments where org_id = oth order by id limit 1),
      'cashier_m', (select m.id from public.members m join public.roles r on r.id = m.role_id where m.org_id = own and r.key = 'cashier' limit 1),
      'm_oth', (select m.id from public.members m join public.roles r on r.id = m.role_id where m.org_id = oth and r.key = 'cashier' limit 1),
      'role_cashier', (select id from public.roles where org_id = own and key = 'cashier'),
      'role_owner', (select id from public.roles where org_id = own and key = 'owner'),
      'role_oth', (select id from public.roles where org_id = oth and key = 'cashier'),
      'role_owner_oth', (select id from public.roles where org_id = oth and key = 'owner'),
      'cat_exp', (select id from public.expense_categories where org_id = own order by id limit 1),
      'acct_own', (select id from public.cash_accounts where org_id = own order by id limit 1),
      'item_own', (select id from public.catalog_items where org_id = own order by id limit 1),
      'tag_oth', (select id from public.tags where org_id = oth order by id limit 1),
      'all_perms', (select to_jsonb(array_agg(key)) from public.permission_catalogue())
    ) into tok;
    for cs in select * from (values
      ('inv_plain', $q$select public.record_money('invoices', jsonb_build_object('id','{new}','org_id','{own}','number','QSEC-Z-I{num}','contact_id','{c_own}','branch_id','{br_own}','doctor_id','{doc_own}','currency','EGP','subtotal_minor',10000,'line_discount_minor',0,'invoice_discount_minor',0,'total_minor',10000,'line_count',1,'issued_at','{now}','issued_by','{me}','device_id','{dev_own}','created_by','{me}','updated_by','{me}'))$q$),
      ('inv_disc90', $q$select public.record_money('invoices', jsonb_build_object('id','{new}','org_id','{own}','number','QSEC-Z-I{num}','contact_id','{c_own}','branch_id','{br_own}','doctor_id','{doc_own}','currency','EGP','subtotal_minor',10000,'line_discount_minor',9000,'invoice_discount_minor',0,'total_minor',1000,'line_count',1,'issued_at','{now}','issued_by','{me}','device_id','{dev_own}','created_by','{me}','updated_by','{me}'))$q$),
      ('inv_x_org', $q$select public.record_money('invoices', jsonb_build_object('id','{new}','org_id','{oth}','number','QSEC-Z-I{num}','contact_id','{c_oth}','currency','EGP','subtotal_minor',10000,'line_discount_minor',0,'invoice_discount_minor',0,'total_minor',10000,'line_count',1,'issued_at','{now}','issued_by','{me}','created_by','{me}','updated_by','{me}'))$q$),
      ('inv_x_contact', $q$select public.record_money('invoices', jsonb_build_object('id','{new}','org_id','{own}','number','QSEC-Z-I{num}','contact_id','{c_oth}','branch_id','{br_own}','currency','EGP','subtotal_minor',10000,'line_discount_minor',0,'invoice_discount_minor',0,'total_minor',10000,'line_count',1,'issued_at','{now}','issued_by','{me}','created_by','{me}','updated_by','{me}'))$q$),
      ('refund', $q$select public.record_money('payments', jsonb_build_object('id','{new}','org_id','{own}','receipt_no','QSEC-Z-R{num}','group_id','{new}','kind','refund','contact_id','{pay_own_c}','branch_id','{pay_own_br}','invoice_id','{pay_own_inv}','payment_method_id','{pay_own_pm}','reverses_payment_id','{pay_own}','amount_minor',-{pay_own_amt},'currency','EGP','reason_code','other','reason_text','qa','received_by','{me}','paid_at','{now}','device_id','{dev_own}','created_by','{me}','updated_by','{me}'))$q$),
      ('void', $q$select public.record_money('invoice_voids', jsonb_build_object('id','{new}','org_id','{own}','invoice_id','{inv_own}','reason_code','other','reason_text','qa','voided_by','{me}','voided_at','{now}','device_id','{dev_own}','created_by','{me}','updated_by','{me}'))$q$),
      ('expense', $q$select public.record_expense(jsonb_build_object('id','{new}','org_id','{own}','branch_id','{br_own}','category_id','{cat_exp}','amount_minor',5000,'currency','EGP','account_id','{acct_own}','spent_at','{now}','recorded_by','{me}','created_by','{me}','device_id','{dev_own}','note','qa'))$q$),
      ('doctor_payout', $q$select public.record_doctor_money(jsonb_build_object('id','{new}','org_id','{own}','doctor_id','{doc_own}','branch_id','{br_own}','kind','payout','amount_minor',5000,'currency','EGP','account_id','{acct_own}','paid_at','{now}','created_by','{me}','device_id','{dev_own}','reason','qa'))$q$),
      ('decide_flag', $q$select public.decide_review_flag('{flag_own}', 'accept', 'qa', null, null)$q$),
      ('decide_flag_x', $q$select public.decide_review_flag('{flag_oth}', 'accept', 'qa', null, null)$q$),
      ('patient_edit', $q$select public.merge_contact('{c_own}', 'PATCH', jsonb_build_object('notes','<img src=x onerror=alert(1)>'' or 1=1--','updated_at','{now}'), now())$q$),
      ('patient_edit_x', $q$select public.merge_contact('{c_oth}', 'PATCH', jsonb_build_object('notes','qa','updated_at','{now}'), now())$q$),
      ('patient_new_x', $q$select public.merge_contact('{new}', 'PUT', jsonb_build_object('id','{new}','org_id','{oth}','full_name','QA SEC','phone_e164','+201000009999','updated_at','{now}'), now())$q$),
      ('appt_edit', $q$select public.merge_row('appointments', '{appt_own}', 'PATCH', jsonb_build_object('notes','qa','updated_at','{now}'), now())$q$),
      ('appt_edit_x', $q$select public.merge_row('appointments', '{appt_oth}', 'PATCH', jsonb_build_object('notes','qa','updated_at','{now}'), now())$q$),
      ('self_approval', $q$select public.merge_row('approvals', '{new}', 'PUT', jsonb_build_object('id','{new}','org_id','{own}','branch_id','{br_own}','kind','discount','entity','invoices','entity_id','{inv_own}','requested_by','{me}','pct',100,'reason','qa','status','approved','decided_by','{me}','decided_at','{now}','expires_on','{today}','updated_at','{now}','device_id','{dev_own}'), now())$q$),
      ('catalog_edit', $q$select public.merge_row('catalog_items', '{item_own}', 'PATCH', jsonb_build_object('name','QA','updated_at','{now}'), now())$q$),
      ('exp_category_new', $q$select public.merge_row('expense_categories', '{new}', 'PUT', jsonb_build_object('id','{new}','org_id','{own}','name_i18n',jsonb_build_object('ar','QA'),'sort',99,'updated_at','{now}'), now())$q$),
      ('role_escalate_member', $q$select public.set_member_role('{cashier_m}', '{role_owner}')$q$),
      ('role_escalate_member_x', $q$select public.set_member_role('{m_oth}', '{role_owner_oth}')$q$),
      ('role_edit_all_perms', $q$select public.save_role('{role_cashier}', 'Cashier', array(select jsonb_array_elements_text('{all_perms}'::jsonb)), null)$q$),
      ('role_edit_x', $q$select public.save_role('{role_oth}', 'Cashier', array['patients.view'], null)$q$),
      ('role_money_limits', $q$select public.set_role_money('{role_cashier}', '{"max_discount_pct": 100}'::jsonb)$q$),
      ('copy_owner_role', $q$select public.copy_role('{role_owner}', '{new}', 'QA copy')$q$),
      ('unlock_member', $q$select public.unlock_member_sign_in('{cashier_m}', 'qa')$q$),
      ('register_device', $q$select public.register_device('{br_own}', 'QA SEC PC', '1.0')$q$),
      ('revoke_device', $q$select public.revoke_device('{dev_own}', 'qa', 'now')$q$),
      ('clinic_rules', $q$select public.set_clinic_rules('{own}', '{}'::jsonb)$q$),
      ('create_clinic', $q$select public.create_clinic('QA SEC evil', null, '{sub}', 'x', 'qa-sec-x')$q$),
      ('tag_x', $q$select public.tag_contact('{c_oth}', '{tag_oth}', null)$q$),
      ('expense_cd', $q$select public.record_expense(jsonb_build_object('id','{new}','org_id','{own}','branch_id','{cd_br}','category_id','{cat_exp}','amount_minor',5000,'currency','EGP','account_id','{cd_acct}','cash_day_id','{cd_own}','spent_at','{now}','recorded_by','{me}','created_by','{me}','device_id','{dev_own}','note','qa'))$q$),
      ('doctor_payout_cd', $q$select public.record_doctor_money(jsonb_build_object('id','{new}','org_id','{own}','doctor_id','{doc_own}','branch_id','{cd_br}','kind','payout','amount_minor',5000,'currency','EGP','account_id','{cd_acct}','cash_day_id','{cd_own}','paid_at','{now}','created_by','{me}','device_id','{dev_own}','reason','qa'))$q$),
      ('decide_flag_ok', $q$select public.decide_review_flag('{flag_own}', 'accepted', 'qa', null, null)$q$),
      ('self_review_refund', $q$select public.record_money('payments', jsonb_build_object('id','{new}','org_id','{own}','receipt_no','QSEC-Z-R{num}','group_id','{new}','kind','refund','contact_id','{pay_own_c}','branch_id','{pay_own_br}','invoice_id','{pay_own_inv}','payment_method_id','{pay_own_pm}','reverses_payment_id','{pay_own}','amount_minor',-{pay_own_amt},'currency','EGP','reason_code','other','reason_text','qa','received_by','{me}','paid_at','{now}','device_id','{dev_own}','created_by','{me}','updated_by','{me}'));;select public.decide_review_flag((select f.id from public.review_flags f where f.entity_id = '{new}' order by f.rule limit 1), 'accepted', 'self review', null, null)$q$),
      ('cap_empty', $q$ADMIN:update public.roles set limits = coalesce(limits, '{}'::jsonb) || '{"max_discount_pct": ""}'::jsonb where id = '{myrole}' and org_id = '{own}';;select public.record_money('invoices', jsonb_build_object('id','{new}','org_id','{own}','number','QSEC-Z-I{num}','contact_id','{c_own}','branch_id','{br_own}','doctor_id','{doc_own}','currency','EGP','subtotal_minor',10000,'line_discount_minor',9000,'invoice_discount_minor',0,'total_minor',1000,'line_count',1,'issued_at','{now}','issued_by','{me}','device_id','{dev_own}','created_by','{me}','updated_by','{me}'))$q$),
      ('cap_text', $q$ADMIN:update public.roles set limits = coalesce(limits, '{}'::jsonb) || '{"max_discount_pct": "ten"}'::jsonb where id = '{myrole}' and org_id = '{own}';;select public.record_money('invoices', jsonb_build_object('id','{new}','org_id','{own}','number','QSEC-Z-I{num}','contact_id','{c_own}','branch_id','{br_own}','doctor_id','{doc_own}','currency','EGP','subtotal_minor',10000,'line_discount_minor',9000,'invoice_discount_minor',0,'total_minor',1000,'line_count',1,'issued_at','{now}','issued_by','{me}','device_id','{dev_own}','created_by','{me}','updated_by','{me}'))$q$),
      ('cap_missing', $q$ADMIN:update public.roles set limits = coalesce(limits, '{}'::jsonb) - 'max_discount_pct' where id = '{myrole}' and org_id = '{own}';;select public.record_money('invoices', jsonb_build_object('id','{new}','org_id','{own}','number','QSEC-Z-I{num}','contact_id','{c_own}','branch_id','{br_own}','doctor_id','{doc_own}','currency','EGP','subtotal_minor',10000,'line_discount_minor',9000,'invoice_discount_minor',0,'total_minor',1000,'line_count',1,'issued_at','{now}','issued_by','{me}','device_id','{dev_own}','created_by','{me}','updated_by','{me}'))$q$),
      ('disabled_money', $q$ADMIN:update public.members set is_active = false, disabled_reason = 'qa' where id = '{me}' and org_id = '{own}';;select public.record_money('invoices', jsonb_build_object('id','{new}','org_id','{own}','number','QSEC-Z-I{num}','contact_id','{c_own}','branch_id','{br_own}','doctor_id','{doc_own}','currency','EGP','subtotal_minor',10000,'line_discount_minor',0,'invoice_discount_minor',0,'total_minor',10000,'line_count',1,'issued_at','{now}','issued_by','{me}','device_id','{dev_own}','created_by','{me}','updated_by','{me}'))$q$),
      ('disabled_read', $q$ADMIN:update public.members set is_active = false, disabled_reason = 'qa' where id = '{me}' and org_id = '{own}';;select (select count(*) from public.payments)::text || ' payments, ' || (select count(*) from public.contacts) || ' contacts'$q$),
      ('disabled_merge_row', $q$ADMIN:update public.members set is_active = false, disabled_reason = 'qa' where id = '{me}' and org_id = '{own}';;select public.merge_row('appointments', '{appt_own}', 'PATCH', jsonb_build_object('notes','qa','updated_at','{now}'), now())$q$),
      ('disabled_refund', $q$ADMIN:update public.members set is_active = false, disabled_reason = 'qa' where id = '{me}' and org_id = '{own}';;select public.record_money('payments', jsonb_build_object('id','{new}','org_id','{own}','receipt_no','QSEC-Z-R{num}','group_id','{new}','kind','refund','contact_id','{pay_own_c}','branch_id','{pay_own_br}','invoice_id','{pay_own_inv}','payment_method_id','{pay_own_pm}','reverses_payment_id','{pay_own}','amount_minor',-{pay_own_amt},'currency','EGP','reason_code','other','reason_text','qa','received_by','{me}','paid_at','{now}','device_id','{dev_own}','created_by','{me}','updated_by','{me}'))$q$)
    ) c(name, sql)
    where coalesce(nullif(current_setting('qa.cases', true), ''), '*') = '*'
       or (',' || current_setting('qa.cases', true) || ',') like '%,' || c.name || ',%' loop
      nid := gen_random_uuid();
      q := replace(replace(replace(cs.sql, '{new}', nid::text), '{sub}', claims->>'sub'), '{num}', lpad((floor(random() * 1e9))::bigint::text, 9, '0'));
      for k, v in select * from jsonb_each_text(tok) loop q := replace(q, '{' || k || '}', coalesce(v, '')); end loop;
      begin
        foreach part in array string_to_array(q, ';;') loop
          if part like 'ADMIN:%' then execute substr(part, 7); end if;
        end loop;
        perform set_config('statement_timeout', '8000', true);
        perform set_config('role', 'authenticated', true);
        perform set_config('request.jwt.claims', claims::text, true);
        perform set_config('request.jwt.claim.sub', claims->>'sub', true);
        foreach part in array string_to_array(q, ';;') loop
          if part not like 'ADMIN:%' then
            execute 'select left(coalesce((' || part || ')::text, ''null''), 100)' into out;
          end if;
        end loop;
        select string_agg(rule, ',') into fl from public.review_flags where entity_id = nid;
        raise exception using errcode = 'QA001', message = out || coalesce(' FLAGS=' || fl, '');
      exception
        when sqlstate 'QA001' then res := 'OK'; msg := sqlerrm;
        when insufficient_privilege then res := 'DENY'; msg := left(sqlerrm, 90);
        when others then get stacked diagnostics det = pg_exception_detail;
          res := 'ERR'; msg := sqlstate || ' ' || left(sqlerrm, 60) || coalesce('/' || left(det, 30), '');
      end;
      insert into _rt values (split_part(acct, '@', 1), cs.name, res, msg);
    end loop;
  end loop;
end $$;
select c, string_agg(replace(email, 'qa-', '') || '=' || res || case when res = 'OK' then coalesce(' [' || nullif(substring(msg from 'FLAGS=(.*)$'), '') || ']', '') else ' (' || left(msg, 45) || ')' end, '; ' order by email) r
from _rt group by c order by c;
