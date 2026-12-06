-- Step 3: real PostgREST read sweep. For each QA account (token from Vault `qa_sec_tokens`)
-- and every public table/view: GET ?limit=0 with count=exact (total visible rows) and, when the
-- relation has org_id, GET ?org_id=eq.<the OTHER QA clinic> (explicit cross-tenant filter).
-- The request map (id -> account, table, kind; no secrets) is stored in Vault `qa_sec_reqmap`.
do $$
declare
  base text := 'https://cusbnavrvygblecvqlcj.supabase.co/rest/v1/';
  pk   text := 'sb_publishable_EIR0Ifbi9qHL25GDS991fA_XZiUoBGE';
  qa_a uuid := '30558b2c-9c1a-4308-acb6-f4214a8d04ed';
  qa_b uuid := 'e44bd8c0-858a-4a58-8091-d73c1adf33fc';
  m jsonb := '[]'; t record; a record; other uuid; hdr jsonb; rid bigint; sid uuid;
begin
  for a in select k as email, v->>'access_token' as tok
           from vault.decrypted_secrets s, jsonb_each(s.decrypted_secret::jsonb) e(k,v)
           where s.name = 'qa_sec_tokens' loop
    other := case when a.email like 'qa-a-%' then qa_b else qa_a end;
    hdr := jsonb_build_object('apikey', pk, 'Authorization', 'Bearer ' || a.tok, 'Prefer', 'count=exact');
    for t in select c.relname,
                    exists(select 1 from pg_attribute x where x.attrelid=c.oid and x.attname='org_id' and not x.attisdropped) has_org
             from pg_class c join pg_namespace n on n.oid=c.relnamespace
             where n.nspname='public' and c.relkind in ('r','p','v','m') order by 1 loop
      rid := net.http_get(base || t.relname || '?limit=0', headers := hdr, timeout_milliseconds := 20000);
      m := m || jsonb_build_object('id', rid, 'email', a.email, 't', t.relname, 'k', 'all');
      if t.has_org or t.relname = 'organizations' then
        rid := net.http_get(base || t.relname || '?limit=0&' || case when t.has_org then 'org_id' else 'id' end || '=eq.' || other,
                            headers := hdr, timeout_milliseconds := 20000);
        m := m || jsonb_build_object('id', rid, 'email', a.email, 't', t.relname, 'k', 'other');
      end if;
    end loop;
  end loop;
  select s.id into sid from vault.secrets s where s.name = 'qa_sec_reqmap';
  if sid is null then perform vault.create_secret(m::text, 'qa_sec_reqmap', 'QA security suite request map (no secrets)');
  else perform vault.update_secret(sid, m::text); end if;
end $$;
select count(*) as queued from vault.decrypted_secrets s, jsonb_array_elements(s.decrypted_secret::jsonb) where s.name='qa_sec_reqmap';
