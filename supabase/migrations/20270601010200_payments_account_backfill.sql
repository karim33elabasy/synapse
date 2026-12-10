-- QA fix B, F12 (DATA CORRECTION on an insert-only table, owner-approved this round): payments taken through a
-- non-cash method before that method had a destination carry `account_id = null`, so per-account totals missed
-- them. Now that every such method has a destination (20270601010100) the snapshot is filled for those rows:
-- account_id := the method's current destination, only where the row has none. Amounts, methods and dates are
-- untouched. The insert-only trigger is switched off for this one statement and back on in the same
-- transaction.

do $mig$
declare
  r record;
  v_n int;
begin
  alter table public.payments disable trigger payments_insert_only;
  for r in select distinct p.org_id from public.payments p
           join public.payment_methods m on m.id = p.payment_method_id and m.org_id = p.org_id
           where p.account_id is null and m.kind <> 'cash' and m.dest_account_id is not null
  loop
    update public.payments p
       set account_id = m.dest_account_id
      from public.payment_methods m
     where p.org_id = r.org_id and m.id = p.payment_method_id and m.org_id = p.org_id
       and p.account_id is null and m.kind <> 'cash' and m.dest_account_id is not null;
    get diagnostics v_n = row_count;
    raise notice 'payments backfilled for %: %', r.org_id, v_n;
  end loop;
  alter table public.payments enable trigger payments_insert_only;
end;
$mig$;
