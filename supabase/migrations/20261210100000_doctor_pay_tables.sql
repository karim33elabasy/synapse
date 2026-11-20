-- Doctor pay and reports (specs/015, P1): the pay plans, their rules, the shifts attended, the earnings and
-- the doctor money rows; the cost fields on catalog items, the assistant on invoice lines and the line a
-- lab bill is for.
--
-- doctor_pay_plans, doctor_pay_rules and doctor_shifts_worked are settings rows written through merge_row
-- (plans and rules: doctors.manage; shift marks: doctors.pay or queue.manage). doctor_earnings and
-- doctor_money are money rows: insert-only, written only by record_doctor_earnings and record_doctor_money
-- (P2). A doctor_money mistake is a reversing row (reverses_id, one per row).
-- Deterministic ids (the server and every PC make the same id):
--   doctor_shifts_worked: _uuid_v5(org || 'shift_worked|' || doctor || '|' || date || '|' || period_id)
--   doctor_earnings:      _uuid_v5(org || 'earning|' || source_id || '|' || line_id || '|' || role)
-- Guards (BEFORE triggers, P0001, shown in "Needs attention"):
--   plan_period_paid: a plan version dated on or before the doctor's last payout is frozen;
--   invalid_value:    a shift mark on a day the doctor is absent; a rule whose target is not the clinic's.

-- 1. The pay plan (versioned by valid_from).
create table if not exists public.doctor_pay_plans (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  doctor_id          uuid not null,
  valid_from         date not null,
  preset             text not null default 'custom'
                     check (preset in ('per_shift', 'percent', 'percent_after_lab', 'per_visit', 'salary_percent',
                                       'guarantee_percent', 'none', 'custom')),
  basis              text not null default 'collection' check (basis in ('collection', 'production')),
  fixed_kind         text not null default 'none' check (fixed_kind in ('none', 'shift', 'day', 'month')),
  fixed_minor        bigint not null default 0 check (fixed_minor >= 0),
  share_kind         text not null default 'none' check (share_kind in ('none', 'percent', 'amount')),
  share_value        bigint not null default 0 check (share_value >= 0),
  discount_rule      text not null default 'shared' check (discount_rule in ('shared', 'clinic', 'doctor')),
  deduct_external    boolean not null default false,
  card_fee_bp        integer not null default 0 check (card_fee_bp between 0 and 1000),
  guarantee_kind     text not null default 'none' check (guarantee_kind in ('none', 'shift', 'day', 'month')),
  guarantee_minor    bigint not null default 0 check (guarantee_minor >= 0),
  withholding_bp     integer not null default 0 check (withholding_bp between 0 and 5000),
  assist_kind        text not null default 'none' check (assist_kind in ('none', 'percent', 'amount')),
  assist_value       bigint not null default 0 check (assist_value >= 0),
  show_statement     boolean not null default false,
  note               text check (note is null or char_length(note) <= 300),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint doctor_pay_plans_id_org_key unique (id, org_id),
  constraint doctor_pay_plans_share_percent check (share_kind <> 'percent' or share_value <= 10000),
  constraint doctor_pay_plans_assist_percent check (assist_kind <> 'percent' or assist_value <= 10000),
  constraint doctor_pay_plans_guarantee check (guarantee_kind = 'none' or guarantee_minor > 0),
  constraint doctor_pay_plans_fixed check (fixed_kind = 'none' or fixed_minor > 0),
  constraint doctor_pay_plans_doctor_fk foreign key (doctor_id, org_id) references public.doctors (id, org_id)
);
create unique index if not exists doctor_pay_plans_doctor_from_key
  on public.doctor_pay_plans (org_id, doctor_id, valid_from) where deleted_at is null;
create index if not exists doctor_pay_plans_org_doctor_idx on public.doctor_pay_plans (org_id, doctor_id, valid_from);
create index if not exists doctor_pay_plans_doctor_fk_idx on public.doctor_pay_plans (doctor_id, org_id);
create index if not exists doctor_pay_plans_created_by_idx on public.doctor_pay_plans (created_by);
create index if not exists doctor_pay_plans_updated_by_idx on public.doctor_pay_plans (updated_by);
create index if not exists doctor_pay_plans_device_idx on public.doctor_pay_plans (device_id);

-- 2. Overrides per service, category or branch (the most specific wins: service, category, branch, plan).
create table if not exists public.doctor_pay_rules (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  plan_id            uuid not null,
  scope              text not null check (scope in ('service', 'category', 'branch')),
  target_id          uuid not null,
  share_kind         text not null default 'percent' check (share_kind in ('none', 'percent', 'amount')),
  share_value        bigint not null default 0 check (share_value >= 0),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint doctor_pay_rules_id_org_key unique (id, org_id),
  constraint doctor_pay_rules_share_percent check (share_kind <> 'percent' or share_value <= 10000),
  constraint doctor_pay_rules_plan_fk foreign key (plan_id, org_id) references public.doctor_pay_plans (id, org_id)
);
create unique index if not exists doctor_pay_rules_target_key
  on public.doctor_pay_rules (plan_id, scope, target_id) where deleted_at is null;
create index if not exists doctor_pay_rules_plan_fk_idx on public.doctor_pay_rules (plan_id, org_id);
create index if not exists doctor_pay_rules_org_idx on public.doctor_pay_rules (org_id);
create index if not exists doctor_pay_rules_created_by_idx on public.doctor_pay_rules (created_by);
create index if not exists doctor_pay_rules_updated_by_idx on public.doctor_pay_rules (updated_by);
create index if not exists doctor_pay_rules_device_idx on public.doctor_pay_rules (device_id);

-- 3. Shifts attended (one row per doctor, day and period; the id is deterministic).
create table if not exists public.doctor_shifts_worked (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  doctor_id          uuid not null,
  branch_id          uuid not null,
  date               date not null,
  period_id          uuid,
  how                text not null default 'manual' check (how in ('first_patient', 'manual')),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint doctor_shifts_worked_id_org_key unique (id, org_id),
  constraint doctor_shifts_worked_doctor_fk foreign key (doctor_id, org_id) references public.doctors (id, org_id),
  constraint doctor_shifts_worked_branch_fk foreign key (branch_id, org_id) references public.branches (id, org_id),
  constraint doctor_shifts_worked_period_fk foreign key (period_id, org_id)
    references public.doctor_periods (id, org_id)
);
create index if not exists doctor_shifts_worked_org_doctor_date_idx
  on public.doctor_shifts_worked (org_id, doctor_id, date);
create index if not exists doctor_shifts_worked_doctor_fk_idx on public.doctor_shifts_worked (doctor_id, org_id);
create index if not exists doctor_shifts_worked_branch_fk_idx on public.doctor_shifts_worked (branch_id, org_id);
create index if not exists doctor_shifts_worked_period_fk_idx on public.doctor_shifts_worked (period_id, org_id);
create index if not exists doctor_shifts_worked_created_by_idx on public.doctor_shifts_worked (created_by);
create index if not exists doctor_shifts_worked_updated_by_idx on public.doctor_shifts_worked (updated_by);
create index if not exists doctor_shifts_worked_device_idx on public.doctor_shifts_worked (device_id);

-- 4. Earnings (insert-only, record_doctor_earnings): one row per source, line and earner, with the rule used.
create table if not exists public.doctor_earnings (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  doctor_id          uuid not null,
  branch_id          uuid not null,
  earned_on          date not null,
  source             text not null
                     check (source in ('payment', 'refund', 'credit_use', 'invoice', 'void', 'shift', 'cost_link',
                                       'backfill')),
  source_id          uuid not null,
  invoice_line_id    uuid,
  role               text not null default 'doctor' check (role in ('doctor', 'assistant')),
  base_minor         bigint not null default 0,
  cost_minor         bigint not null default 0 check (cost_minor >= 0),
  fee_minor          bigint not null default 0 check (fee_minor >= 0),
  discount_minor     bigint not null default 0 check (discount_minor >= 0),
  rule_source        text check (rule_source is null
                                 or rule_source in ('service', 'category', 'branch', 'plan', 'shift')),
  rate_kind          text check (rate_kind is null or rate_kind in ('percent', 'amount')),
  rate_value         bigint,
  plan_id            uuid,
  share_minor        bigint not null,
  created_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  server_received_at timestamptz not null default now(),
  constraint doctor_earnings_id_org_key unique (id, org_id),
  constraint doctor_earnings_doctor_fk foreign key (doctor_id, org_id) references public.doctors (id, org_id),
  constraint doctor_earnings_branch_fk foreign key (branch_id, org_id) references public.branches (id, org_id),
  constraint doctor_earnings_line_fk foreign key (invoice_line_id, org_id)
    references public.invoice_lines (id, org_id),
  constraint doctor_earnings_plan_fk foreign key (plan_id, org_id) references public.doctor_pay_plans (id, org_id)
);
create index if not exists doctor_earnings_org_doctor_day_idx on public.doctor_earnings (org_id, doctor_id, earned_on);
create index if not exists doctor_earnings_source_idx on public.doctor_earnings (org_id, source_id);
create index if not exists doctor_earnings_doctor_fk_idx on public.doctor_earnings (doctor_id, org_id);
create index if not exists doctor_earnings_branch_fk_idx on public.doctor_earnings (branch_id, org_id);
create index if not exists doctor_earnings_line_fk_idx on public.doctor_earnings (invoice_line_id, org_id);
create index if not exists doctor_earnings_plan_fk_idx on public.doctor_earnings (plan_id, org_id);
create index if not exists doctor_earnings_created_by_idx on public.doctor_earnings (created_by);
create index if not exists doctor_earnings_device_idx on public.doctor_earnings (device_id);

-- 5. Payouts, advances and adjustments (insert-only, record_doctor_money).
--    amount_minor: payout and advance > 0, adjustment <> 0 (+ owed to the doctor, - owed by the doctor),
--    a reversal is the negative of its original (and carries its withholding). A second reversal is kept
--    unlinked with its reason (flagged bad_reversal), so a negative payout/advance needs a link or a reason.
--    Cash that left the drawer = amount_minor - sign(amount_minor) * withholding_minor.
create table if not exists public.doctor_money (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  doctor_id          uuid not null,
  branch_id          uuid not null,
  kind               text not null check (kind in ('payout', 'advance', 'adjustment')),
  amount_minor       bigint not null check (amount_minor <> 0),
  withholding_minor  bigint not null default 0,
  currency           text not null check (currency ~ '^[A-Z]{3}$'),
  account_id         uuid,
  cash_day_id        uuid,
  instalments        smallint not null default 1 check (instalments between 1 and 24),
  reason             text check (reason is null or char_length(reason) <= 200),
  period_to          date,
  reverses_id        uuid,
  approval_id        uuid,
  paid_at            date not null,
  created_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  server_received_at timestamptz not null default now(),
  constraint doctor_money_id_org_key unique (id, org_id),
  constraint doctor_money_withholding check (
    withholding_minor >= 0 and withholding_minor <= abs(amount_minor)
    and (kind = 'payout' or withholding_minor = 0)),
  constraint doctor_money_account_kind check ((kind = 'adjustment') = (account_id is null)),
  constraint doctor_money_cash_day_account check (cash_day_id is null or account_id is not null),
  constraint doctor_money_instalments_kind check (kind = 'advance' or instalments = 1),
  constraint doctor_money_reason check (
    (kind <> 'adjustment' and reverses_id is null) or reason is not null),
  constraint doctor_money_positive_unless_reversal check (
    kind = 'adjustment' or amount_minor > 0 or reverses_id is not null or reason is not null),
  constraint doctor_money_doctor_fk foreign key (doctor_id, org_id) references public.doctors (id, org_id),
  constraint doctor_money_branch_fk foreign key (branch_id, org_id) references public.branches (id, org_id),
  constraint doctor_money_account_fk foreign key (account_id, org_id) references public.cash_accounts (id, org_id),
  constraint doctor_money_cash_day_fk foreign key (cash_day_id, org_id) references public.cash_days (id, org_id),
  constraint doctor_money_reverses_fk foreign key (reverses_id, org_id) references public.doctor_money (id, org_id),
  constraint doctor_money_approval_fk foreign key (approval_id, org_id) references public.approvals (id, org_id)
);
create unique index if not exists doctor_money_reverses_key on public.doctor_money (reverses_id)
  where reverses_id is not null;
create index if not exists doctor_money_org_doctor_paid_idx on public.doctor_money (org_id, doctor_id, paid_at);
create index if not exists doctor_money_doctor_fk_idx on public.doctor_money (doctor_id, org_id);
create index if not exists doctor_money_branch_fk_idx on public.doctor_money (branch_id, org_id);
create index if not exists doctor_money_account_fk_idx on public.doctor_money (account_id, org_id);
create index if not exists doctor_money_cash_day_fk_idx on public.doctor_money (cash_day_id, org_id);
create index if not exists doctor_money_reverses_fk_idx on public.doctor_money (reverses_id, org_id);
create index if not exists doctor_money_approval_fk_idx on public.doctor_money (approval_id, org_id);
create index if not exists doctor_money_created_by_idx on public.doctor_money (created_by);
create index if not exists doctor_money_device_idx on public.doctor_money (device_id);

do $do$
declare
  t text;
begin
  foreach t in array array['doctor_pay_plans', 'doctor_pay_rules', 'doctor_shifts_worked', 'doctor_earnings',
                           'doctor_money'] loop
    execute format('drop trigger if exists %I on public.%I', t || '_stamp', t);
    execute format('create trigger %I before insert or update on public.%I
                    for each row execute function public.stamp_server_received_at()', t || '_stamp', t);
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists %I on public.%I', t || '_select', t);
    execute format('create policy %I on public.%I for select to authenticated
                    using (org_id in (select public.my_org_ids()))', t || '_select', t);
    if not exists (select 1 from pg_publication_tables
                   where pubname = 'powersync' and schemaname = 'public' and tablename = t) then
      execute format('alter publication powersync add table public.%I', t);
    end if;
  end loop;
end
$do$;
-- No insert/update/delete policies: plans, rules and shift marks through merge_row, earnings through
-- record_doctor_earnings, money through record_doctor_money.

-- Earnings and money rows never change (corrected by new rows).
drop trigger if exists doctor_earnings_insert_only on public.doctor_earnings;
create trigger doctor_earnings_insert_only before update or delete on public.doctor_earnings
  for each row execute function public.forbid_change();
drop trigger if exists doctor_money_insert_only on public.doctor_money;
create trigger doctor_money_insert_only before update or delete on public.doctor_money
  for each row execute function public.forbid_change();

-- 6. Changed tables.
alter table public.catalog_items
  add column if not exists cost_kind text not null default 'none' check (cost_kind in ('none', 'fixed', 'percent')),
  add column if not exists cost_value bigint not null default 0 check (cost_value >= 0);
do $do$
begin
  if not exists (select 1 from pg_constraint where conrelid = 'public.catalog_items'::regclass
                 and conname = 'catalog_items_cost_percent') then
    alter table public.catalog_items add constraint catalog_items_cost_percent
      check (cost_kind <> 'percent' or cost_value <= 10000);
  end if;
end
$do$;

alter table public.invoice_lines add column if not exists assistant_id uuid;
do $do$
begin
  if not exists (select 1 from pg_constraint where conrelid = 'public.invoice_lines'::regclass
                 and conname = 'invoice_lines_assistant_fk') then
    alter table public.invoice_lines add constraint invoice_lines_assistant_fk
      foreign key (assistant_id, org_id) references public.doctors (id, org_id);
  end if;
end
$do$;
create index if not exists invoice_lines_assistant_fk_idx on public.invoice_lines (assistant_id, org_id);
create index if not exists invoice_lines_doctor_fk_idx on public.invoice_lines (doctor_id, org_id);

alter table public.expenses add column if not exists invoice_line_id uuid;
do $do$
begin
  if not exists (select 1 from pg_constraint where conrelid = 'public.expenses'::regclass
                 and conname = 'expenses_invoice_line_fk') then
    alter table public.expenses add constraint expenses_invoice_line_fk
      foreign key (invoice_line_id, org_id) references public.invoice_lines (id, org_id);
  end if;
end
$do$;
create index if not exists expenses_invoice_line_fk_idx on public.expenses (invoice_line_id, org_id);

-- 7. Guards (BEFORE triggers; merge_row is the only writer of these tables).

-- A plan version dated on or before the doctor's last payout is frozen (research R2): it cannot be added,
-- moved or have its money fields changed. Its note and show_statement stay editable.
create or replace function public._doctor_pay_plans_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_from date;
  v_last date;
begin
  if tg_op = 'UPDATE'
     and (new.doctor_id, new.valid_from, new.preset, new.basis, new.fixed_kind, new.fixed_minor, new.share_kind,
          new.share_value, new.discount_rule, new.deduct_external, new.card_fee_bp, new.guarantee_kind,
          new.guarantee_minor, new.withholding_bp, new.assist_kind, new.assist_value, new.deleted_at)
         is not distinct from
         (old.doctor_id, old.valid_from, old.preset, old.basis, old.fixed_kind, old.fixed_minor, old.share_kind,
          old.share_value, old.discount_rule, old.deduct_external, old.card_fee_bp, old.guarantee_kind,
          old.guarantee_minor, old.withholding_bp, old.assist_kind, old.assist_value, old.deleted_at) then
    return new;
  end if;
  v_from := case when tg_op = 'UPDATE' then least(new.valid_from, old.valid_from) else new.valid_from end;
  select max(m.paid_at) into v_last
  from public.doctor_money m
  where m.org_id = new.org_id and m.doctor_id = new.doctor_id and m.kind = 'payout' and m.amount_minor > 0
    and not exists (select 1 from public.doctor_money r where r.reverses_id = m.id);
  if v_last is not null and v_from <= v_last then
    raise exception 'plan_period_paid' using errcode = 'P0001', detail = v_last::text;
  end if;
  return new;
end;
$$;
revoke all on function public._doctor_pay_plans_guard() from public, anon, authenticated;

drop trigger if exists doctor_pay_plans_guard on public.doctor_pay_plans;
create trigger doctor_pay_plans_guard before insert or update on public.doctor_pay_plans
  for each row execute function public._doctor_pay_plans_guard();

-- A rule's target is the clinic's service, category (department) or branch.
create or replace function public._doctor_pay_rules_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_ok boolean;
begin
  v_ok := case new.scope
            when 'service' then exists (select 1 from public.catalog_items c
                                        where c.id = new.target_id and c.org_id = new.org_id)
            when 'category' then exists (select 1 from public.departments d
                                         where d.id = new.target_id and d.org_id = new.org_id)
            when 'branch' then exists (select 1 from public.branches b
                                       where b.id = new.target_id and b.org_id = new.org_id)
            else false end;
  if not coalesce(v_ok, false) then
    raise exception 'invalid_value' using errcode = 'P0001', detail = 'target_id';
  end if;
  return new;
end;
$$;
revoke all on function public._doctor_pay_rules_guard() from public, anon, authenticated;

drop trigger if exists doctor_pay_rules_guard on public.doctor_pay_rules;
create trigger doctor_pay_rules_guard before insert or update of scope, target_id on public.doctor_pay_rules
  for each row execute function public._doctor_pay_rules_guard();

-- No shift mark on a day the doctor is absent (slice 011 doctor_day_status): absent all day, or, for a
-- mark in a period, absent over the whole period. An undo (deleted_at) always passes.
create or replace function public._doctor_shifts_worked_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_s public.doctor_day_status;
  v_p public.doctor_periods;
  v_starts integer;
  v_ends integer;
begin
  if new.deleted_at is not null then
    return new;
  end if;
  if tg_op = 'UPDATE' and old.deleted_at is null
     and (new.doctor_id, new.branch_id, new.date, new.period_id)
         is not distinct from (old.doctor_id, old.branch_id, old.date, old.period_id) then
    return new;
  end if;
  select * into v_s from public.doctor_day_status s
  where s.org_id = new.org_id and s.doctor_id = new.doctor_id and s.branch_id = new.branch_id
    and s.date = new.date and s.deleted_at is null and s.status = 'absent'
  limit 1;
  if v_s.id is null then
    return new;
  end if;
  if v_s.from_min is null or v_s.to_min is null then
    raise exception 'invalid_value' using errcode = 'P0001', detail = 'absent';
  end if;
  if new.period_id is not null then
    select * into v_p from public.doctor_periods p where p.id = new.period_id and p.org_id = new.org_id;
    if v_p.id is not null then
      v_starts := split_part(v_p.starts, ':', 1)::integer * 60 + split_part(v_p.starts, ':', 2)::integer;
      v_ends := split_part(v_p.ends, ':', 1)::integer * 60 + split_part(v_p.ends, ':', 2)::integer;
      if v_ends <= v_starts then
        v_ends := v_ends + 1440;
      end if;
      if v_s.from_min <= v_starts and v_s.to_min >= least(v_ends, 1440) then
        raise exception 'invalid_value' using errcode = 'P0001', detail = 'absent';
      end if;
    end if;
  end if;
  return new;
end;
$$;
revoke all on function public._doctor_shifts_worked_guard() from public, anon, authenticated;

drop trigger if exists doctor_shifts_worked_guard on public.doctor_shifts_worked;
create trigger doctor_shifts_worked_guard before insert or update on public.doctor_shifts_worked
  for each row execute function public._doctor_shifts_worked_guard();

-- 8. merge_row: the whitelist (plans, rules, shift marks, the cost fields of catalog items) and the
--    permissions (plans and rules: doctors.manage; shift marks: doctors.pay or queue.manage).
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_new text := v_def;
  pairs text[][] := array[
    -- 1. The columns a PC may write.
    array[$a$    when 'expense_categories' then array[$a$,
          $a$    when 'doctor_pay_plans' then array['doctor_id', 'valid_from', 'preset', 'basis', 'fixed_kind',
      'fixed_minor', 'share_kind', 'share_value', 'discount_rule', 'deduct_external', 'card_fee_bp',
      'guarantee_kind', 'guarantee_minor', 'withholding_bp', 'assist_kind', 'assist_value', 'show_statement',
      'note', 'deleted_at', 'updated_at', 'device_id']
    when 'doctor_pay_rules' then array['plan_id', 'scope', 'target_id', 'share_kind', 'share_value',
      'deleted_at', 'updated_at', 'device_id']
    when 'doctor_shifts_worked' then array['doctor_id', 'branch_id', 'date', 'period_id', 'how', 'deleted_at',
      'updated_at', 'device_id']
    when 'expense_categories' then array[$a$],
    -- 2. The cost fields of a catalog item ride on catalog.manage.
    array[$a$    when 'catalog_items' then array['department_id',$a$,
          $a$    when 'catalog_items' then array['cost_kind', 'cost_value', 'department_id',$a$],
    -- 3. The table permissions.
    array[$a$    when p_table in ('expense_categories', 'expense_templates') then 'expenses.manage'$a$,
          $a$    when p_table in ('expense_categories', 'expense_templates') then 'expenses.manage'
    when p_table in ('doctor_pay_plans', 'doctor_pay_rules') then 'doctors.manage'
    when p_table = 'doctor_shifts_worked' then null$a$],
    -- 4. A shift mark: doctors.pay or queue.manage (checked here, then it skips the table permission).
    array[$a$  if p_table in ('approvals', 'staff_tasks', 'money_tasks', 'guide_marks') then$a$,
          $a$  -- specs/015 P1: a shift mark needs doctors.pay or queue.manage.
  if p_table = 'doctor_shifts_worked'
     and not public.has_permission(v_org, 'doctors.pay') and not public.has_permission(v_org, 'queue.manage') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_table in ('approvals', 'staff_tasks', 'money_tasks', 'guide_marks', 'doctor_shifts_worked') then$a$]
  ];
  i int;
begin
  if v_def like '%''doctor_pay_plans''%' then
    return;
  end if;
  for i in 1 .. array_length(pairs, 1) loop
    if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
      raise exception 'merge_row anchor % not found exactly once (doctor pay)', i;
    end if;
    v_new := replace(v_new, pairs[i][1], pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;

revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;
