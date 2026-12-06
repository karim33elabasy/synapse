-- Step 5: table WRITE matrix, as each QA account, with that account's REAL JWT claims
-- (decoded from its token in Vault `qa_sec_tokens`, exactly what PostgREST puts in
-- request.jwt.claims) under role `authenticated` = the same RLS/grant path as PostgREST.
-- Every attempt runs in a subtransaction that is always rolled back: nothing is changed.
-- For every public table with org_id, using one row of the account's clinic (own) and one row
-- of the other QA clinic (x):
--   ins     insert a copy of an own row (new id)            ALLOW = server accepted
--   upd     update an own row (org_id = org_id)              ALLOW = 1 row changed
--   del     delete an own row                                 ALLOW = 1 row deleted
--   x_ins   insert a copy of an own row with org_id = other clinic      (must be DENY)
--   x_upd   update the other clinic's row                               (must be 0 rows)
--   x_del   delete the other clinic's row                               (must be 0 rows)
--   x_move  move an own row to the other clinic (set org_id = other)    (must be DENY)
-- Outcome codes: A = allowed, D = denied by RLS/grant (42501) or 0 rows, E:<sqlstate> = refused
-- by a trigger/constraint (RLS passed for 23xxx; inconclusive for P0001), - = no row to test.
-- Set the accounts first: set qa.accounts = 'qa-a-doctor@staff.synapse.invalid,...'; prints one row per (account, table) that is not all-D.
create temp table if not exists _wm (email text, t text, op text, res text, msg text);
do $$
declare
  acct text; claims jsonb; rowj jsonb; own uuid; oth uuid; t record; cols text; rown tid; roth tid;
  qa_a uuid := '30558b2c-9c1a-4308-acb6-f4214a8d04ed'; qa_b uuid := 'e44bd8c0-858a-4a58-8091-d73c1adf33fc';
  op text; sql text; n bigint; res text; msg text;
begin
  foreach acct in array string_to_array(current_setting('qa.accounts'), ',') loop
    select v->'claims' into claims from vault.decrypted_secrets s, jsonb_each(s.decrypted_secret::jsonb) x(k,v)
      where s.name='qa_sec_tokens' and k = acct;
    own := case when acct like 'qa-a-%' then qa_a else qa_b end;
    oth := case when acct like 'qa-a-%' then qa_b else qa_a end;
    for t in select c.oid, c.relname from pg_class c join pg_namespace n on n.oid=c.relnamespace
             where n.nspname='public' and c.relkind in ('r','p')
               and exists(select 1 from pg_attribute x where x.attrelid=c.oid and x.attname='org_id' and not x.attisdropped)
             order by 1 loop
      select string_agg(quote_ident(attname), ',' order by attnum) into cols from pg_attribute
        where attrelid = t.oid and attnum > 0 and not attisdropped and attgenerated = '' and attidentity = '';
      execute format('select ctid from public.%I where org_id = $1 limit 1', t.relname) into rown using own;
      execute format('select ctid from public.%I where org_id = $1 limit 1', t.relname) into roth using oth;
      execute format('select to_jsonb(z) from public.%I z where ctid = $1', t.relname) into rowj using rown;
      foreach op in array array['ins','upd','del','x_ins','x_upd','x_del','x_move'] loop
        if (op in ('ins','upd','del','x_ins','x_move') and rown is null) or (op in ('x_upd','x_del') and roth is null) then
          insert into _wm values (acct, t.relname, op, '-', null); continue;
        end if;
        sql := case op
          when 'ins'   then format('insert into public.%1$I (%2$s) select %2$s from jsonb_populate_record(null::public.%1$I, %3$L::jsonb || jsonb_build_object(''id'', gen_random_uuid()))', t.relname, cols, rowj)
          when 'x_ins' then format('insert into public.%1$I (%2$s) select %2$s from jsonb_populate_record(null::public.%1$I, %3$L::jsonb || jsonb_build_object(''id'', gen_random_uuid(), ''org_id'', %4$L))', t.relname, cols, rowj, oth)
          when 'upd'   then format('update public.%I set org_id = org_id where ctid = %L', t.relname, rown)
          when 'x_upd' then format('update public.%I set org_id = org_id where ctid = %L', t.relname, roth)
          when 'del'   then format('delete from public.%I where ctid = %L', t.relname, rown)
          when 'x_del' then format('delete from public.%I where ctid = %L', t.relname, roth)
          when 'x_move' then format('update public.%I set org_id = %L where ctid = %L', t.relname, oth, rown) end;
        begin
          perform set_config('role', 'authenticated', true);
          perform set_config('request.jwt.claims', claims::text, true);
          perform set_config('request.jwt.claim.sub', claims->>'sub', true);
          execute sql;
          get diagnostics n = row_count;
          res := case when n > 0 then 'A' else 'D' end; msg := null;
          raise exception using errcode = 'QA001', message = res;
        exception
          when sqlstate 'QA001' then res := sqlerrm; msg := null;
          when insufficient_privilege then res := 'D'; msg := left(sqlerrm, 80);
          when others then res := 'E:' || sqlstate; msg := left(sqlerrm, 80);
        end;
        insert into _wm values (acct, t.relname, op, res, msg);
      end loop;
    end loop;
  end loop;
end $$;
select split_part(email,'@',1) acct, t,
  string_agg(op || '=' || res, ' ' order by array_position(array['ins','upd','del','x_ins','x_upd','x_del','x_move'], op)) r,
  string_agg(distinct msg, ' | ') filter (where res like 'E:%') errs
from _wm group by 1, 2
having bool_or(res not in ('D','-')) order by 1, 2;
