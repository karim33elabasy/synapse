-- Step 9: does a role edit reach every member holding it? (owner decision 2). Real API via pg_net,
-- QA clinic A only. Run each numbered statement as its own call, a few seconds apart, and read the
-- responses with: select id, status_code, left(content, 200) from net._http_response where id in (...);
-- R0/R2/R4: the QA cashier asks the server has_permission(A, 'visits.record').
-- R1: the QA owner adds visits.record to the cashier role with save_role (the app's RPC).
-- R3: the QA owner restores the role's original permission list (revert).
-- R0, R2, R4:
select net.http_post('https://cusbnavrvygblecvqlcj.supabase.co/rest/v1/rpc/has_permission',
  jsonb_build_object('p_org_id', '30558b2c-9c1a-4308-acb6-f4214a8d04ed', 'p_key', 'visits.record'), '{}'::jsonb,
  jsonb_build_object('apikey', 'sb_publishable_EIR0Ifbi9qHL25GDS991fA_XZiUoBGE', 'Content-Type', 'application/json',
    'Authorization', 'Bearer ' || (select decrypted_secret::jsonb->'qa-a-cashier@staff.synapse.invalid'->>'access_token'
                                   from vault.decrypted_secrets where name = 'qa_sec_tokens'))) as req_id;
-- R1 (R3: same call with the original list, i.e. without 'visits.record'):
select net.http_post('https://cusbnavrvygblecvqlcj.supabase.co/rest/v1/rpc/save_role',
  jsonb_build_object('p_id', (select id from public.roles where org_id = '30558b2c-9c1a-4308-acb6-f4214a8d04ed' and key = 'cashier'),
    'p_name', 'cashier',
    'p_permissions', array['cash.manage','doctors.pay','patients.view','billing.collect','expenses.record','visits.record'],
    'p_limits', '{}'::jsonb), '{}'::jsonb,
  jsonb_build_object('apikey', 'sb_publishable_EIR0Ifbi9qHL25GDS991fA_XZiUoBGE', 'Content-Type', 'application/json',
    'Authorization', 'Bearer ' || (select decrypted_secret::jsonb->'qa-a-owner@staff.synapse.invalid'->>'access_token'
                                   from vault.decrypted_secrets where name = 'qa_sec_tokens'))) as req_id;
