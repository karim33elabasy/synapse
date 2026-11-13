-- record_money, extended for the cash day (specs/006 research R2, R6): opening, closing and transfers.
-- First written for slice 005 (specs/005 contracts/server-contract.md, research R2).
-- It keeps every well-formed row from the caller's own member, even one turned off meanwhile, and
-- writes review_flags for every rule the row broke. It never refuses a row for a business rule
-- (constitution III); it refuses only a row that is malformed or not the caller's own.

create or replace function public.record_money(p_table text, p_row jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org uuid;
  v_id uuid;
  v_author uuid;
  v_user uuid;
  v_active boolean;
  v_perms jsonb;
  v_limits jsonb;
  v_currency text;
  v_cols text;
  v_inserted integer;
  v_flags text[] := '{}';
  v_con text;
  v_col text;
  v_need text;
  v_max numeric;
  v_inv public.invoices;
  v_pay public.payments;
  v_net bigint;
  v_at timestamptz;
  v_lic record;
  v_sums record;
  v_rule text;
  v_threshold bigint;
  v_expected bigint;
  v_cd public.cash_day_closings;
begin
  if p_table is null or p_table not in ('invoices', 'invoice_lines', 'invoice_voids', 'payments',
                                   'cash_days', 'cash_day_closings', 'cash_transfers') then
    raise exception 'bad_table' using errcode = 'P0001';
  end if;
  if p_row is null or jsonb_typeof(p_row) <> 'object' then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'row';
  end if;

  begin
    v_org := (p_row ->> 'org_id')::uuid;
    v_id := (p_row ->> 'id')::uuid;
    v_author := (p_row ->> 'created_by')::uuid;
  exception when invalid_text_representation then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'id';
  end;
  if v_org is null or v_id is null or v_author is null then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'id';
  end if;

  -- The author is the caller's own member of that clinic, active or not.
  select m.user_id, m.is_active, r.permissions, r.limits
    into v_user, v_active, v_perms, v_limits
  from public.members m join public.roles r on r.id = m.role_id and r.org_id = m.org_id
  where m.id = v_author and m.org_id = v_org;
  if v_user is distinct from (select auth.uid()) then
    raise exception 'not_author' using errcode = 'P0001';
  end if;

  select o.currency into v_currency from public.organizations o where o.id = v_org;
  if p_table in ('invoices', 'payments') and (p_row ->> 'currency') is distinct from v_currency then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'currency';
  end if;

  select string_agg(format('%I', a.attname), ', ') into v_cols
  from jsonb_object_keys(p_row) as k
  join pg_attribute a on a.attname = k
  where a.attrelid = format('public.%I', p_table)::regclass
    and a.attnum > 0 and not a.attisdropped and a.attname <> 'server_received_at';

  begin
    execute format(
      'insert into public.%1$I (%2$s) select %2$s from jsonb_populate_record(null::public.%1$I, $1) '
      'on conflict do nothing', p_table, v_cols)
      using p_row;
    get diagnostics v_inserted = row_count;
  exception
    when check_violation or foreign_key_violation or not_null_violation
         or invalid_text_representation or numeric_value_out_of_range or datatype_mismatch then
      get stacked diagnostics v_con = constraint_name, v_col = column_name;
      raise exception 'bad_row' using errcode = 'P0001', detail = coalesce(v_col, v_con, 'row');
  end;

  if v_inserted = 0 then
    -- Same id uploaded twice, or a second void of the same invoice from another PC.
    if p_table = 'invoice_voids'
       and not exists (select 1 from public.invoice_voids where id = v_id) then
      insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, reason, diff,
                                    created_by, updated_by)
      values (v_org, v_author, 'invoices', (p_row ->> 'invoice_id')::uuid, 'void_duplicate',
              p_row ->> 'reason_text', jsonb_build_object('void_id', v_id), v_author, v_author);
    end if;
    return jsonb_build_object('status', 'exists', 'flags', '[]'::jsonb);
  end if;

  -- Rules: each one broken writes a flag and the row stays.
  if not v_active then
    v_flags := array_append(v_flags, 'member_disabled');
  end if;

  v_need := case
    when p_table = 'invoices' then 'visits.record'
    when p_table = 'invoice_voids' then 'billing.void'
    when p_table = 'payments' then case p_row ->> 'kind'
      when 'refund' then 'billing.refund' else 'billing.collect' end
    when p_table = 'cash_days' then 'cash.manage'
    when p_table = 'cash_day_closings' then case
      when coalesce((p_row ->> 'closed_elsewhere')::boolean, false) then 'cash.oversee'
      else 'cash.manage' end
    when p_table = 'cash_transfers' then case
      when p_row ->> 'reverses_transfer_id' is not null then 'cash.oversee'
      else 'cash.manage' end
    else null end;
  if v_need is not null and coalesce(v_perms ->> v_need, 'false') <> 'true' then
    v_flags := array_append(v_flags, 'no_permission');
  end if;

  if p_table = 'invoices' then
    select * into v_inv from public.invoices where id = v_id;
    v_max := nullif(v_limits ->> 'max_discount_pct', '')::numeric;
    if v_max is not null and v_inv.subtotal_minor > 0
       and (v_inv.line_discount_minor + v_inv.invoice_discount_minor) * 100 > v_max * v_inv.subtotal_minor then
      v_flags := array_append(v_flags, 'over_discount_limit');
    end if;
    v_at := v_inv.issued_at;
  elsif p_table = 'payments' then
    select * into v_pay from public.payments where id = v_id;
    if v_pay.kind = 'refund' and (
         select -coalesce(sum(r.amount_minor), 0) from public.payments r
         where r.reverses_payment_id = v_pay.reverses_payment_id)
       > (select p.amount_minor from public.payments p where p.id = v_pay.reverses_payment_id) then
      v_flags := array_append(v_flags, 'over_refund');
    end if;
    v_at := v_pay.paid_at;
    if v_pay.cash_day_id is not null
       and exists (select 1 from public.cash_day_closings c where c.cash_day_id = v_pay.cash_day_id) then
      v_flags := array_append(v_flags, 'late_entry');
    end if;
  elsif p_table = 'invoice_voids' then
    select coalesce(sum(p.amount_minor), 0) into v_net
    from public.payments p where p.invoice_id = (p_row ->> 'invoice_id')::uuid;
    if v_net <> 0 then
      v_flags := array_append(v_flags, 'void_with_payments');
    end if;
    v_at := (p_row ->> 'voided_at')::timestamptz;
  elsif p_table = 'cash_days' then
    v_at := (p_row ->> 'opened_at')::timestamptz;
  elsif p_table = 'cash_transfers' then
    v_at := (p_row ->> 'moved_at')::timestamptz;
    if exists (select 1 from public.cash_day_closings c
               where c.cash_day_id = (p_row ->> 'cash_day_id')::uuid) then
      v_flags := array_append(v_flags, 'late_entry');
    end if;
  elsif p_table = 'cash_day_closings' then
    select * into v_cd from public.cash_day_closings where id = v_id;
    v_at := v_cd.closed_at;
    v_threshold := coalesce(
      (select (o.settings -> 'cash' ->> 'difference_threshold_minor')::bigint
       from public.organizations o where o.id = v_org), 5000);
    if abs(v_cd.difference_minor) > v_threshold then
      v_flags := array_append(v_flags, 'cash_difference');
    end if;
    select x.expected_minor into v_expected from public.v_cash_day x where x.cash_day_id = v_cd.cash_day_id;
    if v_expected is distinct from v_cd.expected_minor then
      v_flags := array_append(v_flags, 'expected_mismatch');
    end if;
  end if;

  if p_table = 'invoice_lines' then
    select * into v_inv from public.invoices where id = (p_row ->> 'invoice_id')::uuid;
    select count(*) as n, sum(qty * unit_price_minor) as sub, sum(discount_minor) as ld,
           sum(invoice_discount_share_minor) as idsc, sum(total_minor) as tot
      into v_sums from public.invoice_lines where invoice_id = v_inv.id;
    if v_sums.n = v_inv.line_count and (
         v_sums.sub <> v_inv.subtotal_minor or v_sums.ld <> v_inv.line_discount_minor
         or v_sums.idsc <> v_inv.invoice_discount_minor or v_sums.tot <> v_inv.total_minor) then
      insert into public.review_flags (org_id, entity, entity_id, rule, details)
      values (v_org, 'invoices', v_inv.id, 'totals_mismatch',
              jsonb_build_object('lines_total', v_sums.tot, 'invoice_total', v_inv.total_minor))
      on conflict do nothing;
      v_flags := array_append(v_flags, 'totals_mismatch');
    end if;
  else
    select s.ends_on, s.status into v_lic
    from public.subscriptions s where s.org_id = v_org order by s.created_at desc limit 1;
    if found and v_lic.status <> 'grace' and v_lic.ends_on < (v_at at time zone 'UTC')::date then
      v_flags := array_append(v_flags, 'licence_expired');
    end if;

    foreach v_rule in array v_flags loop
      insert into public.review_flags (org_id, entity, entity_id, rule, details)
      values (v_org, p_table, v_id, v_rule, jsonb_build_object(
        'member_id', v_author,
        'limit_pct', v_max,
        'at', v_at))
      on conflict do nothing;
    end loop;
  end if;

  return jsonb_build_object('status', 'inserted', 'flags', to_jsonb(v_flags));
end;
$$;

revoke all on function public.record_money(text, jsonb) from public, anon;
grant execute on function public.record_money(text, jsonb) to authenticated;
