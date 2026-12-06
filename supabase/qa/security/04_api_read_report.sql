-- Step 4: report of the read sweep queued by 03. One row per table:
--  own_a/own_b = rows of QA clinic A/B in the table (as postgres, ground truth),
--  per role (clinic A account; clinic B shown only where it differs): rows the API returned,
--  x_tenant = max rows returned with an explicit org_id filter for the OTHER QA clinic (must be 0),
--  outside_own = accounts that saw more rows than their clinic owns (must be none, except global tables).
create temp table if not exists _sweep as
with m as (
  select (e->>'id')::bigint id, e->>'email' email, e->>'t' t, e->>'k' k
  from vault.decrypted_secrets s, jsonb_array_elements(s.decrypted_secret::jsonb) e where s.name = 'qa_sec_reqmap')
select m.*, r.status_code, r.timed_out,
  nullif(split_part(coalesce(r.headers->>'Content-Range', r.headers->>'content-range'), '/', 2), '*')::bigint as n
from m left join net._http_response r on r.id = m.id;

create temp table if not exists _own (t text, a bigint, b bigint);
do $$ declare t record; ca bigint; cb bigint; begin
  for t in select c.relname from pg_class c join pg_namespace n on n.oid=c.relnamespace
           where n.nspname='public' and c.relkind in ('r','p','v','m')
             and exists(select 1 from pg_attribute x where x.attrelid=c.oid and x.attname='org_id' and not x.attisdropped) loop
    execute format('select count(*) filter (where org_id=%L), count(*) filter (where org_id=%L) from public.%I',
      '30558b2c-9c1a-4308-acb6-f4214a8d04ed', 'e44bd8c0-858a-4a58-8091-d73c1adf33fc', t.relname) into ca, cb;
    insert into _own values (t.relname, ca, cb);
  end loop; end $$;

select s.t, o.a own_a, o.b own_b,
  max(s.n) filter (where s.k='all' and s.email like 'qa-a-owner%') a_owner,
  max(s.n) filter (where s.k='all' and s.email like 'qa-a-manager%') a_mgr,
  max(s.n) filter (where s.k='all' and s.email like 'qa-a-reception%') a_rec,
  max(s.n) filter (where s.k='all' and s.email like 'qa-a-accountant%') a_acc,
  max(s.n) filter (where s.k='all' and s.email like 'qa-a-cashier%') a_cash,
  max(s.n) filter (where s.k='all' and s.email like 'qa-a-doctor%') a_doc,
  max(s.n) filter (where s.k='all' and s.email like 'qa-a-assistant%') a_asst,
  max(s.n) filter (where s.k='other') x_tenant,
  string_agg(distinct split_part(s.email,'@',1), ',') filter (where s.k='all' and o.t is not null and s.n > case when s.email like 'qa-a-%' then o.a else o.b end) outside_own,
  string_agg(distinct coalesce(s.status_code::text,'none') || case when s.timed_out then 'T' else '' end, ',') codes
from _sweep s left join _own o on o.t = s.t
group by s.t, o.a, o.b order by s.t;
