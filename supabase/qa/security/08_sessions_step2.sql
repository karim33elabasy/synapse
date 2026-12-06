-- Step 8b (run ~10 s after 8a): what still works.
--  doctor_refresh_after_logout   refresh with the refresh token used before /logout   (expect 4xx)
--  doctor_rest_after_logout      PostgREST with the access token used before /logout (JWT still valid until exp?)
--  asst_rest / asst_refresh / asst_user  the disabled+banned member's existing tokens
--  ps_doctor_a / ps_asst_b       PowerSync /sync/stream with the doctor (clinic A) and disabled assistant (B) tokens
do $$
declare
  base text := 'https://cusbnavrvygblecvqlcj.supabase.co';
  ps text := 'https://6af57b1cad4a50bf9ce248b6.powersync.journeyapps.com';
  pk text := 'sb_publishable_EIR0Ifbi9qHL25GDS991fA_XZiUoBGE';
  t jsonb; m jsonb; d jsonb; a jsonb; sid uuid;
begin
  select decrypted_secret::jsonb into t from vault.decrypted_secrets where name = 'qa_sec_tokens';
  select s.id, decrypted_secret::jsonb into sid, m from vault.decrypted_secrets s where name = 'qa_sec_reqmap2';
  d := t->'qa-b-doctor@staff.synapse.invalid'; a := t->'qa-b-assistant@staff.synapse.invalid';
  m := m || jsonb_build_object(
    'doctor_refresh_after_logout', net.http_post(base || '/auth/v1/token?grant_type=refresh_token',
        jsonb_build_object('refresh_token', d->>'refresh_token'), '{}'::jsonb, jsonb_build_object('apikey', pk, 'Content-Type', 'application/json')),
    'doctor_rest_after_logout', net.http_get(base || '/rest/v1/contacts?limit=0', '{}'::jsonb,
        jsonb_build_object('apikey', pk, 'Authorization', 'Bearer ' || (d->>'access_token'), 'Prefer', 'count=exact')),
    'asst_rest', net.http_get(base || '/rest/v1/contacts?limit=0', '{}'::jsonb,
        jsonb_build_object('apikey', pk, 'Authorization', 'Bearer ' || (a->>'access_token'), 'Prefer', 'count=exact')),
    'asst_refresh', net.http_post(base || '/auth/v1/token?grant_type=refresh_token',
        jsonb_build_object('refresh_token', a->>'refresh_token'), '{}'::jsonb, jsonb_build_object('apikey', pk, 'Content-Type', 'application/json')),
    'asst_user', net.http_get(base || '/auth/v1/user', '{}'::jsonb,
        jsonb_build_object('apikey', pk, 'Authorization', 'Bearer ' || (a->>'access_token'))),
    'ps_doctor_a', net.http_post(ps || '/sync/stream', jsonb_build_object('raw_data', true, 'include_checksum', false), '{}'::jsonb,
        jsonb_build_object('Authorization', 'Token ' || (t->'qa-a-doctor@staff.synapse.invalid'->>'access_token'), 'Content-Type', 'application/json'), 15000),
    'ps_asst_b', net.http_post(ps || '/sync/stream', jsonb_build_object('raw_data', true, 'include_checksum', false), '{}'::jsonb,
        jsonb_build_object('Authorization', 'Token ' || (a->>'access_token'), 'Content-Type', 'application/json'), 15000),
    'at2', now());
  perform vault.update_secret(sid, m::text);
end $$;
select decrypted_secret from vault.decrypted_secrets where name = 'qa_sec_reqmap2';
