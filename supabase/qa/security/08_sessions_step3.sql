-- Step 8c: re-enable qa-b-assistant through the app's own path (staff-admin set_active=true as qa-b-owner).
select net.http_post('https://cusbnavrvygblecvqlcj.supabase.co/functions/v1/staff-admin',
  jsonb_build_object('action', 'set_active', 'org_id', 'e44bd8c0-858a-4a58-8091-d73c1adf33fc',
    'member_id', (select id from public.members where org_id = 'e44bd8c0-858a-4a58-8091-d73c1adf33fc' and sign_in_name = 'qa-b-assistant'),
    'is_active', true), '{}'::jsonb,
  jsonb_build_object('apikey', 'sb_publishable_EIR0Ifbi9qHL25GDS991fA_XZiUoBGE', 'Content-Type', 'application/json',
    'Authorization', 'Bearer ' || (select decrypted_secret::jsonb->'qa-b-owner@staff.synapse.invalid'->>'access_token'
                                   from vault.decrypted_secrets where name = 'qa_sec_tokens'))) as req_id;
-- then: select is_active from public.members where sign_in_name = 'qa-b-assistant';
--       select banned_until from auth.users where email = 'qa-b-assistant@staff.synapse.invalid';
