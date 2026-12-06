-- Step 6: generic RPC probe. Calls every function `authenticated` may execute that takes a
-- clinic id (p_org / p_org_id / p_org_ids) or a clinic-scoped entity id (p_contact, p_member, p_role,
-- p_device[_id], p_branch[_id], p_doctor, p_conversation, p_appointment, p_tag, p_flow, p_rule,
-- p_site, p_rule, p_task, p_run, p_version, p_preset, p_call, p_lead, p_patient, p_id where mappable),
-- as each listed QA account (real JWT claims, role authenticated), passing:
--   mode 'x'   = the OTHER QA clinic's ids  (must never succeed with data)
--   mode 'own' = the account's own clinic ids (role matrix: who may call what)
-- All other arguments are NULL. Every call runs in a subtransaction that is rolled back.
-- Set: set qa.accounts = '<email>[,<email>]'; set qa.mode = 'x' | 'own';
create temp table if not exists _rp (email text, fn text, res text, msg text);
do $$
declare
  acct text; claims jsonb; f record; args text; i int; nm text; ty text; tbl text; idv uuid; res text; msg text; out text;
  qa_a uuid := '30558b2c-9c1a-4308-acb6-f4214a8d04ed'; qa_b uuid := 'e44bd8c0-858a-4a58-8091-d73c1adf33fc';
  tgt uuid; ids jsonb := '{}';
  map jsonb := '{"p_contact":"contacts","p_patient":"contacts","p_member":"members","p_role":"roles","p_source":"roles",
    "p_replacement":"roles","p_device":"devices","p_device_id":"devices","p_branch":"branches","p_branch_id":"branches",
    "p_doctor":"doctors","p_conversation":"conversations","p_appointment":"appointments","p_tag":"tags","p_flow":"flows",
    "p_rule":"rules","p_site":"sites","p_run":"flow_runs","p_version":"flow_versions","p_call":"ai_calls",
    "p_lead":"opportunities","p_task":"flow_tasks","p_department":"departments","p_page":"site_pages"}';
  t text;
begin
  foreach acct in array string_to_array(current_setting('qa.accounts'), ',') loop
    select v->'claims' into claims from vault.decrypted_secrets s, jsonb_each(s.decrypted_secret::jsonb) x(k,v)
      where s.name='qa_sec_tokens' and k = acct;
    tgt := case when (acct like 'qa-a-%') = (current_setting('qa.mode') = 'own') then qa_a else qa_b end;
    ids := jsonb_build_object('org', tgt);
    for t in select distinct value from jsonb_each_text(map) loop
      begin
        execute format('select id from public.%I where org_id = $1 order by id limit 1', t) into idv using tgt;
      exception when others then idv := null; end;
      ids := ids || jsonb_build_object(t, idv);
    end loop;
    for f in select p.oid, p.proname, p.pronargs,
                    array(select a.n from unnest(p.proargnames, coalesce(p.proargmodes, array_fill('i'::"char", array[cardinality(p.proargnames)])))
                          with ordinality a(n, m, o) where a.m in ('i','b','v') order by a.o) as proargnames,
                    array(select format_type(u.ty, null) from unnest(p.proargtypes::oid[]) with ordinality u(ty, o) order by u.o) as types
             from pg_proc p join pg_namespace n on n.oid=p.pronamespace
             where n.nspname='public' and has_function_privilege('authenticated', p.oid, 'execute')
               and not has_function_privilege('anon', p.oid, 'execute')
               and p.prorettype <> 'trigger'::regtype and p.prokind = 'f'
               and p.proname not in ('has_permission','member_has','_session_ok','my_org_ids')
               and p.proargnames && (array['p_org','p_org_id'] || array(select jsonb_object_keys(map)))
               and p.pronargs > 0
             order by p.proname loop
      args := '';
      for i in 1..f.pronargs loop
        nm := f.proargnames[i]; ty := f.types[i];
        if nm in ('p_org','p_org_id') then args := args || format('%L::%s', tgt, ty);
        elsif map ? nm and ty = 'uuid' then args := args || coalesce(format('%L::uuid', ids->>(map->>nm)), 'null::uuid');
        else args := args || 'null::' || ty; end if;
        if i < f.pronargs then args := args || ', '; end if;
      end loop;
      begin
        perform set_config('statement_timeout', '5000', true);
        perform set_config('role', 'authenticated', true);
        perform set_config('request.jwt.claims', claims::text, true);
        perform set_config('request.jwt.claim.sub', claims->>'sub', true);
        execute format('select left(coalesce(jsonb_agg(to_jsonb(r))::text, ''<no rows>''), 120) from public.%I(%s) r', f.proname, args) into out;
        raise exception using errcode = 'QA001', message = coalesce(out, 'null');
      exception
        when sqlstate 'QA001' then res := 'OK'; msg := sqlerrm;
        when insufficient_privilege then res := 'DENY'; msg := left(sqlerrm, 100);
        when others then res := 'ERR'; msg := sqlstate || ' ' || left(sqlerrm, 100);
      end;
      insert into _rp values (acct, f.proname, res, msg);
    end loop;
  end loop;
end $$;
-- OK calls in detail; refusals grouped by message.
select 'OK' kind, fn, string_agg(split_part(email,'@',1), ',' order by email) who, min(msg) sample
from _rp where res = 'OK' group by fn
union all
select res, left(msg, 60), count(*)::text, string_agg(distinct fn, ',')
from _rp where res <> 'OK' group by res, left(msg, 60)
order by 1, 2;
