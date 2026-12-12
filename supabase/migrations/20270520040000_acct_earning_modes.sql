-- Accounts round 4 (specs/032 §E): WHEN a doctor earns on long treatments (orthodontics, implants), as an explicit,
-- owner-configurable earning mode on top of the existing share rules (percent / amount, lab deduction, discounts).
--
--   on_collection  the doctor's share accrues as the patient actually pays (DEFAULT for an instalment agreement)
--   on_invoice     the whole share on the invoice (the clinic finances the instalments)
--   on_step        an amount or a percent of the step's price when a treatment-plan step is marked done,
--                  independent of payments, never above the agreed price of the plan
--   fixed_fee      an outside / visiting doctor: a fixed fee per step and/or per case, no percentage
--
-- Where it is set (most specific wins): the agreement (payment_schedules.earning_mode) -> the treatment plan
-- (treatment_plans.earning_mode) -> the doctor's service / category rule (doctor_pay_rules.earning_mode) -> the
-- doctor (doctor_pay_plans.long_mode) -> the clinic (organizations.settings->>'doctor_long_mode') -> on_collection.
-- A doctor with a fixed fee on a step of the case is paid by fees only in that case (an outside doctor).
-- Ordinary invoices (no agreement, no plan terms) keep the pay plan's basis, unchanged.
--
-- Who computes: the SERVER, for "case" invoices only (an invoice with an agreement, or an invoice of a treatment
-- plan with earning terms). The doctor's cumulative target per invoice line is replayed from the events (invoice,
-- payments, refunds, mode changes, void) and the difference to what is already booked for that line is written as
-- one doctor_earnings row (accrual = 'case'). So it is idempotent (a re-sync adds nothing), exact to the piastre
-- (a fully paid invoice earns exactly the full share), and it corrects any row a PC wrote for the line before it
-- knew of the agreement. Held payments (money_holds) are not in `payments`, so they earn nothing until accepted;
-- accepting inserts the payment and its trigger books the share then.
-- Steps: a trigger on treatment_plan_items books accrual 'step' (on_step) / 'step_fee' (a fixed fee on the step)
-- when a step is done and takes it back when undone; treatment_plans.doctor_fee_minor is booked ('case_fee') when
-- the plan is marked done.
-- Lab cost on on_collection: deducted UP-FRONT from the first collections (the clinic pays the lab before the
-- doctor shares), so the doctor never earns on money that only covered the lab; a fully paid case equals the
-- full share exactly. Vendor-bill corrections (cost_link) stay as they are. Card fees are not deducted on cases.
-- A mode change applies to later events only (earning_mode_changes keeps the audit and the history); switching to
-- on_invoice books the rest of the share at once. Setting the mode when the agreement is made applies from the
-- case's start. Only the owner or doctors.manage sets modes and fees.
-- Additive only (new columns, new table, create or replace, guarded exact-anchor patches; no DROP).

-- 1. Columns.
alter table public.doctor_pay_plans add column if not exists long_mode text;
alter table public.doctor_pay_rules add column if not exists earning_mode text;
alter table public.payment_schedules add column if not exists earning_mode text;
alter table public.treatment_plans add column if not exists earning_mode text;
alter table public.treatment_plans add column if not exists doctor_fee_minor bigint;
alter table public.treatment_plan_items add column if not exists doctor_id uuid;
alter table public.treatment_plan_items add column if not exists doctor_fee_minor bigint;
alter table public.doctor_earnings add column if not exists accrual text;

do $$
declare
  c record;
begin
  for c in select * from (values
      ('doctor_pay_plans', 'doctor_pay_plans_long_mode_check',
       'check (long_mode is null or long_mode in (''on_collection'', ''on_invoice'', ''on_step'', ''fixed_fee''))'),
      ('doctor_pay_rules', 'doctor_pay_rules_earning_mode_check',
       'check (earning_mode is null or earning_mode in (''on_collection'', ''on_invoice'', ''on_step'', ''fixed_fee''))'),
      ('payment_schedules', 'payment_schedules_earning_mode_check',
       'check (earning_mode is null or earning_mode in (''on_collection'', ''on_invoice'', ''on_step'', ''fixed_fee''))'),
      ('treatment_plans', 'treatment_plans_earning_mode_check',
       'check (earning_mode is null or earning_mode in (''on_collection'', ''on_invoice'', ''on_step'', ''fixed_fee''))'),
      ('treatment_plans', 'treatment_plans_doctor_fee_check', 'check (doctor_fee_minor is null or doctor_fee_minor >= 0)'),
      ('treatment_plan_items', 'treatment_plan_items_doctor_fee_check',
       'check (doctor_fee_minor is null or doctor_fee_minor >= 0)'),
      ('treatment_plan_items', 'treatment_plan_items_doctor_fk',
       'foreign key (doctor_id, org_id) references public.doctors (id, org_id)'),
      ('doctor_earnings', 'doctor_earnings_accrual_check',
       'check (accrual is null or accrual in (''case'', ''step'', ''step_fee'', ''case_fee''))')
    ) as v(t, n, d) loop
    if not exists (select 1 from pg_constraint where conname = c.n and conrelid = ('public.' || c.t)::regclass) then
      execute format('alter table public.%I add constraint %I %s', c.t, c.n, c.d);
    end if;
  end loop;
end $$;
create index if not exists treatment_plan_items_doctor_fk_idx on public.treatment_plan_items (doctor_id, org_id);
create index if not exists doctor_earnings_accrual_idx on public.doctor_earnings (org_id, invoice_line_id)
  where accrual is not null;

-- 2. The audit and history of every mode change (owner-readable).
create table if not exists public.earning_mode_changes (
  id          uuid primary key default gen_random_uuid(),
  org_id      uuid not null references public.organizations (id),
  scope       text not null check (scope in ('clinic', 'pay_plan', 'rule', 'schedule', 'treatment_plan')),
  target_id   uuid not null,
  old_mode    text,
  new_mode    text,
  changed_at  timestamptz not null default now(),
  changed_by  uuid references public.members (id),
  created_at  timestamptz not null default now()
);
create index if not exists earning_mode_changes_target_idx on public.earning_mode_changes (target_id, changed_at);
create index if not exists earning_mode_changes_org_idx on public.earning_mode_changes (org_id, changed_at);
create index if not exists earning_mode_changes_by_idx on public.earning_mode_changes (changed_by);
alter table public.earning_mode_changes enable row level security;
revoke all on public.earning_mode_changes from public, anon, authenticated;
grant select on public.earning_mode_changes to authenticated;
do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'earning_mode_changes'
                 and policyname = 'earning_mode_changes_select') then
    create policy earning_mode_changes_select on public.earning_mode_changes for select to authenticated
      using (org_id in (select public.my_org_ids())
             and (public.has_permission(org_id, 'doctors.manage') or public.has_permission(org_id, 'reports.view')));
  end if;
end $$;

create or replace function public._member_of_caller(p_org uuid)
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select m.id from public.members m where m.org_id = p_org and m.user_id = (select auth.uid()) limit 1
$$;
revoke all on function public._member_of_caller(uuid) from public, anon, authenticated;

-- Owner or doctors.manage (the server itself, with no caller, always may).
create or replace function public._may_set_earning_terms(p_org uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select (select auth.uid()) is null or exists (
    select 1 from public.members m join public.roles r on r.id = m.role_id and r.org_id = m.org_id
    where m.org_id = p_org and m.user_id = (select auth.uid()) and m.is_active
      and (r.key = 'owner' or coalesce(r.permissions ->> 'doctors.manage', '') = 'true'))
$$;
revoke all on function public._may_set_earning_terms(uuid) from public, anon, authenticated;

-- Logs a change of the mode column (tg_argv[0] = scope, tg_argv[1] = column). An agreement or a plan made with a
-- mode applies it from the case's start (changed_at = -infinity).
create or replace function public._earning_mode_log()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_new text := to_jsonb(new) ->> tg_argv[1];
  v_old text := case when tg_op = 'UPDATE' then to_jsonb(old) ->> tg_argv[1] end;
begin
  if tg_op = 'INSERT' and v_new is null then
    return null;
  end if;
  if tg_op = 'UPDATE' and v_new is not distinct from v_old then
    return null;
  end if;
  insert into public.earning_mode_changes (org_id, scope, target_id, old_mode, new_mode, changed_at, changed_by)
  values (new.org_id, tg_argv[0], new.id, v_old, v_new,
          case when tg_op = 'INSERT' and tg_argv[0] in ('schedule', 'treatment_plan') then '-infinity'::timestamptz
               else clock_timestamp() end,
          public._member_of_caller(new.org_id));
  return null;
end;
$$;
revoke all on function public._earning_mode_log() from public, anon, authenticated;

create or replace trigger a_earning_mode_log after insert or update of long_mode on public.doctor_pay_plans
  for each row execute function public._earning_mode_log('pay_plan', 'long_mode');
create or replace trigger a_earning_mode_log after insert or update of earning_mode on public.doctor_pay_rules
  for each row execute function public._earning_mode_log('rule', 'earning_mode');
create or replace trigger a_earning_mode_log after insert or update of earning_mode on public.payment_schedules
  for each row execute function public._earning_mode_log('schedule', 'earning_mode');
create or replace trigger a_earning_mode_log after insert or update of earning_mode on public.treatment_plans
  for each row execute function public._earning_mode_log('treatment_plan', 'earning_mode');

-- Only the owner / doctors.manage sets earning terms on a plan or a step (merge_row lets visits.record write the
-- rest of the plan: a doctor never sets his own fee).
create or replace function public._earning_terms_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_changed boolean;
begin
  if tg_table_name = 'treatment_plans' then
    v_changed := case when tg_op = 'INSERT' then new.earning_mode is not null or new.doctor_fee_minor is not null
                 else new.earning_mode is distinct from old.earning_mode
                      or new.doctor_fee_minor is distinct from old.doctor_fee_minor end;
  elsif tg_table_name = 'treatment_plan_items' then
    v_changed := case when tg_op = 'INSERT' then new.doctor_fee_minor is not null
                 else new.doctor_fee_minor is distinct from old.doctor_fee_minor end;
  else
    v_changed := case when tg_op = 'INSERT' then new.earning_mode is not null
                 else new.earning_mode is distinct from old.earning_mode end;
  end if;
  if v_changed and not public._may_set_earning_terms(new.org_id) then
    raise exception 'not_allowed' using errcode = 'P0001', detail = 'earning_terms';
  end if;
  return new;
end;
$$;
revoke all on function public._earning_terms_guard() from public, anon, authenticated;
create or replace trigger earning_terms_guard before insert or update on public.treatment_plans
  for each row execute function public._earning_terms_guard();
create or replace trigger earning_terms_guard before insert or update on public.treatment_plan_items
  for each row execute function public._earning_terms_guard();
create or replace trigger earning_terms_guard before insert or update on public.payment_schedules
  for each row execute function public._earning_terms_guard();

-- 3. The clinic default for long treatments.
create or replace function public.set_doctor_long_mode(p_org uuid, p_mode text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_old text;
begin
  if p_mode is not null and p_mode not in ('on_collection', 'on_invoice', 'on_step', 'fixed_fee') then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'mode';
  end if;
  if (select auth.uid()) is null or not public._may_set_earning_terms(p_org)
     or p_org not in (select public.my_org_ids()) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  select o.settings ->> 'doctor_long_mode' into v_old from public.organizations o where o.id = p_org;
  if v_old is not distinct from p_mode then
    return jsonb_build_object('mode', p_mode);
  end if;
  update public.organizations o
     set settings = case when p_mode is null then o.settings - 'doctor_long_mode'
                         else o.settings || jsonb_build_object('doctor_long_mode', p_mode) end,
         updated_at = now()
   where o.id = p_org;
  insert into public.earning_mode_changes (org_id, scope, target_id, old_mode, new_mode, changed_at, changed_by)
  values (p_org, 'clinic', p_org, v_old, p_mode, clock_timestamp(), public._member_of_caller(p_org));
  return jsonb_build_object('mode', p_mode);
end;
$$;
revoke all on function public.set_doctor_long_mode(uuid, text) from public, anon;
grant execute on function public.set_doctor_long_mode(uuid, text) to authenticated;

-- 4. Arithmetic helpers.
-- Round half up on the size (the Dart PayMath.roundHalfUp).
create or replace function public._rhu(p_num numeric, p_den numeric)
returns bigint
language sql
immutable
set search_path = ''
as $$
  select case when p_den = 0 then 0::bigint
              else (sign(p_num) * floor((2 * abs(p_num) + abs(p_den)) / (2 * abs(p_den))))::bigint end
$$;
revoke all on function public._rhu(numeric, numeric) from public, anon;
grant execute on function public._rhu(numeric, numeric) to authenticated;

-- The doctor's share of a paid part [p_part] of a line of total [p_total] (gross = qty x unit price). The lab cost
-- comes off up-front (the whole cost from the first collections). At p_part = p_total it equals the Dart
-- PayShare.lineShare of the whole line, to the piastre.
create or replace function public._case_share(p_part bigint, p_total bigint, p_gross bigint, p_cost bigint,
                                              p_qty integer, p_kind text, p_value bigint, p_deduct boolean,
                                              p_discount_rule text)
returns bigint
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_gross numeric := greatest(p_gross, p_total);
  v_base numeric;
  v_n numeric;
  v_share bigint;
begin
  if p_part <= 0 or p_total <= 0 or p_kind is null or p_value is null then
    return 0;
  end if;
  if p_kind = 'amount' then
    return public._rhu(p_value::numeric * greatest(p_qty, 1) * p_part, p_total);
  end if;
  v_base := case when p_discount_rule = 'shared' then p_part::numeric
                 else p_part::numeric * v_gross / p_total end;
  v_base := greatest(v_base - case when p_deduct then p_cost else 0 end, 0);
  v_n := v_base * p_value / 10000;
  if p_discount_rule = 'doctor' then
    v_n := v_n - (v_gross - p_total) * p_part / p_total;
  end if;
  v_share := public._rhu(v_n * 100000000, 100000000);
  return greatest(v_share, 0);
end;
$$;
revoke all on function public._case_share(bigint, bigint, bigint, bigint, integer, text, bigint, boolean, text)
  from public, anon;
grant execute on function public._case_share(bigint, bigint, bigint, bigint, integer, text, bigint, boolean, text)
  to authenticated;

-- The clinic day of an instant.
create or replace function public._clinic_day(p_org uuid, p_at timestamptz)
returns date
language sql
stable
security definer
set search_path = ''
as $$
  select (coalesce(p_at, now()) at time zone coalesce((select o.timezone from public.organizations o where o.id = p_org),
                                                      'Africa/Cairo'))::date
$$;
revoke all on function public._clinic_day(uuid, timestamptz) from public, anon, authenticated;

-- A mode setting as it was at [p_at]: the latest change at or before it, else the value before the first later
-- change, else the current value.
create or replace function public._mode_at(p_target uuid, p_current text, p_at timestamptz)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v text;
begin
  if p_target is null then
    return p_current;
  end if;
  select c.new_mode into v from public.earning_mode_changes c
   where c.target_id = p_target and c.changed_at <= p_at order by c.changed_at desc, c.created_at desc limit 1;
  if found then
    return v;
  end if;
  select c.old_mode into v from public.earning_mode_changes c
   where c.target_id = p_target and c.changed_at > p_at order by c.changed_at, c.created_at limit 1;
  if found then
    return v;
  end if;
  return p_current;
end;
$$;
revoke all on function public._mode_at(uuid, text, timestamptz) from public, anon, authenticated;

-- 5. Cases. The agreement and the treatment plan of an invoice (either may be null).
create or replace function public._invoice_case(p_invoice uuid, out schedule_id uuid, out plan_id uuid)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_visit uuid;
begin
  select s.id, s.treatment_plan_id into schedule_id, plan_id from public.payment_schedules s
   where s.invoice_id = p_invoice order by (s.status = 'active') desc, s.created_at desc limit 1;
  if plan_id is null then
    select i.visit_id into v_visit from public.invoices i where i.id = p_invoice;
    if v_visit is not null then
      select t.plan_id into plan_id from public.treatment_plan_items t join public.treatment_plans p on p.id = t.plan_id
       where t.visit_id = v_visit and t.deleted_at is null and p.deleted_at is null limit 1;
    end if;
  end if;
  if schedule_id is null and plan_id is not null then
    select s.id into schedule_id from public.payment_schedules s
     where s.treatment_plan_id = plan_id order by (s.status = 'active') desc, s.created_at desc limit 1;
  end if;
  if schedule_id is null and plan_id is not null and not exists (
       select 1 from public.treatment_plans p where p.id = plan_id
          and (p.earning_mode is not null or p.doctor_fee_minor is not null
               or exists (select 1 from public.treatment_plan_items t
                           where t.plan_id = p.id and t.deleted_at is null and t.doctor_fee_minor is not null))) then
    plan_id := null;
  end if;
end;
$$;
revoke all on function public._invoice_case(uuid) from public, anon, authenticated;

create or replace function public._invoice_is_case(p_invoice uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select c.schedule_id is not null or c.plan_id is not null from public._invoice_case(p_invoice) c
$$;
revoke all on function public._invoice_is_case(uuid) from public, anon, authenticated;

-- The doctor's pay plan in force on a day.
create or replace function public._pay_plan_on(p_doctor uuid, p_day date)
returns public.doctor_pay_plans
language sql
stable
security definer
set search_path = ''
as $$
  select p.* from public.doctor_pay_plans p
   where p.doctor_id = p_doctor and p.deleted_at is null and p.valid_from <= p_day
   order by p.valid_from desc limit 1
$$;
revoke all on function public._pay_plan_on(uuid, date) from public, anon, authenticated;

-- The rate of a doctor for a service under a plan: service, then category, then branch rule, then the plan's share
-- (the Dart PayShare.rateFor). Also gives the rule's earning mode (service, then category).
create or replace function public._pay_rate(p_plan public.doctor_pay_plans, p_role text, p_item uuid,
                                            p_branch uuid, out kind text, out value bigint, out source text,
                                            out rule_mode text, out rule_id uuid)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_cat uuid;
  r record;
begin
  if p_plan.id is null then
    return;
  end if;
  if p_role = 'assistant' then
    if p_plan.assist_kind <> 'none' then
      kind := p_plan.assist_kind; value := p_plan.assist_value; source := 'plan';
    end if;
    return;
  end if;
  select ci.department_id into v_cat from public.catalog_items ci where ci.id = p_item;
  for r in
    select x.* from public.doctor_pay_rules x
     where x.plan_id = p_plan.id and x.deleted_at is null
       and ((x.scope = 'service' and x.target_id = p_item) or (x.scope = 'category' and x.target_id = v_cat)
            or (x.scope = 'branch' and x.target_id = p_branch))
     order by case x.scope when 'service' then 1 when 'category' then 2 else 3 end
  loop
    if rule_mode is null and r.scope in ('service', 'category') and r.earning_mode is not null then
      rule_mode := r.earning_mode; rule_id := r.id;
    end if;
    if source is null then
      source := r.scope;
      if r.share_kind <> 'none' then
        kind := r.share_kind; value := r.share_value;
      end if;
    end if;
  end loop;
  if source is null then
    source := 'plan';
    if p_plan.share_kind <> 'none' then
      kind := p_plan.share_kind; value := p_plan.share_value;
    end if;
  end if;
  if kind is null then
    source := null;
  end if;
end;
$$;
revoke all on function public._pay_rate(public.doctor_pay_plans, text, uuid, uuid) from public, anon, authenticated;

-- The mode of [p_doctor] in a case at [p_at], for a service [p_item] (most specific wins).
create or replace function public._case_mode(p_org uuid, p_schedule uuid, p_plan uuid, p_doctor uuid,
                                             p_pay public.doctor_pay_plans, p_rule_mode text, p_rule_id uuid,
                                             p_at timestamptz)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v text;
begin
  if p_plan is not null and exists (
       select 1 from public.treatment_plan_items t join public.treatment_plans p on p.id = t.plan_id
        where t.plan_id = p_plan and t.deleted_at is null and t.doctor_fee_minor is not null
          and coalesce(t.doctor_id, p.doctor_id) = p_doctor) then
    return 'fixed_fee';
  end if;
  if p_schedule is not null then
    v := public._mode_at(p_schedule, (select s.earning_mode from public.payment_schedules s where s.id = p_schedule),
                         p_at);
  end if;
  if v is null and p_plan is not null then
    v := public._mode_at(p_plan, (select p.earning_mode from public.treatment_plans p where p.id = p_plan), p_at);
  end if;
  if v is null and p_rule_id is not null then
    v := public._mode_at(p_rule_id, p_rule_mode, p_at);
  end if;
  if v is null and p_pay.id is not null then
    v := public._mode_at(p_pay.id, p_pay.long_mode, p_at);
  end if;
  if v is null then
    v := public._mode_at(p_org, (select o.settings ->> 'doctor_long_mode' from public.organizations o
                                  where o.id = p_org), p_at);
  end if;
  return coalesce(v, 'on_collection');
end;
$$;
revoke all on function public._case_mode(uuid, uuid, uuid, uuid, public.doctor_pay_plans, text, uuid, timestamptz)
  from public, anon, authenticated;

-- 6. The cumulative target of one earner on one line of a case invoice, replayed from the events.
create or replace function public._case_line_target(p_line uuid, p_role text, p_schedule uuid, p_plan uuid,
                                                    out target bigint, out share bigint, out mode text,
                                                    out rate_kind text, out rate_value bigint, out rule_source text,
                                                    out pay_plan_id uuid, out paid bigint, out inv_total bigint)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  l public.invoice_lines;
  i public.invoices;
  v_doctor uuid;
  v_pay public.doctor_pay_plans;
  v_rate record;
  v_e bigint := 0;
  v_p bigint := 0;
  v_pn bigint;
  v_m text;
  ev record;
  f_old bigint;
  f_new bigint;
begin
  target := 0; share := 0; paid := 0;
  select * into l from public.invoice_lines x where x.id = p_line;
  select * into i from public.invoices x where x.id = l.invoice_id;
  v_doctor := case when p_role = 'assistant' then l.assistant_id else l.doctor_id end;
  inv_total := i.total_minor;
  if v_doctor is null or i.id is null or i.total_minor <= 0 or l.total_minor <= 0 then
    return;
  end if;
  v_pay := public._pay_plan_on(v_doctor, public._clinic_day(i.org_id, i.issued_at));
  if v_pay.id is null then
    return;
  end if;
  select * into v_rate from public._pay_rate(v_pay, p_role, l.item_id, i.branch_id);
  pay_plan_id := v_pay.id; rate_kind := v_rate.kind; rate_value := v_rate.value; rule_source := v_rate.source;
  share := public._case_share(l.total_minor, l.total_minor, l.qty * l.unit_price_minor, l.external_cost_minor,
                              l.qty, v_rate.kind, v_rate.value, v_pay.deduct_external, v_pay.discount_rule);
  v_m := public._case_mode(i.org_id, p_schedule, p_plan, v_doctor, v_pay, v_rate.rule_mode, v_rate.rule_id,
                           i.issued_at);
  if v_m = 'on_invoice' then
    v_e := share;
  end if;
  for ev in
    select x.at, x.k, x.amount from (
      select p.paid_at as at, 1 as k, p.amount_minor as amount
        from public.payments p
       where p.kind in ('payment', 'credit_use', 'refund')
         and coalesce(p.invoice_id, (select o.invoice_id from public.payments o where o.id = p.reverses_payment_id))
             = i.id
      union all
      select c.changed_at, 0, 0::bigint from public.earning_mode_changes c
       where c.changed_at > i.issued_at and c.changed_at <> 'infinity'
         and c.target_id in (p_schedule, p_plan, v_rate.rule_id, v_pay.id, i.org_id)
    ) x order by x.at, x.k
  loop
    if ev.k = 1 then
      v_pn := least(greatest(v_p + ev.amount, 0), i.total_minor);
      if v_m = 'on_collection' then
        f_old := public._case_share(public._rhu(l.total_minor::numeric * v_p, i.total_minor), l.total_minor,
                                    l.qty * l.unit_price_minor, l.external_cost_minor, l.qty, v_rate.kind,
                                    v_rate.value, v_pay.deduct_external, v_pay.discount_rule);
        f_new := public._case_share(public._rhu(l.total_minor::numeric * v_pn, i.total_minor), l.total_minor,
                                    l.qty * l.unit_price_minor, l.external_cost_minor, l.qty, v_rate.kind,
                                    v_rate.value, v_pay.deduct_external, v_pay.discount_rule);
        v_e := least(greatest(v_e + f_new - f_old, 0), share);
      end if;
      v_p := v_pn;
    else
      v_m := public._case_mode(i.org_id, p_schedule, p_plan, v_doctor, v_pay, v_rate.rule_mode, v_rate.rule_id,
                               ev.at);
      if v_m = 'on_invoice' and v_e < share then
        v_e := share;
      end if;
    end if;
  end loop;
  paid := v_p;
  mode := v_m;
  if exists (select 1 from public.invoice_voids v where v.invoice_id = i.id) then
    v_e := 0;
  end if;
  target := v_e;
end;
$$;
revoke all on function public._case_line_target(uuid, text, uuid, uuid) from public, anon, authenticated;

-- 7. Book the difference between the target and what is booked, per line and earner of a case invoice.
create or replace function public._case_sync_invoice(p_invoice uuid, p_on date default null)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  c record;
  i public.invoices;
  l public.invoice_lines;
  t record;
  v_role text;
  v_doctor uuid;
  v_have bigint;
  v_n integer;
  v_count integer := 0;
begin
  if p_invoice is null then
    return 0;
  end if;
  select * into c from public._invoice_case(p_invoice);
  if c.schedule_id is null and c.plan_id is null then
    return 0;
  end if;
  select * into i from public.invoices x where x.id = p_invoice;
  if i.id is null then
    return 0;
  end if;
  perform pg_advisory_xact_lock(hashtextextended('case_earnings|' || p_invoice::text, 0));
  for l in select * from public.invoice_lines x where x.invoice_id = p_invoice order by x.sort, x.id loop
    foreach v_role in array array['doctor', 'assistant'] loop
      v_doctor := case when v_role = 'assistant' then l.assistant_id else l.doctor_id end;
      if v_doctor is null then
        continue;
      end if;
      select * into t from public._case_line_target(l.id, v_role, c.schedule_id, c.plan_id);
      select coalesce(sum(e.share_minor), 0), count(*) filter (where e.accrual = 'case')
        into v_have, v_n
        from public.doctor_earnings e
       where e.invoice_line_id = l.id and e.role = v_role and e.doctor_id = v_doctor
         and e.source <> 'cost_link';
      if t.target - v_have <> 0 then
        insert into public.doctor_earnings (id, org_id, doctor_id, branch_id, earned_on, source, source_id,
                                            invoice_line_id, role, base_minor, cost_minor, fee_minor, discount_minor,
                                            rule_source, rate_kind, rate_value, plan_id, share_minor, accrual)
        values (public._uuid_v5(i.org_id::text || 'earning|case|' || l.id::text || '|' || v_role || '|' || v_n),
                i.org_id, v_doctor, i.branch_id, coalesce(p_on, public._clinic_day(i.org_id, now())), 'invoice',
                i.id, l.id, v_role, 0, 0, 0, 0, t.rule_source, t.rate_kind, t.rate_value, t.pay_plan_id,
                t.target - v_have, 'case')
        on conflict (id) do nothing;
        v_count := v_count + 1;
      end if;
    end loop;
  end loop;
  return v_count;
end;
$$;
revoke all on function public._case_sync_invoice(uuid, date) from public, anon, authenticated;

-- The value of one step for its doctor when done (fee, or on_step share), and the accrual kind.
create or replace function public._step_value(p_step uuid, out value bigint, out accrual text, out doctor_id uuid,
                                              out mode text, out pay_plan_id uuid, out rate_kind text,
                                              out rate_value bigint, out rule_source text)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  t public.treatment_plan_items;
  p public.treatment_plans;
  v_pay public.doctor_pay_plans;
  v_rate record;
  v_sched uuid;
  v_agreed bigint;
  v_est bigint;
  v_base bigint;
  v_cost bigint := 0;
  ci record;
begin
  value := 0;
  select * into t from public.treatment_plan_items x where x.id = p_step;
  select * into p from public.treatment_plans x where x.id = t.plan_id;
  doctor_id := coalesce(t.doctor_id, p.doctor_id);
  if doctor_id is null then
    return;
  end if;
  if t.doctor_fee_minor is not null then
    value := t.doctor_fee_minor; accrual := 'step_fee'; mode := 'fixed_fee';
    return;
  end if;
  v_pay := public._pay_plan_on(doctor_id, public._clinic_day(t.org_id, coalesce(t.done_at, now())));
  select * into v_rate from public._pay_rate(v_pay, 'doctor', t.item_id, p.branch_id);
  select s.id, s.total_minor into v_sched, v_agreed from public.payment_schedules s
   where s.treatment_plan_id = p.id order by (s.status = 'active') desc, s.created_at desc limit 1;
  mode := public._case_mode(t.org_id, v_sched, p.id, doctor_id, v_pay, v_rate.rule_mode, v_rate.rule_id,
                            coalesce(t.done_at, now()));
  if mode <> 'on_step' or v_rate.kind is null then
    return;
  end if;
  accrual := 'step'; pay_plan_id := v_pay.id; rate_kind := v_rate.kind; rate_value := v_rate.value;
  rule_source := v_rate.source;
  -- Capped by what the plan allows: an agreed price below the estimate scales every step down.
  v_base := t.price_minor;
  if v_agreed is not null then
    select coalesce(sum(x.price_minor), 0) into v_est from public.treatment_plan_items x
     where x.plan_id = p.id and x.deleted_at is null and x.status <> 'skipped';
    if v_est > v_agreed then
      v_base := floor(t.price_minor::numeric * v_agreed / v_est)::bigint;
    end if;
  end if;
  select c.cost_kind, c.cost_value into ci from public.catalog_items c where c.id = t.item_id;
  if v_pay.deduct_external then
    v_cost := case ci.cost_kind when 'fixed' then coalesce(ci.cost_value, 0) * t.qty
                                when 'percent' then public._rhu(t.price_minor::numeric * ci.cost_value, 10000)
                                else 0 end;
  end if;
  value := public._case_share(v_base, v_base, v_base, v_cost, t.qty, v_rate.kind, v_rate.value,
                              v_pay.deduct_external, 'shared');
end;
$$;
revoke all on function public._step_value(uuid) from public, anon, authenticated;

-- Book the steps (and the case fee) of a plan: done steps earn, undone / deleted steps are taken back.
create or replace function public._case_sync_steps(p_plan uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  p public.treatment_plans;
  t public.treatment_plan_items;
  v record;
  e record;
  v_target bigint;
  v_n integer;
  v_branch uuid;
  v_count integer := 0;
  v_fee_doc uuid;
begin
  select * into p from public.treatment_plans x where x.id = p_plan;
  if p.id is null then
    return 0;
  end if;
  perform pg_advisory_xact_lock(hashtextextended('case_steps|' || p_plan::text, 0));
  v_branch := coalesce(p.branch_id, (select b.id from public.branches b where b.org_id = p.org_id
                                     order by b.created_at limit 1));
  for t in select * from public.treatment_plan_items x where x.plan_id = p_plan order by x.stage, x.sort, x.id loop
    select * into v from public._step_value(t.id);
    -- Every doctor with rows on this step, and the step's doctor now.
    for e in
      select d.doctor_id, coalesce(sum(d.share_minor) filter (where d.doctor_id is not null), 0) as have,
             count(d.id) as n
        from (select x.doctor_id, x.share_minor, x.id from public.doctor_earnings x
               where x.source_id = t.id and x.accrual in ('step', 'step_fee')
              union all select v.doctor_id, 0, null where v.doctor_id is not null) d
       group by d.doctor_id
    loop
      v_target := case when e.doctor_id = v.doctor_id and t.status = 'done' and t.deleted_at is null
                             and p.deleted_at is null and coalesce(v.value, 0) > 0
                       then v.value else 0 end;
      if v_target - e.have <> 0 then
        insert into public.doctor_earnings (id, org_id, doctor_id, branch_id, earned_on, source, source_id,
                                            invoice_line_id, role, base_minor, cost_minor, fee_minor, discount_minor,
                                            rule_source, rate_kind, rate_value, plan_id, share_minor, accrual)
        values (public._uuid_v5(p.org_id::text || 'earning|step|' || t.id::text || '|' || e.doctor_id::text || '|'
                                || e.n),
                p.org_id, e.doctor_id, v_branch,
                case when v_target > e.have then public._clinic_day(p.org_id, coalesce(t.done_at, now()))
                     else public._clinic_day(p.org_id, now()) end,
                'invoice', t.id, null, 'doctor', case when v_target > 0 then t.price_minor else 0 end, 0, 0, 0,
                case when v.accrual = 'step' then v.rule_source end,
                case when v.accrual = 'step' then v.rate_kind else 'amount' end,
                case when v.accrual = 'step' then v.rate_value else v.value end,
                case when v.accrual = 'step' then v.pay_plan_id end,
                v_target - e.have, coalesce(v.accrual, 'step'))
        on conflict (id) do nothing;
        v_count := v_count + 1;
      end if;
    end loop;
  end loop;
  -- The fixed fee per case: earned when the plan is done.
  for e in
    select d.doctor_id, coalesce(sum(d.share_minor), 0) as have, count(d.id) as n
      from (select x.doctor_id, x.share_minor, x.id from public.doctor_earnings x
             where x.source_id = p.id and x.accrual = 'case_fee'
            union all select p.doctor_id, 0, null where p.doctor_id is not null) d
     group by d.doctor_id
  loop
    v_target := case when e.doctor_id = p.doctor_id and p.status = 'done' and p.deleted_at is null
                     then coalesce(p.doctor_fee_minor, 0) else 0 end;
    if v_target - e.have <> 0 then
      insert into public.doctor_earnings (id, org_id, doctor_id, branch_id, earned_on, source, source_id,
                                          invoice_line_id, role, base_minor, cost_minor, fee_minor, discount_minor,
                                          rule_source, rate_kind, rate_value, plan_id, share_minor, accrual)
      values (public._uuid_v5(p.org_id::text || 'earning|case_fee|' || p.id::text || '|' || e.doctor_id::text || '|'
                              || e.n),
              p.org_id, e.doctor_id, v_branch, public._clinic_day(p.org_id, now()), 'invoice', p.id, null, 'doctor',
              0, 0, 0, 0, null, 'amount', p.doctor_fee_minor, null, v_target - e.have, 'case_fee')
      on conflict (id) do nothing;
      v_count := v_count + 1;
    end if;
  end loop;
  return v_count;
end;
$$;
revoke all on function public._case_sync_steps(uuid) from public, anon, authenticated;

-- Every invoice of a plan or an agreement (its own invoice, and the invoices of the plan's visits).
create or replace function public._case_sync_all(p_schedule uuid, p_plan uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_inv uuid;
  v_plan uuid := p_plan;
  v_n integer := 0;
begin
  if v_plan is null and p_schedule is not null then
    select s.treatment_plan_id into v_plan from public.payment_schedules s where s.id = p_schedule;
  end if;
  for v_inv in
    select s.invoice_id from public.payment_schedules s
     where (s.id = p_schedule or s.treatment_plan_id = v_plan) and s.invoice_id is not null
    union
    select i.id from public.invoices i
     where v_plan is not null
       and i.visit_id in (select t.visit_id from public.treatment_plan_items t
                           where t.plan_id = v_plan and t.visit_id is not null)
  loop
    v_n := v_n + public._case_sync_invoice(v_inv);
  end loop;
  if v_plan is not null then
    v_n := v_n + public._case_sync_steps(v_plan);
  end if;
  return v_n;
end;
$$;
revoke all on function public._case_sync_all(uuid, uuid) from public, anon, authenticated;

-- 8. Triggers (AFTER; named z_ so the mode log runs first).
create or replace function public._case_earnings_event()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_inv uuid;
begin
  if tg_table_name = 'payments' then
    if new.kind in ('payment', 'credit_use', 'refund') then
      v_inv := coalesce(new.invoice_id,
                        (select o.invoice_id from public.payments o where o.id = new.reverses_payment_id));
      perform public._case_sync_invoice(v_inv, public._clinic_day(new.org_id, new.paid_at));
    end if;
  elsif tg_table_name = 'invoice_voids' then
    perform public._case_sync_invoice(new.invoice_id, public._clinic_day(new.org_id, new.voided_at));
  elsif tg_table_name = 'doctor_earnings' then
    if new.accrual is null and new.invoice_line_id is not null
       and new.source in ('payment', 'credit_use', 'refund', 'invoice', 'void', 'backfill') then
      v_inv := (select l.invoice_id from public.invoice_lines l where l.id = new.invoice_line_id);
      if public._invoice_is_case(v_inv) then
        perform public._case_sync_invoice(v_inv);
      end if;
    end if;
  elsif tg_table_name = 'payment_schedules' then
    perform public._case_sync_all(new.id, new.treatment_plan_id);
  elsif tg_table_name = 'treatment_plans' then
    perform public._case_sync_all(null, new.id);
  elsif tg_table_name = 'treatment_plan_items' then
    if tg_op = 'UPDATE' and (new.visit_id is distinct from old.visit_id
                             or new.doctor_fee_minor is distinct from old.doctor_fee_minor
                             or new.doctor_id is distinct from old.doctor_id) then
      perform public._case_sync_all(null, new.plan_id);
    else
      perform public._case_sync_steps(new.plan_id);
    end if;
  end if;
  return null;
end;
$$;
revoke all on function public._case_earnings_event() from public, anon, authenticated;

create or replace trigger z_case_earnings after insert on public.payments
  for each row execute function public._case_earnings_event();
create or replace trigger z_case_earnings after insert on public.invoice_voids
  for each row execute function public._case_earnings_event();
create or replace trigger z_case_earnings after insert on public.doctor_earnings
  for each row execute function public._case_earnings_event();
create or replace trigger z_case_earnings after insert or update of earning_mode, status, invoice_id, treatment_plan_id
  on public.payment_schedules for each row execute function public._case_earnings_event();
create or replace trigger z_case_earnings after update of earning_mode, status, doctor_fee_minor, doctor_id, deleted_at
  on public.treatment_plans for each row execute function public._case_earnings_event();
create or replace trigger z_case_earnings after insert or update of status, done_at, deleted_at, visit_id,
  doctor_fee_minor, doctor_id, price_minor on public.treatment_plan_items
  for each row execute function public._case_earnings_event();

-- 9. "Still to come": ordinary lines exclude case invoices; the cases have their own dues.
create or replace function public._doctor_dues_allowed(p_org uuid, p_doctor uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.members m join public.roles r on r.id = m.role_id and r.org_id = m.org_id
    where m.user_id = (select auth.uid()) and m.org_id = p_org and m.is_active
      and (m.doctor_id = p_doctor or r.key = 'owner'
           or coalesce(r.permissions ->> 'doctors.pay', '') = 'true'
           or coalesce(r.permissions ->> 'doctors.manage', '') = 'true'))
$$;
revoke all on function public._doctor_dues_allowed(uuid, uuid) from public, anon, authenticated;

create or replace function public.doctor_owed_lines(p_org uuid, p_doctor uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public._doctor_dues_allowed(p_org, p_doctor) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', l.id, 'invoice_id', i.id, 'doctor_id', l.doctor_id, 'assistant_id', l.assistant_id,
      'item_id', l.item_id, 'category_id', ci.department_id, 'qty', l.qty,
      'unit_price_minor', l.unit_price_minor, 'discount_minor', l.discount_minor,
      'invoice_discount_share_minor', l.invoice_discount_share_minor, 'total_minor', l.total_minor,
      'external_cost_minor', l.external_cost_minor, 'inv_branch', i.branch_id,
      'inv_issued', i.issued_at, 'inv_total', i.total_minor, 'inv_paid', paid.amount))
    from public.invoice_lines l
    join public.invoices i on i.id = l.invoice_id and i.org_id = l.org_id
    left join public.catalog_items ci on ci.id = l.item_id
    cross join lateral (select coalesce(sum(p.amount_minor), 0) as amount
                        from public.payments p where p.invoice_id = i.id and p.org_id = i.org_id) paid
    where l.org_id = p_org and (l.doctor_id = p_doctor or l.assistant_id = p_doctor)
      and not exists (select 1 from public.invoice_voids v where v.invoice_id = i.id)
      and i.total_minor > 0 and i.total_minor - paid.amount > 0 and l.total_minor > 0
      and not public._invoice_is_case(i.id)
  ), '[]'::jsonb);
end;
$$;
revoke execute on function public.doctor_owed_lines(uuid, uuid) from public, anon;
grant execute on function public.doctor_owed_lines(uuid, uuid) to authenticated;

-- A doctor's long-treatment cases: per case invoice line the mode now, the full share, what is booked and what is
-- still to come from unpaid instalments (on_collection on a live agreement only); plus the steps and fixed fees
-- still to do on accepted plans.
create or replace function public.doctor_case_dues(p_org uuid, p_doctor uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r record;
  c record;
  t record;
  st record;
  v_cases jsonb := '[]'::jsonb;
  v_have bigint;
  v_come bigint;
  v_to_come bigint := 0;
  v_steps bigint := 0;
  v_fees bigint := 0;
  v_live boolean;
begin
  if not public._doctor_dues_allowed(p_org, p_doctor) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  for r in
    select l.id as line_id, l.invoice_id, case when l.doctor_id = p_doctor then 'doctor' else 'assistant' end as role
      from public.invoice_lines l
     where l.org_id = p_org and (l.doctor_id = p_doctor or l.assistant_id = p_doctor)
       and not exists (select 1 from public.invoice_voids v where v.invoice_id = l.invoice_id)
       and public._invoice_is_case(l.invoice_id)
  loop
    select * into c from public._invoice_case(r.invoice_id);
    select * into t from public._case_line_target(r.line_id, r.role, c.schedule_id, c.plan_id);
    select coalesce(sum(e.share_minor), 0) into v_have from public.doctor_earnings e
     where e.invoice_line_id = r.line_id and e.role = r.role and e.doctor_id = p_doctor and e.source <> 'cost_link';
    v_live := c.schedule_id is null
              or exists (select 1 from public.payment_schedules s where s.id = c.schedule_id and s.status = 'active');
    v_come := case when t.mode = 'on_collection' and v_live then greatest(t.share - greatest(v_have, t.target), 0)
                   else 0 end;
    v_to_come := v_to_come + v_come;
    v_cases := v_cases || jsonb_build_object('invoice_id', r.invoice_id, 'line_id', r.line_id,
      'schedule_id', c.schedule_id, 'plan_id', c.plan_id, 'mode', t.mode, 'share_minor', t.share,
      'earned_minor', v_have, 'to_come_minor', v_come, 'paid_minor', t.paid, 'total_minor', t.inv_total);
  end loop;
  for st in
    select x.id, (select v.value from public._step_value(x.id) v) as value,
           (select v.accrual from public._step_value(x.id) v) as accrual
      from public.treatment_plan_items x join public.treatment_plans p on p.id = x.plan_id
     where x.org_id = p_org and x.deleted_at is null and p.deleted_at is null and x.status = 'planned'
       and p.status = 'accepted' and coalesce(x.doctor_id, p.doctor_id) = p_doctor
  loop
    if st.accrual = 'step_fee' then
      v_fees := v_fees + coalesce(st.value, 0);
    elsif st.accrual = 'step' then
      v_steps := v_steps + coalesce(st.value, 0);
    end if;
  end loop;
  v_fees := v_fees + coalesce((select sum(p.doctor_fee_minor) from public.treatment_plans p
                                where p.org_id = p_org and p.doctor_id = p_doctor and p.deleted_at is null
                                  and p.status = 'accepted' and p.doctor_fee_minor is not null), 0);
  return jsonb_build_object('to_come_minor', v_to_come, 'steps_to_come_minor', v_steps,
                            'fees_to_come_minor', v_fees, 'cases', v_cases);
end;
$$;
revoke execute on function public.doctor_case_dues(uuid, uuid) from public, anon;
grant execute on function public.doctor_case_dues(uuid, uuid) to authenticated;

-- 10. save_payment_schedule writes earning_mode too (the guard trigger allows it only to the owner / doctors.manage).
do $mig$
declare
  v_def text := pg_get_functiondef('public.save_payment_schedule(jsonb)'::regprocedure);
  pairs text[][] := array[
    array[$a$(branch_id, contact_id, invoice_id, treatment_plan_id, total_minor, instalments, status, note, updated_at,
         updated_by, device_id) =$a$,
          $a$(branch_id, contact_id, invoice_id, treatment_plan_id, total_minor, instalments, status, note, updated_at,
         updated_by, device_id, earning_mode) =$a$],
    array[$a$r.status, r.note, r.updated_at, r.updated_by, r.device_id
         from$a$,
          $a$r.status, r.note, r.updated_at, r.updated_by, r.device_id, r.earning_mode
         from$a$]
  ];
  i int;
begin
  if v_def like '%r.earning_mode%' then
    return;
  end if;
  for i in 1 .. array_length(pairs, 1) loop
    if (length(v_def) - length(replace(v_def, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
      raise exception 'save_payment_schedule anchor % not found exactly once', i;
    end if;
    v_def := replace(v_def, pairs[i][1], pairs[i][2]);
  end loop;
  execute v_def;
end;
$mig$;

-- 11. merge_row learns the new columns (exact-anchor rewrite; skipped when already applied).
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  pairs text[][] := array[
    array[$a$'note', 'pay_every', 'pay_day', 'target_minor', 'deleted_at'$a$,
          $a$'note', 'pay_every', 'pay_day', 'target_minor', 'long_mode', 'deleted_at'$a$],
    array[$a$when 'doctor_pay_rules' then array['plan_id', 'scope', 'target_id', 'share_kind', 'share_value',$a$,
          $a$when 'doctor_pay_rules' then array['plan_id', 'scope', 'target_id', 'share_kind', 'share_value',
      'earning_mode',$a$],
    array[$a$'decline_reason', 'decline_note', 'deleted_at'$a$,
          $a$'decline_reason', 'decline_note', 'earning_mode', 'doctor_fee_minor', 'deleted_at'$a$],
    array[$a$'lab_received_on', 'lab_try_in_on', 'deleted_at'$a$,
          $a$'lab_received_on', 'lab_try_in_on', 'doctor_id', 'doctor_fee_minor', 'deleted_at'$a$]
  ];
  i int;
begin
  if v_def like '%''long_mode''%' then
    return;
  end if;
  for i in 1 .. array_length(pairs, 1) loop
    if (length(v_def) - length(replace(v_def, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
      raise exception 'merge_row anchor % not found exactly once', i;
    end if;
    v_def := replace(v_def, pairs[i][1], pairs[i][2]);
  end loop;
  execute v_def;
end;
$mig$;

revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;
