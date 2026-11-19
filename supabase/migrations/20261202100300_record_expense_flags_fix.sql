-- specs/014: record_expense appends flags with array_append (text[] || 'x' reads 'x' as an array).
create or replace function public.record_expense(p_row jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid;
  v_org uuid;
  v_author uuid;
  v_user uuid;
  v_active boolean;
  v_perms jsonb;
  v_limits jsonb;
  v_role_key text;
  v_currency text;
  v_amount bigint;
  v_account public.cash_accounts;
  v_day public.cash_days;
  v_target public.expenses;
  v_reverses uuid;
  v_appr public.approvals;
  v_limit bigint;
  v_flags text[] := '{}';
  v_details jsonb := '{}'::jsonb;
  v_device uuid;
  v_today date;
  f text;
begin
  if p_row is null or jsonb_typeof(p_row) <> 'object' then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'row';
  end if;
  begin
    v_id := (p_row ->> 'id')::uuid;
    v_org := (p_row ->> 'org_id')::uuid;
    v_author := coalesce((p_row ->> 'created_by')::uuid, (p_row ->> 'recorded_by')::uuid);
    v_amount := (p_row ->> 'amount_minor')::bigint;
    v_reverses := nullif(p_row ->> 'reverses_expense_id', '')::uuid;
    v_device := nullif(p_row ->> 'device_id', '')::uuid;
  exception when invalid_text_representation or numeric_value_out_of_range then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'id';
  end;
  if v_id is null or v_org is null or v_author is null or v_amount is null or v_amount = 0 then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'id';
  end if;

  -- Uploading the same row twice has no effect (Constitution III).
  if exists (select 1 from public.expenses e where e.id = v_id) then
    return jsonb_build_object('id', v_id, 'flags', '[]'::jsonb, 'duplicate', true);
  end if;

  select m.user_id, m.is_active, r.permissions, r.limits, r.key
    into v_user, v_active, v_perms, v_limits, v_role_key
  from public.members m join public.roles r on r.id = m.role_id and r.org_id = m.org_id
  where m.id = v_author and m.org_id = v_org;
  if v_user is distinct from (select auth.uid()) then
    raise exception 'not_author' using errcode = 'P0001';
  end if;

  select o.currency into v_currency from public.organizations o where o.id = v_org;
  if (p_row ->> 'currency') is distinct from v_currency then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'currency';
  end if;

  select * into v_account from public.cash_accounts a where a.id = (p_row ->> 'account_id')::uuid and a.org_id = v_org;
  if v_account.id is null
     or not exists (select 1 from public.expense_categories c
                    where c.id = (p_row ->> 'category_id')::uuid and c.org_id = v_org)
     or not exists (select 1 from public.branches b where b.id = (p_row ->> 'branch_id')::uuid and b.org_id = v_org) then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'reference';
  end if;
  if v_account.kind = 'drawer' then
    select * into v_day from public.cash_days d
    where d.id = nullif(p_row ->> 'cash_day_id', '')::uuid and d.org_id = v_org;
    if v_day.id is null then
      raise exception 'bad_row' using errcode = 'P0001', detail = 'cash_day';
    end if;
  end if;

  -- A reversal: the negative of one expense, with a reason.
  if v_reverses is not null then
    select * into v_target from public.expenses e where e.id = v_reverses and e.org_id = v_org;
    if v_target.id is null or v_amount <> -v_target.amount_minor or coalesce(btrim(p_row ->> 'reason'), '') = '' then
      raise exception 'bad_row' using errcode = 'P0001', detail = 'reversal';
    end if;
    if v_target.reverses_expense_id is not null
       or exists (select 1 from public.expenses e where e.reverses_expense_id = v_reverses) then
      -- Kept, not linked (one reversal per expense), and shown to the owner.
      v_flags := array_append(v_flags, 'bad_reversal');
      v_details := v_details || jsonb_build_object('target', v_reverses);
      v_reverses := null;
    end if;
  elsif v_amount < 0 then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'amount';
  end if;

  -- Rules the server checks again; a broken one keeps the row and flags it.
  if not coalesce(v_active, false) then
    v_flags := array_append(v_flags, 'member_disabled');
  end if;
  if not public._licence_can_write(v_org, coalesce((p_row ->> 'created_at')::timestamptz, now())) then
    v_flags := array_append(v_flags, 'licence_expired');
  end if;
  if v_role_key is distinct from 'owner' then
    if v_reverses is not null or (p_row ? 'reverses_expense_id' and v_flags @> array['bad_reversal']) then
      v_today := (now() at time zone coalesce((select o.timezone from public.organizations o where o.id = v_org),
                                              'Africa/Cairo'))::date;
      if coalesce(v_perms ->> 'expenses.manage', '') <> 'true'
         and not (v_target.recorded_by = v_author and v_target.spent_at = v_today) then
        v_flags := array_append(v_flags, 'no_permission');
      end if;
    elsif coalesce(v_perms ->> 'expenses.record', '') <> 'true' then
      v_flags := array_append(v_flags, 'no_permission');
    end if;
    if v_account.kind = 'drawer' then
      if v_account.device_id is not null and v_device is not null and v_account.device_id <> v_device
         and coalesce(v_perms ->> 'expenses.manage', '') <> 'true' then
        v_flags := array_append(v_flags, 'account_not_allowed');
      end if;
    elsif coalesce(v_perms ->> 'cash.oversee', '') <> 'true' and coalesce(v_perms ->> 'expenses.manage', '') <> 'true' then
      v_flags := array_append(v_flags, 'account_not_allowed');
    end if;
    if v_amount > 0 then
      v_limit := nullif(nullif(v_limits ->> 'max_expense_minor', ''), '0')::bigint;
      if v_limit is not null and v_amount > v_limit then
        select * into v_appr from public.approvals a
        where a.id = nullif(p_row ->> 'approval_id', '')::uuid and a.org_id = v_org;
        if v_appr.id is null or v_appr.kind <> 'expense' or v_appr.status <> 'approved'
           or v_appr.entity_id <> v_id or coalesce(v_appr.amount_minor, 0) < v_amount
           or not exists (select 1 from public.members m join public.roles r on r.id = m.role_id
                          where m.id = v_appr.decided_by and m.org_id = v_org
                            and (r.key = 'owner' or r.permissions ->> 'expenses.manage' = 'true')) then
          v_flags := array_append(v_flags, 'over_expense_limit');
          v_details := v_details || jsonb_build_object('limit_minor', v_limit, 'amount_minor', v_amount);
        end if;
      end if;
    end if;
  end if;
  if v_day.id is not null and exists (select 1 from public.cash_day_closings c where c.cash_day_id = v_day.id) then
    v_flags := array_append(v_flags, 'late_entry');
  end if;

  insert into public.expenses (id, org_id, branch_id, category_id, amount_minor, currency, account_id, cash_day_id,
                               paid_to, note, reference, doctor_id, vat_minor, supplier_tax_no, template_id,
                               approval_id, reverses_expense_id, reason, photo_path, spent_at, recorded_by,
                               created_at, created_by, device_id)
  values (v_id, v_org, (p_row ->> 'branch_id')::uuid, (p_row ->> 'category_id')::uuid, v_amount, v_currency,
          v_account.id, case when v_account.kind = 'drawer' then v_day.id end,
          nullif(btrim(p_row ->> 'paid_to'), ''), nullif(btrim(p_row ->> 'note'), ''),
          nullif(btrim(p_row ->> 'reference'), ''),
          case when exists (select 1 from public.doctors d where d.id = nullif(p_row ->> 'doctor_id', '')::uuid
                                                              and d.org_id = v_org)
               then nullif(p_row ->> 'doctor_id', '')::uuid end,
          case when nullif(p_row ->> 'vat_minor', '')::bigint between 0 and abs(v_amount)
               then nullif(p_row ->> 'vat_minor', '')::bigint end,
          nullif(btrim(p_row ->> 'supplier_tax_no'), ''),
          case when exists (select 1 from public.expense_templates t where t.id = nullif(p_row ->> 'template_id', '')::uuid
                                                                    and t.org_id = v_org)
               then nullif(p_row ->> 'template_id', '')::uuid end,
          case when exists (select 1 from public.approvals a where a.id = nullif(p_row ->> 'approval_id', '')::uuid
                                                            and a.org_id = v_org)
               then nullif(p_row ->> 'approval_id', '')::uuid end,
          v_reverses,
          case when v_reverses is not null or v_flags @> array['bad_reversal']
               then left(btrim(p_row ->> 'reason'), 200) end,
          case when (p_row ->> 'photo_path') like v_org::text || '/expenses/%' then p_row ->> 'photo_path' end,
          coalesce((p_row ->> 'spent_at')::date, current_date), v_author,
          coalesce((p_row ->> 'created_at')::timestamptz, now()), v_author, v_device);

  foreach f in array v_flags loop
    insert into public.review_flags (org_id, entity, entity_id, rule, details)
    values (v_org, 'expenses', v_id, f,
            v_details || jsonb_build_object('member_id', v_author, 'amount_minor', v_amount))
    on conflict do nothing;
  end loop;

  return jsonb_build_object('id', v_id, 'flags', to_jsonb(v_flags));
end;
$$;

revoke all on function public.record_expense(jsonb) from public, anon;
grant execute on function public.record_expense(jsonb) to authenticated;
