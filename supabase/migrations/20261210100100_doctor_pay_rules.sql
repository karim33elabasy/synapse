-- Doctor pay and reports (specs/015, P2): permissions, limits, approvals, review flags, record_doctor_money,
-- record_doctor_earnings and the cash views.
--
-- Permissions: doctors.manage (exists: arrangements, adjustments, advances), doctors.pay (payouts; needs
-- cash.manage) and reports.view (the Reports tab). Role limit max_doctor_payout_minor (0/null = no limit).
-- record_doctor_money(p_row) writes one payout, advance or adjustment: insert-only, idempotent on id, never
-- refuses a member's well-formed row for a business rule; it keeps the row and writes review_flags (entity
-- doctor_money). record_doctor_earnings(p_rows) inserts one source's earnings rows (insert-only, idempotent).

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
    ('doctors.pay', 'cash', array['cash.manage'], false),
    ('settings.clinic', 'setup', array[]::text[], true),
    ('catalog.manage', 'setup', array[]::text[], false),
    ('doctors.manage', 'setup', array[]::text[], false),
    ('tasks.manage', 'staff', array[]::text[], false),
    ('staff.manage', 'staff', array[]::text[], true),
    ('devices.register', 'staff', array[]::text[], true),
    ('sync.discard', 'staff', array[]::text[], true),
    ('admin.approve_requests', 'approvals', array['billing.collect'], true),
    ('admin.view_audit_log', 'approvals', array[]::text[], true),
    ('reports.view', 'reports', array[]::text[], true)
  ) as t(key, group_key, requires, is_sensitive)
$$;

-- 2. Role presets: the accountant gets all three; the branch manager doctors.pay and reports.view;
--    reception and the cashier doctors.pay.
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
           "cash.manage": true, "doctors.absence": true, "expenses.record": true, "doctors.pay": true}'::jsonb
  union all
  select 'accountant', 'accountant', true,
         '{"patients.view": true, "billing.review": true, "cash.manage": true, "cash.oversee": true,
           "admin.view_audit_log": true, "expenses.record": true, "expenses.manage": true,
           "doctors.manage": true, "doctors.pay": true, "reports.view": true}'::jsonb
  union all
  select 'branch_manager', 'branch_manager', true,
         '{"patients.view": true, "patients.create": true, "patients.edit": true,
           "patients.alerts.view": true, "patients.merge": true,
           "appointments.manage": true, "queue.manage": true, "visits.record": true,
           "billing.collect": true, "billing.void": true, "billing.refund": true, "billing.review": true,
           "cash.manage": true, "admin.approve_requests": true, "admin.view_audit_log": true,
           "booking.settings": true, "tasks.manage": true, "doctors.absence": true, "expenses.record": true,
           "doctors.pay": true, "reports.view": true}'::jsonb
  union all
  select 'doctor', 'doctor', true,
         '{"room.use": true, "visits.record": true, "patients.view": true, "patients.alerts.view": true}'::jsonb
  union all
  select 'room_assistant', 'room_assistant', false,
         '{"patients.view": true, "patients.create": true, "queue.manage": true, "visits.record": true}'::jsonb
  union all
  select 'cashier', 'cashier', false,
         '{"patients.view": true, "billing.collect": true, "cash.manage": true, "expenses.record": true,
           "doctors.pay": true}'::jsonb
$$;
revoke all on function public.role_templates() from public, anon, authenticated;

create or replace function public.role_template_limits(p_key text)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select case p_key
    when 'owner' then '{"max_discount_pct":100,"edit_days_back":null,"branch_ids":"all","can_approve_up_to_pct":100,"max_expense_minor":0,"max_doctor_payout_minor":0}'::jsonb
    when 'branch_manager' then '{"max_discount_pct":20,"edit_days_back":7,"branch_ids":"all","can_approve_up_to_pct":20,"max_expense_minor":200000,"max_doctor_payout_minor":0}'::jsonb
    when 'receptionist' then '{"max_discount_pct":5,"edit_days_back":0,"branch_ids":"all","can_approve_up_to_pct":0,"max_expense_minor":50000,"max_doctor_payout_minor":0}'::jsonb
    when 'accountant' then '{"max_discount_pct":0,"edit_days_back":7,"branch_ids":"all","can_approve_up_to_pct":0,"max_expense_minor":0,"max_doctor_payout_minor":0}'::jsonb
    when 'cashier' then '{"max_discount_pct":10,"edit_days_back":0,"branch_ids":"all","can_approve_up_to_pct":0,"max_expense_minor":50000,"max_doctor_payout_minor":0}'::jsonb
    else '{"max_discount_pct":0,"edit_days_back":0,"branch_ids":"all","can_approve_up_to_pct":0}'::jsonb
  end
$$;
revoke all on function public.role_template_limits(text) from public, anon, authenticated;

-- Existing clinics: the preset roles gain the keys they lack (a key the owner already set is kept; doctors.pay
-- only where cash.manage is on) and the limit; the owner gets all three.
update public.roles r
   set permissions = r.permissions
                     || coalesce((select jsonb_object_agg(k, true) from jsonb_object_keys(t.permissions) k
                                  where k in ('doctors.manage', 'doctors.pay', 'reports.view')
                                    and not r.permissions ? k
                                    and (k <> 'doctors.pay' or r.permissions ->> 'cash.manage' = 'true')),
                                 '{}'::jsonb),
       limits = case when r.limits ? 'max_doctor_payout_minor' then r.limits
                     else r.limits || jsonb_build_object('max_doctor_payout_minor',
                            public.role_template_limits(r.key) -> 'max_doctor_payout_minor') end
  from public.role_templates() t
 where t.key = r.key and r.key is not null
   and public.role_template_limits(r.key) ? 'max_doctor_payout_minor';
update public.roles r
   set permissions = r.permissions || '{"doctors.manage": true, "doctors.pay": true, "reports.view": true}'::jsonb
 where r.key = 'owner';

-- 3. Limits: max_doctor_payout_minor is validated, and set_role_money accepts it and the three keys.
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
    and (not p ? 'max_doctor_payout_minor' or jsonb_typeof(p -> 'max_doctor_payout_minor') = 'null'
         or (jsonb_typeof(p -> 'max_doctor_payout_minor') = 'number'
             and (p ->> 'max_doctor_payout_minor') ~ '^[0-9]{1,13}$'))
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
  v_new constant text := $a$    elsif v_key in ('doctors.manage', 'doctors.pay', 'reports.view') then
      if jsonb_typeof(p_patch -> v_key) <> 'boolean' then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
      v_keys := array_remove(v_keys, v_key);
      if (p_patch ->> v_key) = 'true' then
        v_keys := v_keys || v_key;
      end if;
    elsif v_key = 'max_doctor_payout_minor' then
      if jsonb_typeof(p_patch -> v_key) not in ('number', 'null')
         or (jsonb_typeof(p_patch -> v_key) = 'number' and (p_patch ->> v_key) !~ '^[0-9]{1,13}$') then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
      v_limits := v_limits || jsonb_build_object('max_doctor_payout_minor',
                    case when jsonb_typeof(p_patch -> v_key) = 'null' then '0'::jsonb else p_patch -> v_key end);
    elsif v_key = 'max_discount_pct' then$a$;
begin
  if v_def like '%max_doctor_payout_minor%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'set_role_money anchor not found exactly once (doctor pay)';
  end if;
  -- The limit branches built `case ... then 0 else p_patch -> v_key end` (integer vs jsonb: every call with a
  -- limit failed with 42804). All of them now use a jsonb zero.
  execute replace(replace(v_def, v_anchor, v_new),
                  $a$then 0 else p_patch -> v_key end$a$, $a$then '0'::jsonb else p_patch -> v_key end$a$);
end;
$mig$;

-- 4. Approvals: kind doctor_advance (an amount is required); review flags: entity doctor_money and the rule
--    over_payout_limit (no_permission, account_not_allowed, late_entry, member_disabled, licence_expired and
--    bad_reversal exist; they are listed so a missing one is added too).
do $do$
declare
  v_name text;
  v_def text;
  v_vals text[];
  v_add text[];
  r record;
begin
  for r in
    select * from (values
      ('approvals', 'approvals_kind_check', 'kind', array['doctor_advance']),
      ('review_flags', null, 'entity', array['doctor_money']),
      ('review_flags', null, 'reversing_entity', array['doctor_money']),
      ('review_flags', 'review_flags_rule_check', 'rule',
       array['over_payout_limit', 'no_permission', 'account_not_allowed', 'late_entry', 'member_disabled',
             'licence_expired', 'bad_reversal'])
    ) as t(tbl, cname, col, additions)
  loop
    v_name := null;
    if r.cname is not null then
      v_name := r.cname;
    else
      select c.conname into v_name from pg_constraint c
      where c.conrelid = ('public.' || r.tbl)::regclass and c.contype = 'c'
        and pg_get_constraintdef(c.oid) ~ ('^CHECK \(\(' || r.col || ' = ANY');
    end if;
    v_def := null;
    select pg_get_constraintdef(c.oid) into v_def from pg_constraint c
    where c.conrelid = ('public.' || r.tbl)::regclass and c.conname = v_name;
    if v_def is null then
      raise exception '% check on %.% not found', v_name, r.tbl, r.col;
    end if;
    -- Either '{a,b}'::text[] (tried first) or ARRAY['a'::text, ...].
    v_vals := string_to_array(substring(v_def from '''\{([^}]*)\}'''), ',');
    if v_vals is null then
      select array_agg(m[1]) into v_vals from regexp_matches(v_def, '''([^'']+)''::text', 'g') as m;
    end if;
    if v_vals is null or array_length(v_vals, 1) < 2 then
      raise exception '% not readable', v_name;
    end if;
    v_add := null;
    select array_agg(a) into v_add from unnest(r.additions) a where not (a = any (v_vals));
    if v_add is not null then
      execute format('alter table public.%I drop constraint %I', r.tbl, v_name);
      execute format('alter table public.%I add constraint %I check (%I = any (%L::text[]))',
                     r.tbl, v_name, r.col, v_vals || v_add);
    end if;
  end loop;

  select pg_get_constraintdef(c.oid) into v_def from pg_constraint c
  where c.conrelid = 'public.approvals'::regclass and c.conname = 'approvals_amount_kind';
  if v_def is not null and v_def not like '%doctor_advance%' then
    alter table public.approvals drop constraint approvals_amount_kind;
    alter table public.approvals add constraint approvals_amount_kind
      check (kind <> all (array['refund', 'void', 'collect', 'expense', 'doctor_advance']) or amount_minor is not null);
  end if;
end
$do$;

-- 5. record_doctor_money: the only way a payout, advance or adjustment is written.
create or replace function public.record_doctor_money(p_row jsonb)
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
  v_kind text;
  v_amount bigint;
  v_withholding bigint;
  v_instalments integer;
  v_doctor uuid;
  v_branch uuid;
  v_account_id uuid;
  v_period_to date;
  v_paid_at date;
  v_created_at timestamptz;
  v_reason text;
  v_account public.cash_accounts;
  v_day public.cash_days;
  v_target public.doctor_money;
  v_reverses uuid;
  v_is_reversal boolean := false;
  v_appr public.approvals;
  v_approval uuid;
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
    v_author := (p_row ->> 'created_by')::uuid;
    v_kind := p_row ->> 'kind';
    v_amount := (p_row ->> 'amount_minor')::bigint;
    v_withholding := coalesce(nullif(p_row ->> 'withholding_minor', '')::bigint, 0);
    v_instalments := coalesce(nullif(p_row ->> 'instalments', '')::integer, 1);
    v_doctor := (p_row ->> 'doctor_id')::uuid;
    v_branch := (p_row ->> 'branch_id')::uuid;
    v_account_id := nullif(p_row ->> 'account_id', '')::uuid;
    v_reverses := nullif(p_row ->> 'reverses_id', '')::uuid;
    v_approval := nullif(p_row ->> 'approval_id', '')::uuid;
    v_device := nullif(p_row ->> 'device_id', '')::uuid;
    v_period_to := nullif(p_row ->> 'period_to', '')::date;
    v_paid_at := nullif(p_row ->> 'paid_at', '')::date;
    v_created_at := coalesce(nullif(p_row ->> 'created_at', '')::timestamptz, now());
  exception when invalid_text_representation or numeric_value_out_of_range or invalid_datetime_format
                  or datetime_field_overflow then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'id';
  end;
  if v_id is null or v_org is null or v_author is null or v_doctor is null or v_branch is null
     or v_amount is null or v_amount = 0 or v_kind is null or v_kind not in ('payout', 'advance', 'adjustment') then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'id';
  end if;

  -- Uploading the same row twice has no effect (Constitution III).
  if exists (select 1 from public.doctor_money m where m.id = v_id) then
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
  if not exists (select 1 from public.doctors d where d.id = v_doctor and d.org_id = v_org)
     or not exists (select 1 from public.branches b where b.id = v_branch and b.org_id = v_org) then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'reference';
  end if;

  v_reason := nullif(left(btrim(coalesce(p_row ->> 'reason', '')), 200), '');
  if v_kind = 'adjustment' then
    -- No money moves: no account, no cash day; a reason is required.
    if v_reason is null then
      raise exception 'bad_row' using errcode = 'P0001', detail = 'reason';
    end if;
    v_account_id := null;
  else
    select * into v_account from public.cash_accounts a where a.id = v_account_id and a.org_id = v_org;
    if v_account.id is null then
      raise exception 'bad_row' using errcode = 'P0001', detail = 'reference';
    end if;
    if v_account.kind = 'drawer' then
      select * into v_day from public.cash_days d
      where d.id = nullif(p_row ->> 'cash_day_id', '')::uuid and d.org_id = v_org;
      if v_day.id is null then
        raise exception 'bad_row' using errcode = 'P0001', detail = 'cash_day';
      end if;
    end if;
  end if;
  if v_kind = 'advance' then
    if v_instalments not between 1 and 24 then
      raise exception 'bad_row' using errcode = 'P0001', detail = 'instalments';
    end if;
  else
    v_instalments := 1;
  end if;

  -- A reversal: the negative of one row of the same kind, with a reason; it carries the original's withholding.
  if v_reverses is not null then
    v_is_reversal := true;
    select * into v_target from public.doctor_money m where m.id = v_reverses and m.org_id = v_org;
    if v_target.id is null or v_target.kind <> v_kind or v_amount <> -v_target.amount_minor or v_reason is null then
      raise exception 'bad_row' using errcode = 'P0001', detail = 'reversal';
    end if;
    v_withholding := v_target.withholding_minor;
    if v_target.reverses_id is not null
       or exists (select 1 from public.doctor_money m where m.reverses_id = v_reverses) then
      -- Kept, not linked (one reversal per row), and shown to the owner.
      v_flags := array_append(v_flags, 'bad_reversal');
      v_details := v_details || jsonb_build_object('target', v_reverses);
      v_reverses := null;
    end if;
  else
    if v_kind <> 'adjustment' and v_amount < 0 then
      raise exception 'bad_row' using errcode = 'P0001', detail = 'amount';
    end if;
    if v_withholding < 0 or v_withholding > abs(v_amount) or (v_kind <> 'payout' and v_withholding <> 0) then
      raise exception 'bad_row' using errcode = 'P0001', detail = 'withholding';
    end if;
  end if;

  -- Rules the server checks again; a broken one keeps the row and flags it.
  if not coalesce(v_active, false) then
    v_flags := array_append(v_flags, 'member_disabled');
  end if;
  if not public._licence_can_write(v_org, v_created_at) then
    v_flags := array_append(v_flags, 'licence_expired');
  end if;
  if v_role_key is distinct from 'owner' then
    if v_is_reversal then
      -- doctors.manage, or the member who paid it, the same day, with doctors.pay.
      v_today := (now() at time zone coalesce((select o.timezone from public.organizations o where o.id = v_org),
                                              'Africa/Cairo'))::date;
      if coalesce(v_perms ->> 'doctors.manage', '') <> 'true'
         and not (v_target.kind = 'payout' and v_target.created_by = v_author and v_target.paid_at = v_today
                  and coalesce(v_perms ->> 'doctors.pay', '') = 'true') then
        v_flags := array_append(v_flags, 'no_permission');
      end if;
    elsif v_kind = 'payout' then
      if coalesce(v_perms ->> 'doctors.pay', '') <> 'true' then
        v_flags := array_append(v_flags, 'no_permission');
      end if;
    elsif coalesce(v_perms ->> 'doctors.manage', '') <> 'true' then
      -- An advance by a member without doctors.manage needs an approved doctor_advance approval for it.
      if v_kind = 'advance' then
        select * into v_appr from public.approvals a where a.id = v_approval and a.org_id = v_org;
      end if;
      if v_kind <> 'advance' or v_appr.id is null or v_appr.kind <> 'doctor_advance' or v_appr.status <> 'approved'
         or v_appr.entity_id <> v_id or coalesce(v_appr.amount_minor, 0) < v_amount
         or not exists (select 1 from public.members m join public.roles r on r.id = m.role_id
                        where m.id = v_appr.decided_by and m.org_id = v_org
                          and (r.key = 'owner' or r.permissions ->> 'doctors.manage' = 'true')) then
        v_flags := array_append(v_flags, 'no_permission');
      end if;
    end if;
    if v_account.id is not null and coalesce(v_perms ->> 'cash.oversee', '') <> 'true' then
      if v_account.kind <> 'drawer'
         or (v_account.device_id is not null and v_device is not null and v_account.device_id <> v_device) then
        v_flags := array_append(v_flags, 'account_not_allowed');
      end if;
    end if;
    if v_kind = 'payout' and v_amount > 0 then
      v_limit := nullif(nullif(v_limits ->> 'max_doctor_payout_minor', ''), '0')::bigint;
      if v_limit is not null and v_amount > v_limit then
        v_flags := array_append(v_flags, 'over_payout_limit');
        v_details := v_details || jsonb_build_object('limit_minor', v_limit);
      end if;
    end if;
  end if;
  if v_day.id is not null and exists (select 1 from public.cash_day_closings c where c.cash_day_id = v_day.id) then
    v_flags := array_append(v_flags, 'late_entry');
  end if;
  if v_paid_at is null then
    v_paid_at := (now() at time zone coalesce((select o.timezone from public.organizations o where o.id = v_org),
                                              'Africa/Cairo'))::date;
  end if;

  insert into public.doctor_money (id, org_id, doctor_id, branch_id, kind, amount_minor, withholding_minor, currency,
                                   account_id, cash_day_id, instalments, reason, period_to, reverses_id, approval_id,
                                   paid_at, created_at, created_by, device_id)
  values (v_id, v_org, v_doctor, v_branch, v_kind, v_amount, v_withholding, v_currency,
          v_account.id, case when v_account.kind = 'drawer' then v_day.id end, v_instalments,
          case when v_kind = 'adjustment' or v_is_reversal then v_reason end,
          v_period_to, v_reverses,
          case when exists (select 1 from public.approvals a where a.id = v_approval and a.org_id = v_org)
               then v_approval end,
          v_paid_at, v_created_at, v_author,
          case when exists (select 1 from public.devices d where d.id = v_device and d.org_id = v_org)
               then v_device end);

  foreach f in array v_flags loop
    insert into public.review_flags (org_id, entity, entity_id, rule, details)
    values (v_org, 'doctor_money', v_id, f,
            v_details || jsonb_build_object('member_id', v_author, 'amount_minor', v_amount, 'kind', v_kind,
                                            'doctor_id', v_doctor))
    on conflict do nothing;
  end loop;

  return jsonb_build_object('id', v_id, 'flags', to_jsonb(v_flags));
end;
$$;

revoke all on function public.record_doctor_money(jsonb) from public, anon;
grant execute on function public.record_doctor_money(jsonb) to authenticated;

-- 6. record_doctor_earnings: one source's earnings rows (a payment, refund, credit use, invoice, void, shift
--    mark, linked bill or backfill). The shares were worked out on the PC under the plan it had, so no
--    business rule refuses a row; only a malformed row or another clinic's reference is bad_row (the whole
--    batch then stays out). The same id again is skipped.
create or replace function public.record_doctor_earnings(p_rows jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  r jsonb;
  v_id uuid;
  v_org uuid;
  v_author uuid;
  v_user uuid;
  v_doctor uuid;
  v_branch uuid;
  v_earned date;
  v_source text;
  v_source_id uuid;
  v_line uuid;
  v_role text;
  v_base bigint;
  v_cost bigint;
  v_fee bigint;
  v_discount bigint;
  v_rule text;
  v_rate_kind text;
  v_rate_value bigint;
  v_plan uuid;
  v_share bigint;
  v_created_at timestamptz;
  v_device uuid;
  v_ok boolean;
  v_n integer;
  v_ids jsonb := '[]'::jsonb;
  v_dups jsonb := '[]'::jsonb;
begin
  if p_rows is null or jsonb_typeof(p_rows) <> 'array' or jsonb_array_length(p_rows) = 0 then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'rows';
  end if;

  for r in select e.value from jsonb_array_elements(p_rows) as e loop
    if jsonb_typeof(r) <> 'object' then
      raise exception 'bad_row' using errcode = 'P0001', detail = 'row';
    end if;
    begin
      v_id := (r ->> 'id')::uuid;
      v_org := (r ->> 'org_id')::uuid;
      v_author := (r ->> 'created_by')::uuid;
      v_doctor := (r ->> 'doctor_id')::uuid;
      v_branch := (r ->> 'branch_id')::uuid;
      v_earned := (r ->> 'earned_on')::date;
      v_source := r ->> 'source';
      v_source_id := (r ->> 'source_id')::uuid;
      v_line := nullif(r ->> 'invoice_line_id', '')::uuid;
      v_role := coalesce(nullif(r ->> 'role', ''), 'doctor');
      v_base := coalesce(nullif(r ->> 'base_minor', '')::bigint, 0);
      v_cost := coalesce(nullif(r ->> 'cost_minor', '')::bigint, 0);
      v_fee := coalesce(nullif(r ->> 'fee_minor', '')::bigint, 0);
      v_discount := coalesce(nullif(r ->> 'discount_minor', '')::bigint, 0);
      v_rule := nullif(r ->> 'rule_source', '');
      v_rate_kind := nullif(r ->> 'rate_kind', '');
      v_rate_value := nullif(r ->> 'rate_value', '')::bigint;
      v_plan := nullif(r ->> 'plan_id', '')::uuid;
      v_share := (r ->> 'share_minor')::bigint;
      v_created_at := coalesce(nullif(r ->> 'created_at', '')::timestamptz, now());
      v_device := nullif(r ->> 'device_id', '')::uuid;
    exception when invalid_text_representation or numeric_value_out_of_range or invalid_datetime_format
                    or datetime_field_overflow then
      raise exception 'bad_row' using errcode = 'P0001', detail = 'id';
    end;
    if v_id is null or v_org is null or v_author is null or v_doctor is null or v_branch is null
       or v_earned is null or v_source_id is null or v_share is null then
      raise exception 'bad_row' using errcode = 'P0001', detail = 'id';
    end if;

    v_user := null;
    select m.user_id into v_user from public.members m where m.id = v_author and m.org_id = v_org;
    if v_user is distinct from (select auth.uid()) then
      raise exception 'not_author' using errcode = 'P0001';
    end if;

    if exists (select 1 from public.doctor_earnings x where x.id = v_id) then
      v_dups := v_dups || to_jsonb(v_id);
      continue;
    end if;

    if v_source is null
       or v_source not in ('payment', 'refund', 'credit_use', 'invoice', 'void', 'shift', 'cost_link', 'backfill')
       or v_role not in ('doctor', 'assistant')
       or (v_rule is not null and v_rule not in ('service', 'category', 'branch', 'plan', 'shift'))
       or (v_rate_kind is not null and v_rate_kind not in ('percent', 'amount'))
       or v_cost < 0 or v_fee < 0 or v_discount < 0 then
      raise exception 'bad_row' using errcode = 'P0001', detail = 'value';
    end if;

    v_ok := case v_source
      when 'payment' then exists (select 1 from public.payments p where p.id = v_source_id and p.org_id = v_org)
      when 'refund' then exists (select 1 from public.payments p where p.id = v_source_id and p.org_id = v_org)
      when 'credit_use' then exists (select 1 from public.payments p where p.id = v_source_id and p.org_id = v_org)
      when 'invoice' then exists (select 1 from public.invoices i where i.id = v_source_id and i.org_id = v_org)
      when 'void' then exists (select 1 from public.invoice_voids v where v.id = v_source_id and v.org_id = v_org)
      when 'shift' then exists (select 1 from public.doctor_shifts_worked s
                                where s.id = v_source_id and s.org_id = v_org)
      when 'cost_link' then exists (select 1 from public.expenses x where x.id = v_source_id and x.org_id = v_org)
      when 'backfill' then exists (select 1 from public.payments p where p.id = v_source_id and p.org_id = v_org)
                           or exists (select 1 from public.invoices i where i.id = v_source_id and i.org_id = v_org)
      else false end;
    if not v_ok
       or not exists (select 1 from public.doctors d where d.id = v_doctor and d.org_id = v_org)
       or not exists (select 1 from public.branches b where b.id = v_branch and b.org_id = v_org)
       or (v_line is not null
           and not exists (select 1 from public.invoice_lines l where l.id = v_line and l.org_id = v_org))
       or (v_plan is not null
           and not exists (select 1 from public.doctor_pay_plans p where p.id = v_plan and p.org_id = v_org)) then
      raise exception 'bad_row' using errcode = 'P0001', detail = 'reference';
    end if;

    insert into public.doctor_earnings (id, org_id, doctor_id, branch_id, earned_on, source, source_id,
                                        invoice_line_id, role, base_minor, cost_minor, fee_minor, discount_minor,
                                        rule_source, rate_kind, rate_value, plan_id, share_minor, created_at,
                                        created_by, device_id)
    values (v_id, v_org, v_doctor, v_branch, v_earned, v_source, v_source_id, v_line, v_role, v_base, v_cost, v_fee,
            v_discount, v_rule, v_rate_kind, v_rate_value, v_plan, v_share, v_created_at, v_author,
            case when exists (select 1 from public.devices d where d.id = v_device and d.org_id = v_org)
                 then v_device end)
    on conflict (id) do nothing;
    get diagnostics v_n = row_count;
    if v_n = 0 then
      v_dups := v_dups || to_jsonb(v_id);
    else
      v_ids := v_ids || to_jsonb(v_id);
    end if;
  end loop;

  return jsonb_build_object('ids', v_ids, 'duplicates', v_dups);
end;
$$;

revoke all on function public.record_doctor_earnings(jsonb) from public, anon;
grant execute on function public.record_doctor_earnings(jsonb) to authenticated;

-- 7. decide_review_flag: a doctor_money row is reversed by its reversing row (made first on the PC).
do $mig$
declare
  v_def text := pg_get_functiondef('public.decide_review_flag(uuid,text,text,text,uuid)'::regprocedure);
  v_anchor constant text := $a$    elsif p_reversing_entity = 'cash_transfers' then$a$;
  v_new constant text := $a$    elsif p_reversing_entity = 'doctor_money' then
      select exists (select 1 from public.doctor_money m
        where m.id = p_reversing_id and m.org_id = v_flag.org_id
          and m.reverses_id = v_flag.entity_id) into v_ok;
    elsif p_reversing_entity = 'cash_transfers' then$a$;
begin
  if v_def like '%p_reversing_entity = ''doctor_money''%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'decide_review_flag anchor not found exactly once (doctor pay)';
  end if;
  execute replace(v_def, v_anchor, v_new);
end;
$mig$;

-- 8. set_clinic_rules: the reasons list doctor_adjust.
do $mig$
declare
  v_def text := pg_get_functiondef('public.set_clinic_rules(uuid,jsonb)'::regprocedure);
  v_anchor constant text := $a$if v_list not in ('move', 'cancel', 'discount', 'void', 'refund', 'expense_reverse') or$a$;
  v_new constant text := $a$if v_list not in ('move', 'cancel', 'discount', 'void', 'refund', 'expense_reverse', 'doctor_adjust') or$a$;
begin
  if v_def like '%''doctor_adjust''%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'set_clinic_rules anchor not found exactly once (doctor pay)';
  end if;
  execute replace(v_def, v_anchor, v_new);
end;
$mig$;

-- 9. record_expense keeps the invoice line a lab bill is for (research R5); another clinic's line is dropped.
do $mig$
declare
  v_def text := pg_get_functiondef('public.record_expense(jsonb)'::regprocedure);
  v_new text := v_def;
  pairs text[][] := array[
    array[$a$                               created_at, created_by, device_id)$a$,
          $a$                               created_at, created_by, device_id, invoice_line_id)$a$],
    array[$a$          coalesce((p_row ->> 'created_at')::timestamptz, now()), v_author, v_device);$a$,
          $a$          coalesce((p_row ->> 'created_at')::timestamptz, now()), v_author, v_device,
          case when exists (select 1 from public.invoice_lines l
                            where l.id = nullif(p_row ->> 'invoice_line_id', '')::uuid and l.org_id = v_org)
               then nullif(p_row ->> 'invoice_line_id', '')::uuid end);$a$]
  ];
  i int;
begin
  if v_def like '%invoice_line_id%' then
    return;
  end if;
  for i in 1 .. array_length(pairs, 1) loop
    if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
      raise exception 'record_expense anchor % not found exactly once (doctor pay)', i;
    end if;
    v_new := replace(v_new, pairs[i][1], pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;

revoke all on function public.record_expense(jsonb) from public, anon;
grant execute on function public.record_expense(jsonb) to authenticated;

-- 10. The cash day on the server counts drawer doctor money too (the PC's cash_sql.dart is the same): the cash
--     that left the drawer is amount - withholding (a reversal brings it back). New columns go at the end.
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
        - coalesce((select sum(e.amount_minor) from public.expenses e where e.cash_day_id = d.id), 0)
        - coalesce((select sum(case when dm.amount_minor > 0 then dm.amount_minor - dm.withholding_minor
                                    else dm.amount_minor + dm.withholding_minor end)
                    from public.doctor_money dm where dm.cash_day_id = d.id), 0))::bigint
         as expected_minor,
       exists (select 1 from public.cash_day_closings c where c.cash_day_id = d.id) as closed,
       coalesce((select sum(e.amount_minor) from public.expenses e where e.cash_day_id = d.id), 0)::bigint
         as expenses_minor,
       coalesce((select sum(case when dm.amount_minor > 0 then dm.amount_minor - dm.withholding_minor
                                 else dm.amount_minor + dm.withholding_minor end)
                 from public.doctor_money dm where dm.cash_day_id = d.id), 0)::bigint
         as doctor_payouts_minor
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
where e.server_received_at > c.server_received_at
union all
select dm.org_id, dm.cash_day_id, 'doctor_money'::text, dm.id
from public.doctor_money dm join public.cash_day_closings c on c.cash_day_id = dm.cash_day_id
where dm.server_received_at > c.server_received_at;
