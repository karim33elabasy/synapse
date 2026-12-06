-- Step 1: queue one password sign-in per QA account (pg_net -> Auth /token).
-- Passwords are read from Vault inside the database and never returned.
-- Uses the project's publishable key (public by design).
-- Returns only request ids (not secret). Run 02_collect.sql ~5 s later.
select a->>'email' as email, a->>'role' as role, a->>'clinic' as clinic,
  net.http_post(
    url := 'https://cusbnavrvygblecvqlcj.supabase.co/auth/v1/token?grant_type=password',
    headers := jsonb_build_object('apikey', 'sb_publishable_EIR0Ifbi9qHL25GDS991fA_XZiUoBGE', 'Content-Type', 'application/json'),
    body := jsonb_build_object('email', a->>'email', 'password', a->>'password')
  ) as req_id
from vault.decrypted_secrets s, jsonb_array_elements(s.decrypted_secret::jsonb) a
where s.name = 'qa_test_accounts'
order by a->>'email';
