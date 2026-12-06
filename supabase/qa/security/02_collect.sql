-- Step 2 (run ~5 s after 01_signin.sql): copy the newest QA sign-in responses
-- (last 15 min) into Vault secret `qa_sec_tokens` as
-- {email: {access_token, refresh_token, sub, claims}} and print only counts.
-- Tokens never leave the database. Fake accounts only; tokens expire with the JWT expiry.
do $$
declare v jsonb := '{}'; r record; sid uuid;
begin
  for r in
    select distinct on (c->'user'->>'email') c
    from (select x.id, x.content::jsonb c from net._http_response x
          where x.created > now() - interval '15 minutes' and x.status_code = 200
            and x.content like '%"access_token"%' and x.content like '%qa-%@staff.synapse.invalid%') q
    order by c->'user'->>'email', id desc
  loop
    v := v || jsonb_build_object(r.c->'user'->>'email', jsonb_build_object(
      'access_token', r.c->>'access_token', 'refresh_token', r.c->>'refresh_token',
      'sub', r.c->'user'->>'id', 'expires_in', r.c->'expires_in',
      'claims', convert_from(decode(translate(rpad(split_part(r.c->>'access_token','.',2),
          (length(split_part(r.c->>'access_token','.',2))+3)/4*4,'='),'-_','+/'),'base64'),'utf8')::jsonb));
  end loop;
  select s.id into sid from vault.secrets s where s.name = 'qa_sec_tokens';
  if sid is null then perform vault.create_secret(v::text, 'qa_sec_tokens', 'QA security suite run tokens (fake accounts)');
  else perform vault.update_secret(sid, v::text); end if;
end $$;
select k as email, (t->>'expires_in') as expires_in,
       (t->'claims'->>'exp')::bigint - (t->'claims'->>'iat')::bigint as jwt_lifetime_s,
       (t->'claims' ? 'session_id') as has_session_id
from vault.decrypted_secrets s, jsonb_each(s.decrypted_secret::jsonb) e(k,t)
where s.name='qa_sec_tokens' order by 1;
