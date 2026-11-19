-- Clinic expenses (specs/014, X2): permissions, limits, approvals, review flags and record_expense.
--
-- Permissions: expenses.record (record expenses) and expenses.manage (categories, templates,
-- reversing, approving, paying from any account). Role limit max_expense_minor (0/null = no limit).
-- record_expense(p_row) writes one expense: insert-only, idempotent on id, never refuses a member's
-- well-formed row for a business rule; it keeps the row and writes review_flags (entity expenses).

-- 1. The permission catalogue (the same list as Dart permission_catalogue.dart).
create or replace function public.permission_catalogue()
returns table (key text, group_key text, requires text[], is_sensitive boolean)
language sql
immutable
security invoker
set search_path = ''
as $$
  select * from (values
    ('patients.view', 'patients', array[]::text[], false),
    ('patients.create', 'patients', array['patients.view'], false),
    ('patients.edit', 'patients', array['patients.view'], false),
    ('patients.alerts.view', 'patients', array['patients.view'], false),
    ('patients.merge', 'patients', array['patients.edit'], true),
    ('appointments.overbook', 'appointments', array['appointments.manage'], true),
    ('booking.settings', 'appointments', array['appointments.manage'], false),
    ('room.use', 'visits', array['visits.record'], false),
    ('appointments.manage', 'appointments', array['patients.view'], false),
    ('doctors.absence', 'appointments', array['appointments.manage'], false),
    ('queue.manage', 'appointments', array['patients.view'], false),
    ('visits.record', 'visits', array['patients.view'], false),
    ('billing.collect', 'billing', array[]::text[], false),
    ('billing.void', 'billing', array['billing.collect'], true),
    ('billing.refund', 'billing', array['billing.collect'], true),
    ('billing.review', 'billing', array[]::text[], true),
    ('cash.manage', 'cash', array[]::text[], false),
    ('cash.oversee', 'cash', array['cash.manage'], true),
    ('expenses.record', 'cash', array[]::text[], false),
    ('expenses.manage', 'cash', array['expenses.record'], true),
    ('settings.clinic', 'setup', array[]::text[], true),
    ('catalog.manage', 'setup', array[]::text[], false),
    ('doctors.manage', 'setup', array[]::text[], false),
    ('tasks.manage', 'staff', array[]::text[], false),
    ('staff.manage', 'staff', array[]::text[], true),
    ('devices.register', 'staff', array[]::text[], true),
    ('sync.discard', 'staff', array[]::text[], true),
    ('admin.approve_requests', 'approvals', array['billing.collect'], true),
    ('admin.view_audit_log', 'approvals', array[]::text[], true)
  ) as t(key, group_key, requires, is_sensitive)
$$;

-- 2. Role presets: expenses for the accountant (both), branch manager, reception and cashier (record).
create or replace function public.role_templates()
returns table (key text, name text, is_system boolean, permissions jsonb)
language sql
immutable
set search_path = ''
as $$
  select 'owner', 'owner', true,
         (select jsonb_object_agg(c.key, true) from public.permission_catalogue() c)
  union all
  select 'receptionist', 'receptionist', true,
         '{"patients.view": true, "patients.create": true, "patients.edit": true, "patients.alerts.view": true,
           "appointments.manage": true, "queue.manage": true,
           "visits.record": true, "billing.collect": true, "billing.void": true,
           "cash.manage": true, "doctors.absence": true, "expenses.record": true}'::jsonb
  union all
  select 'accountant', 'accountant', true,
         '{"patients.view": true, "billing.review": true, "cash.manage": true, "cash.oversee": true,
           "admin.view_audit_log": true, "expenses.record": true, "expenses.manage": true}'::jsonb
  union all
  select 'branch_manager', 'branch_manager', true,
         '{"patients.view": true, "patients.create": true, "patients.edit": true,
           "patients.alerts.view": true, "patients.merge": true,
           "appointments.manage": true, "queue.manage": true, "visits.record": true,
           "billing.collect": true, "billing.void": true, "billing.refund": true, "billing.review": true,
           "cash.manage": true, "admin.approve_requests": true, "admin.view_audit_log": true,
           "booking.settings": true, "tasks.manage": true, "doctors.absence": true, "expenses.record": true}'::jsonb
  union all
  select 'doctor', 'doctor', true,
         '{"room.use": true, "visits.record": true, "patients.view": true, "patients.alerts.view": true}'::jsonb
  union all
  select 'room_assistant', 'room_assistant', false,
         '{"patients.view": true, "patients.create": true, "queue.manage": true, "visits.record": true}'::jsonb
  union all
  select 'cashier', 'cashier', false,
         '{"patients.view": true, "billing.collect": true, "cash.manage": true, "expenses.record": true}'::jsonb
$$;
revoke all on function public.role_templates() from public, anon, authenticated;

create or replace function public.role_template_limits(p_key text)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select case p_key
    when 'owner' then '{"max_discount_pct":100,"edit_days_back":null,"branch_ids":"all","can_approve_up_to_pct":100,"max_expense_minor":0}'::jsonb
    when 'branch_manager' then '{"max_discount_pct":20,"edit_days_back":7,"branch_ids":"all","can_approve_up_to_pct":20,"max_expense_minor":200000}'::jsonb
    when 'receptionist' then '{"max_discount_pct":5,"edit_days_back":0,"branch_ids":"all","can_approve_up_to_pct":0,"max_expense_minor":50000}'::jsonb
    when 'accountant' then '{"max_discount_pct":0,"edit_days_back":7,"branch_ids":"all","can_approve_up_to_pct":0,"max_expense_minor":0}'::jsonb
    when 'cashier' then '{"max_discount_pct":10,"edit_days_back":0,"branch_ids":"all","can_approve_up_to_pct":0,"max_expense_minor":50000}'::jsonb
    else '{"max_discount_pct":0,"edit_days_back":0,"branch_ids":"all","can_approve_up_to_pct":0}'::jsonb
  end
$$;
revoke all on function public.role_template_limits(text) from public, anon, authenticated;

-- Existing clinics: the preset roles gain the permissions and the limit (custom roles are the owner's).
update public.roles r
   set permissions = r.permissions || (select jsonb_object_agg(k, true) from jsonb_object_keys(t.permissions) k
                                       where k like 'expenses.%'),
       limits = case when r.limits ? 'max_expense_minor' then r.limits
                     else r.limits || jsonb_build_object('max_expense_minor',
                            public.role_template_limits(r.key) -> 'max_expense_minor') end
  from public.role_templates() t
 where t.key = r.key and r.key is not null
   and (t.permissions ? 'expenses.record' or t.permissions ? 'expenses.manage')
   and public.role_template_limits(r.key) ? 'max_expense_minor';
update public.roles r
   set permissions = r.permissions || '{"expenses.record": true, "expenses.manage": true}'::jsonb
 where r.key = 'owner';

-- 3. Limits: max_expense_minor is validated, and set_role_money accepts it.
create or replace function public.role_limits_valid(p jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p is not null and jsonb_typeof(p) = 'object'
    and (not p ? 'max_discount_pct' or (jsonb_typeof(p -> 'max_discount_pct') = 'number'
         and (p ->> 'max_discount_pct') ~ '^[0-9]{1,3}$' and (p ->> 'max_discount_pct')::int <= 100))
    and (not p ? 'max_discount_minor' or jsonb_typeof(p -> 'max_discount_minor') = 'null'
         or (jsonb_typeof(p -> 'max_discount_minor') = 'number'
             and (p ->> 'max_discount_minor') ~ '^[0-9]{1,15}$'))
    and (not p ? 'max_expense_minor' or jsonb_typeof(p -> 'max_expense_minor') = 'null'
         or (jsonb_typeof(p -> 'max_expense_minor') = 'number'
             and (p ->> 'max_expense_minor') ~ '^[0-9]{1,13}$'))
    and (not p ? 'edit_days_back' or jsonb_typeof(p -> 'edit_days_back') = 'null'
         or (jsonb_typeof(p -> 'edit_days_back') = 'number'
             and (p ->> 'edit_days_back') ~ '^[0-9]{1,3}$' and (p ->> 'edit_days_back')::int <= 365))
    and (not p ? 'branch_ids' or p -> 'branch_ids' = '"all"'::jsonb
         or (jsonb_typeof(p -> 'branch_ids') = 'array' and jsonb_array_length(p -> 'branch_ids') > 0))
    and (not p ? 'can_approve_up_to_pct' or (jsonb_typeof(p -> 'can_approve_up_to_pct') = 'number'
         and (p ->> 'can_approve_up_to_pct') ~ '^[0-9]{1,3}$'
         and (p ->> 'can_approve_up_to_pct')::int <= coalesce((p ->> 'max_discount_pct')::int, 100)))
$$;

do $mig$
declare
  v_def text := pg_get_functiondef('public.set_role_money(uuid,jsonb)'::regprocedure);
  v_anchor constant text := $a$    elsif v_key = 'max_discount_pct' then$a$;
  v_new constant text := $a$    elsif v_key in ('expenses.record', 'expenses.manage') then
      if jsonb_typeof(p_patch -> v_key) <> 'boolean' then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
      v_keys := array_remove(v_keys, v_key);
      if (p_patch ->> v_key) = 'true' then
        v_keys := v_keys || v_key;
      end if;
    elsif v_key = 'max_expense_minor' then
      if jsonb_typeof(p_patch -> v_key) not in ('number', 'null')
         or (jsonb_typeof(p_patch -> v_key) = 'number' and (p_patch ->> v_key) !~ '^[0-9]{1,13}$') then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
      v_limits := v_limits || jsonb_build_object('max_expense_minor',
                    case when jsonb_typeof(p_patch -> v_key) = 'null' then 0 else p_patch -> v_key end);
    elsif v_key = 'max_discount_pct' then$a$;
begin
  if v_def like '%max_expense_minor%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'set_role_money anchor not found exactly once (expenses)';
  end if;
  execute replace(v_def, v_anchor, v_new);
end;
$mig$;

-- 4. Approvals: kind expense (an amount is required); review flags: entity expenses and its rules.
do $do$
declare
  v_name text;
  v_def text;
  v_vals text[];
  v_add text[];
  v_col text;
  r record;
begin
  for r in
    select * from (values
      ('approvals', 'approvals_kind_check', 'kind', array['expense']),
      ('review_flags', null, 'entity', array['expenses']),
      ('review_flags', null, 'reversing_entity', array['expenses']),
      ('review_flags', 'review_flags_rule_check', 'rule',
       array['over_expense_limit', 'account_not_allowed', 'bad_reversal'])
    ) as t(tbl, cname, col, additions)
  loop
    if r.cname is not null then
      v_name := r.cname;
    else
      select c.conname into v_name from pg_constraint c
      where c.conrelid = ('public.' || r.tbl)::regclass and c.contype = 'c'
        and pg_get_constraintdef(c.oid) ~ ('^CHECK \(\(' || r.col || ' = ANY');
    end if;
    select pg_get_constraintdef(c.oid) into v_def from pg_constraint c
    where c.conrelid = ('public.' || r.tbl)::regclass and c.conname = v_name;
    if v_def is null then
      raise exception '% check on %.% not found', v_name, r.tbl, r.col;
    end if;
    -- Either ARRAY['a'::text, ...] or '{a,b}'::text[].
    v_vals := string_to_array(substring(v_def from '''\{([^}]*)\}'''), ',');
    if v_vals is null then
      select array_agg(m[1]) into v_vals from regexp_matches(v_def, '''([^'']+)''::text', 'g') as m;
    end if;
    if v_vals is null or array_length(v_vals, 1) < 2 then
      raise exception '% not readable', v_name;
    end if;
    select array_agg(a) into v_add from unnest(r.additions) a where not (a = any (v_vals));
    if v_add is not null then
      execute format('alter table public.%I drop constraint %I', r.tbl, v_name);
      execute format('alter table public.%I add constraint %I check (%I = any (%L::text[]))',
                     r.tbl, v_name, r.col, v_vals || v_add);
    end if;
  end loop;

  select pg_get_constraintdef(c.oid) into v_def from pg_constraint c
  where c.conrelid = 'public.approvals'::regclass and c.conname = 'approvals_amount_kind';
  if v_def is not null and v_def not like '%''expense''%' then
    alter table public.approvals drop constraint approvals_amount_kind;
    alter table public.approvals add constraint approvals_amount_kind
      check (kind <> all (array['refund', 'void', 'collect', 'expense']) or amount_minor is not null);
  end if;
end
$do$;

-- 5. record_expense: the only way an expense is written.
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

-- 6. decide_review_flag: an expense is reversed by its reversing expense (made first on the PC).
do $mig$
declare
  v_def text := pg_get_functiondef('public.decide_review_flag(uuid,text,text,text,uuid)'::regprocedure);
  v_anchor constant text := $a$    elsif p_reversing_entity = 'cash_transfers' then$a$;
  v_new constant text := $a$    elsif p_reversing_entity = 'expenses' then
      select exists (select 1 from public.expenses e
        where e.id = p_reversing_id and e.org_id = v_flag.org_id and e.amount_minor < 0
          and e.reverses_expense_id = v_flag.entity_id) into v_ok;
    elsif p_reversing_entity = 'cash_transfers' then$a$;
begin
  if v_def like '%p_reversing_entity = ''expenses''%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'decide_review_flag anchor not found exactly once (expenses)';
  end if;
  execute replace(v_def, v_anchor, v_new);
end;
$mig$;

-- 7. set_clinic_rules: {expenses: {record_vat}} and the reasons list expense_reverse.
do $mig$
declare
  v_def text := pg_get_functiondef('public.set_clinic_rules(uuid,jsonb)'::regprocedure);
  v_new text := v_def;
  pairs text[][] := array[
    array[$a$'patient_whatsapp', 'setup', 'name', 'guide') then$a$,
          $a$'patient_whatsapp', 'setup', 'name', 'guide', 'expenses') then$a$],
    array[$a$if v_list not in ('move', 'cancel', 'discount', 'void', 'refund') or$a$,
          $a$if v_list not in ('move', 'cancel', 'discount', 'void', 'refund', 'expense_reverse') or$a$],
    array[$a$  -- specs/013 G2: the clinic's guided steps.$a$,
          $a$  -- specs/014 X2: expenses options.
  if p_patch ? 'expenses' then
    if jsonb_typeof(p_patch -> 'expenses') <> 'object'
       or exists (select 1 from jsonb_object_keys(p_patch -> 'expenses') k where k <> 'record_vat')
       or ((p_patch -> 'expenses') ? 'record_vat' and jsonb_typeof(p_patch -> 'expenses' -> 'record_vat') <> 'boolean') then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
  end if;

  -- specs/013 G2: the clinic's guided steps.$a$],
    array[$a$- 'setup' - 'name' - 'guide');$a$,
          $a$- 'setup' - 'name' - 'guide' - 'expenses');
  if p_patch ? 'expenses' then
    v_settings := jsonb_set(v_settings, '{expenses}',
      coalesce(v_old -> 'expenses', '{}'::jsonb) || (p_patch -> 'expenses'));
  end if;$a$]
  ];
  i int;
begin
  if v_def like '%specs/014 X2%' then
    return;
  end if;
  for i in 1 .. array_length(pairs, 1) loop
    if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
      raise exception 'set_clinic_rules anchor % not found exactly once (expenses)', i;
    end if;
    v_new := replace(v_new, pairs[i][1], pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;

-- 8. The cash day on the server counts drawer expenses too (the PC's cash_sql.dart is the same), so a
--    closing that includes expenses is not flagged expected_mismatch. New columns go at the end.
create or replace view public.v_cash_day
with (security_invoker = true) as
select d.org_id,
       d.id as cash_day_id,
       d.opening_minor,
       coalesce((select sum(p.amount_minor) from public.payments p
                 join public.payment_methods m on m.id = p.payment_method_id
                 where p.cash_day_id = d.id and m.kind = 'cash' and p.amount_minor > 0), 0)::bigint as cash_in_minor,
       coalesce((select sum(p.amount_minor) from public.payments p
                 join public.payment_methods m on m.id = p.payment_method_id
                 where p.cash_day_id = d.id and m.kind = 'cash' and p.amount_minor < 0), 0)::bigint as cash_out_minor,
       coalesce((select sum(t.amount_minor) from public.cash_transfers t
                 where t.cash_day_id = d.id), 0)::bigint as transfers_minor,
       (d.opening_minor
        + coalesce((select sum(p.amount_minor) from public.payments p
                    join public.payment_methods m on m.id = p.payment_method_id
                    where p.cash_day_id = d.id and m.kind = 'cash'), 0)
        - coalesce((select sum(t.amount_minor) from public.cash_transfers t where t.cash_day_id = d.id), 0)
        - coalesce((select sum(e.amount_minor) from public.expenses e where e.cash_day_id = d.id), 0))::bigint
         as expected_minor,
       exists (select 1 from public.cash_day_closings c where c.cash_day_id = d.id) as closed,
       coalesce((select sum(e.amount_minor) from public.expenses e where e.cash_day_id = d.id), 0)::bigint
         as expenses_minor
from public.cash_days d;

create or replace view public.v_cash_day_late
with (security_invoker = true) as
select p.org_id, p.cash_day_id, 'payments'::text as entity, p.id as entity_id
from public.payments p join public.cash_day_closings c on c.cash_day_id = p.cash_day_id
where p.server_received_at > c.server_received_at
union all
select t.org_id, t.cash_day_id, 'cash_transfers'::text, t.id
from public.cash_transfers t join public.cash_day_closings c on c.cash_day_id = t.cash_day_id
where t.server_received_at > c.server_received_at
union all
select e.org_id, e.cash_day_id, 'expenses'::text, e.id
from public.expenses e join public.cash_day_closings c on c.cash_day_id = e.cash_day_id
where e.server_received_at > c.server_received_at;
