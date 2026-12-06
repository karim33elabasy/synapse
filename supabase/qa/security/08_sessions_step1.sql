-- Step 8a (sessions): real Auth/Edge calls through pg_net with QA clinic B accounts.
--  logout   : qa-b-doctor   POST /auth/v1/logout (global)        -> then 08b checks refresh + old access token
--  refresh  : qa-b-reception refresh_token grant (an app "sign-out from this PC" never calls /logout)
--  disable  : qa-b-owner -> Edge Function staff-admin set_active=false on qa-b-assistant (the app's own path)
-- Re-enable with 08_sessions_step3.sql. Request ids are stored in Vault `qa_sec_reqmap2`.
do $$
declare
  base text := 'https://cusbnavrvygblecvqlcj.supabase.co';
  pk text := 'sb_publishable_EIR0Ifbi9qHL25GDS991fA_XZiUoBGE';
  t jsonb; m jsonb := '{}'; sid uuid; asst uuid;
  qa_b uuid := 'e44bd8c0-858a-4a58-8091-d73c1adf33fc';
begin
  select decrypted_secret::jsonb into t from vault.decrypted_secrets where name = 'qa_sec_tokens';
  select id into asst from public.members where org_id = qa_b and sign_in_name = 'qa-b-assistant';
  m := m || jsonb_build_object('logout_doctor', net.http_post(base || '/auth/v1/logout?scope=global', '{}'::jsonb, '{}'::jsonb,
          jsonb_build_object('apikey', pk, 'Authorization', 'Bearer ' || (t->'qa-b-doctor@staff.synapse.invalid'->>'access_token'), 'Content-Type', 'application/json')));
  m := m || jsonb_build_object('refresh_reception', net.http_post(base || '/auth/v1/token?grant_type=refresh_token',
          jsonb_build_object('refresh_token', t->'qa-b-reception@staff.synapse.invalid'->>'refresh_token'), '{}'::jsonb,
          jsonb_build_object('apikey', pk, 'Content-Type', 'application/json')));
  m := m || jsonb_build_object('disable_assistant', net.http_post(base || '/functions/v1/staff-admin',
          jsonb_build_object('action', 'set_active', 'org_id', qa_b, 'member_id', asst, 'is_active', false, 'reason', 'QA phase 3 session test'), '{}'::jsonb,
          jsonb_build_object('apikey', pk, 'Authorization', 'Bearer ' || (t->'qa-b-owner@staff.synapse.invalid'->>'access_token'), 'Content-Type', 'application/json')));
  m := m || jsonb_build_object('at', now());
  select s.id into sid from vault.secrets s where s.name = 'qa_sec_reqmap2';
  if sid is null then perform vault.create_secret(m::text, 'qa_sec_reqmap2', 'QA security suite session test ids (no secrets)');
  else perform vault.update_secret(sid, m::text); end if;
end $$;
select decrypted_secret from vault.decrypted_secrets where name = 'qa_sec_reqmap2';
