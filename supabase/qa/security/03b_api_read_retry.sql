-- Step 3b: re-queue map entries whose response timed out or failed at the network level
-- (pg_net DNS hiccups). Re-run until 04's `codes` column shows no `none`/`T`.
with cfg as (select 'https://cusbnavrvygblecvqlcj.supabase.co/rest/v1/'::text base,
                    'sb_publishable_EIR0Ifbi9qHL25GDS991fA_XZiUoBGE'::text pk),
tok as (select k email, v->>'access_token' t from vault.decrypted_secrets s, jsonb_each(s.decrypted_secret::jsonb) x(k,v)
        where s.name='qa_sec_tokens'),
m as (select e, ord from vault.decrypted_secrets s, jsonb_array_elements(s.decrypted_secret::jsonb) with ordinality a(e, ord)
      where s.name='qa_sec_reqmap'),
n as (
  select m.ord, case when r.status_code is not null then m.e else jsonb_set(m.e, '{id}', to_jsonb(net.http_get(
      cfg.base || (m.e->>'t') || '?limit=0' ||
        case when m.e->>'k' = 'other' then '&' || case when m.e->>'t' <> 'organizations' then 'org_id' else 'id' end
          || '=eq.' || case when m.e->>'email' like 'qa-a-%' then 'e44bd8c0-858a-4a58-8091-d73c1adf33fc' else '30558b2c-9c1a-4308-acb6-f4214a8d04ed' end
        else '' end,
      headers := jsonb_build_object('apikey', cfg.pk, 'Authorization', 'Bearer ' || tok.t, 'Prefer', 'count=exact'),
      timeout_milliseconds := 30000))) end e,
    r.status_code is null as requeued
  from m cross join cfg left join net._http_response r on r.id = (m.e->>'id')::bigint
  join tok on tok.email = m.e->>'email')
select vault.update_secret((select id from vault.secrets where name='qa_sec_reqmap'), (select jsonb_agg(e order by ord) from n)::text),
       (select count(*) from n where requeued) as requeued;
