-- Slice 007 (T035): record_money applies the role's limits and checks cited approvals.
-- Money rows are never refused for a limit: they are accepted and flagged in review_flags
-- (no_permission, late_entry, over_discount_limit, approval_invalid).
create or replace function public.record_money(p_table text, p_row jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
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
  v_pol jsonb;
  v_branch uuid;
  v_appr uuid;
  v_appr_ok boolean := false;
  v_appr_kind text;
  v_appr_row public.approvals;
  v_pct numeric;
  v_days integer;
  v_extra text[] := '{}';
  v_inv_id uuid;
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
    v_appr := nullif(p_row ->> 'approval_id', '')::uuid;
    v_inv_id := nullif(p_row ->> 'invoice_id', '')::uuid;
  exception when invalid_text_representation then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'id';
  end;
  if v_org is null or v_id is null or v_author is null then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'id';
  end if;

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

  v_pol := public.approval_policy(v_org);

  -- A cited approval is checked as of now: it must exist, be approved, belong to this clinic and
  -- this row (or its invoice / the payment it reverses), be unused, and have an allowed approver.
  if v_appr is not null then
    if p_table not in ('payments', 'invoice_lines', 'invoice_voids') then
      p_row := p_row - 'approval_id';
      v_appr := null;
    else
      select * into v_appr_row from public.approvals a where a.id = v_appr and a.org_id = v_org;
      v_pct := null;
      if p_table = 'invoice_lines'
         and coalesce((p_row ->> 'qty')::numeric * (p_row ->> 'unit_price_minor')::numeric, 0) > 0 then
        v_pct := ceil(coalesce((p_row ->> 'discount_minor')::numeric, 0) * 10000
                      / ((p_row ->> 'qty')::numeric * (p_row ->> 'unit_price_minor')::numeric)) / 100;
      end if;
      if v_appr_row.id is not null
         and v_appr_row.entity_id in (v_id, coalesce(v_inv_id, v_id),
                                      coalesce(nullif(p_row ->> 'reverses_payment_id', '')::uuid, v_id))
         and (v_pct is null or coalesce(v_appr_row.pct, 0) >= v_pct)
         and public.approval_valid(v_appr, v_org, v_author, v_pct)
         and not exists (select 1 from public.payments x where x.approval_id = v_appr and x.id <> v_id)
         and not exists (select 1 from public.invoice_lines x where x.approval_id = v_appr and x.id <> v_id)
         and not exists (select 1 from public.invoice_voids x where x.approval_id = v_appr and x.id <> v_id) then
        v_appr_ok := true;
        v_appr_kind := v_appr_row.kind;
      else
        -- keep the money row, drop the link (it is unique per approval), and flag it
        v_extra := array_append(v_extra, 'approval_invalid');
        p_row := p_row - 'approval_id';
        v_appr := null;
      end if;
    end if;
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
    if p_table = 'invoice_voids'
       and not exists (select 1 from public.invoice_voids where id = v_id) then
      insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, reason, diff,
                                    created_by, updated_by)
      values (v_org, v_author, 'invoices', (p_row ->> 'invoice_id')::uuid, 'void_duplicate',
              p_row ->> 'reason_text', jsonb_build_object('void_id', v_id), v_author, v_author);
    end if;
    return jsonb_build_object('status', 'exists', 'flags', '[]'::jsonb);
  end if;

  if not v_active then
    v_flags := array_append(v_flags, 'member_disabled');
  end if;
  v_flags := v_flags || v_extra;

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

  -- Branch limit: the role works in some branches only.
  v_branch := coalesce(nullif(p_row ->> 'branch_id', '')::uuid,
                       (select i.branch_id from public.invoices i where i.id = v_inv_id));
  if v_branch is not null
     and jsonb_typeof(v_limits -> 'branch_ids') = 'array'
     and not (v_limits -> 'branch_ids' ? v_branch::text)
     and not ('no_permission' = any (v_flags)) then
    v_flags := array_append(v_flags, 'no_permission');
  end if;

  v_max := nullif(v_limits ->> 'max_discount_pct', '')::numeric;

  if p_table = 'invoices' then
    select * into v_inv from public.invoices where id = v_id;
    if v_inv.subtotal_minor > 0 then
      v_pct := ceil((v_inv.line_discount_minor + v_inv.invoice_discount_minor) * 10000.0
                    / v_inv.subtotal_minor) / 100;
      if (v_pol ->> 'discount_limit_mode') = 'amount' then
        if nullif(v_limits ->> 'max_discount_minor', '') is not null
           and (v_inv.line_discount_minor + v_inv.invoice_discount_minor)
               > (v_limits ->> 'max_discount_minor')::bigint
           and not public.approval_for(v_org, 'discount', v_id, v_author, v_pct) then
          v_flags := array_append(v_flags, 'over_discount_limit');
        end if;
      elsif v_max is not null
         and (v_inv.line_discount_minor + v_inv.invoice_discount_minor) * 100 > v_max * v_inv.subtotal_minor
         and not public.approval_for(v_org, 'discount', v_id, v_author, v_pct) then
        v_flags := array_append(v_flags, 'over_discount_limit');
      end if;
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

  -- Days-back limit: an entry older than the role may edit is flagged unless a late-change approval covers it.
  if p_table in ('invoices', 'payments', 'invoice_voids') and v_at is not null
     and nullif(v_limits ->> 'edit_days_back', '') is not null then
    v_days := public.working_dates_between(v_org, (v_at at time zone 'UTC')::date,
                                           (now() at time zone 'UTC')::date);
    if v_days > (v_limits ->> 'edit_days_back')::integer
       and not ('late_entry' = any (v_flags))
       and not (v_appr_ok and v_appr_kind = 'late_change')
       and not public.approval_for(v_org, 'late_change', v_id, v_author, null) then
      v_flags := array_append(v_flags, 'late_entry');
    end if;
  end if;

  -- A discount line over the role's limit, without a covering approval.
  if p_table = 'invoice_lines' then
    select * into v_inv from public.invoices where id = v_inv_id;
    if v_appr_ok and v_appr_kind = 'discount' then
      delete from public.review_flags
      where entity = 'invoices' and entity_id = v_inv_id and rule = 'over_discount_limit';
    elsif (v_pol ->> 'discount_limit_mode') <> 'amount'
          and v_max is not null
          and coalesce((p_row ->> 'qty')::numeric * (p_row ->> 'unit_price_minor')::numeric, 0) > 0
          and coalesce((p_row ->> 'discount_minor')::numeric, 0) * 100
              > v_max * (p_row ->> 'qty')::numeric * (p_row ->> 'unit_price_minor')::numeric
          and not public.approval_for(v_org, 'discount', v_inv_id, v_author, null) then
      v_flags := array_append(v_flags, 'over_discount_limit');
    end if;
  end if;

  if p_table = 'invoice_lines' then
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
    foreach v_rule in array v_flags loop
      continue when v_rule = 'totals_mismatch';
      insert into public.review_flags (org_id, entity, entity_id, rule, details)
      values (v_org, 'invoices', v_inv_id, v_rule, jsonb_build_object(
        'member_id', v_author, 'limit_pct', v_max, 'line_id', v_id))
      on conflict do nothing;
    end loop;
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
$function$;
