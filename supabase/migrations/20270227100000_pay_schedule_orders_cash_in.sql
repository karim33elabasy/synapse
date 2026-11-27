-- Review C items 18 and 20, review E item 11 (phase 4). Non-destructive: new columns, tables, policies and an
-- appended view column. Nothing is removed and no constraint is replaced.
--
-- 1. doctor_pay_plans: pay_every (day | week | month | on_request), pay_day (1–28, NULL = month end) and
--    target_minor (salary + percent above a month target; the preset stays 'salary_percent').
-- 2. doctor_pay_orders: month-end pay orders sent to reception (merge_row; insert needs doctors.pay_orders,
--    status changes need doctors.pay). Money stays in doctor_money; an order only points at its payout.
-- 3. cash_ins / cash_in_confirms: money put INTO the drawer with a reason (cash.cash_in), confirmed or
--    questioned by the owner (cash.oversee). Insert-only. v_cash_day counts them in expected cash.
-- 4. expense_attachments: a bill photo added after the expense was saved (insert-only, expenses.record).
-- 5. queue_moves.action_id / undoes_action: one id for every row of one desk action; an action is undone once.
-- 6. Permissions doctors.pay_orders and cash.cash_in (catalogue and presets from tool/gen_permission_sql.py).

-- 1 ---------------------------------------------------------------------------------------------------------------
alter table public.doctor_pay_plans
  add column if not exists pay_every text not null default 'on_request'
    check (pay_every in ('day', 'week', 'month', 'on_request')),
  add column if not exists pay_day smallint check (pay_day between 1 and 28),
  add column if not exists target_minor bigint not null default 0 check (target_minor >= 0);

-- 2 ---------------------------------------------------------------------------------------------------------------
create table if not exists public.doctor_pay_orders (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  branch_id          uuid,
  doctor_id          uuid not null,
  kind               text not null default 'month_end' check (kind in ('month_end', 'manual')),
  period_from        date not null,
  period_to          date not null,
  amount_minor       bigint not null check (amount_minor > 0),
  assign_to          text not null default 'branch' check (assign_to in ('branch', 'role', 'member')),
  assignee_role_id   uuid,
  assignee_member_id uuid,
  status             text not null default 'open' check (status in ('open', 'paid', 'cancelled')),
  money_id           uuid,
  note               text check (note is null or char_length(note) <= 300),
  done_by            uuid references public.members (id),
  done_at            timestamptz,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint doctor_pay_orders_id_org_key unique (id, org_id),
  constraint doctor_pay_orders_doctor_fk foreign key (doctor_id, org_id) references public.doctors (id, org_id),
  constraint doctor_pay_orders_period check (period_to >= period_from)
);
create index if not exists doctor_pay_orders_org_status_idx on public.doctor_pay_orders (org_id, status);
create index if not exists doctor_pay_orders_doctor_fk_idx on public.doctor_pay_orders (doctor_id, org_id);
create index if not exists doctor_pay_orders_created_by_idx on public.doctor_pay_orders (created_by);
create index if not exists doctor_pay_orders_updated_by_idx on public.doctor_pay_orders (updated_by);
create index if not exists doctor_pay_orders_done_by_idx on public.doctor_pay_orders (done_by);
create index if not exists doctor_pay_orders_device_idx on public.doctor_pay_orders (device_id);

-- A new order needs doctors.pay_orders; marking it paid needs doctors.pay (merge_row's table permission).
create or replace function public._doctor_pay_orders_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' and auth.uid() is not null
     and not public.has_permission(new.org_id, 'doctors.pay_orders') then
    raise exception 'not_allowed' using errcode = 'P0001', detail = 'doctors.pay_orders';
  end if;
  if tg_op = 'UPDATE' and auth.uid() is not null
     and (new.amount_minor <> old.amount_minor or new.doctor_id <> old.doctor_id or new.period_to <> old.period_to)
     and not public.has_permission(new.org_id, 'doctors.pay_orders') then
    raise exception 'not_allowed' using errcode = 'P0001', detail = 'doctors.pay_orders';
  end if;
  return new;
end;
$$;
revoke all on function public._doctor_pay_orders_guard() from public, anon, authenticated;

-- 3 ---------------------------------------------------------------------------------------------------------------
create table if not exists public.cash_ins (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  cash_day_id        uuid not null,
  amount_minor       bigint not null check (amount_minor > 0),
  source             text not null check (source in ('owner', 'safe', 'bank', 'change', 'other')),
  reason             text not null check (char_length(btrim(reason)) between 1 and 200),
  moved_by           uuid references public.members (id),
  moved_at           timestamptz not null default now(),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  server_received_at timestamptz not null default now(),
  constraint cash_ins_id_org_key unique (id, org_id),
  constraint cash_ins_day_fk foreign key (cash_day_id, org_id) references public.cash_days (id, org_id)
);
create index if not exists cash_ins_day_idx on public.cash_ins (cash_day_id, org_id);
create index if not exists cash_ins_moved_by_idx on public.cash_ins (moved_by);
create index if not exists cash_ins_created_by_idx on public.cash_ins (created_by);
create index if not exists cash_ins_updated_by_idx on public.cash_ins (updated_by);
create index if not exists cash_ins_device_idx on public.cash_ins (device_id);

create table if not exists public.cash_in_confirms (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  cash_in_id         uuid not null,
  ok                 boolean not null,
  note               text check (note is null or char_length(note) <= 200),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  server_received_at timestamptz not null default now(),
  constraint cash_in_confirms_in_fk foreign key (cash_in_id, org_id) references public.cash_ins (id, org_id)
);
create index if not exists cash_in_confirms_in_idx on public.cash_in_confirms (cash_in_id, org_id);
create index if not exists cash_in_confirms_created_by_idx on public.cash_in_confirms (created_by);
create index if not exists cash_in_confirms_updated_by_idx on public.cash_in_confirms (updated_by);
create index if not exists cash_in_confirms_device_idx on public.cash_in_confirms (device_id);

-- 4 ---------------------------------------------------------------------------------------------------------------
create table if not exists public.expense_attachments (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  expense_id         uuid not null,
  path               text not null check (char_length(path) <= 300),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  server_received_at timestamptz not null default now(),
  constraint expense_attachments_expense_fk foreign key (expense_id, org_id) references public.expenses (id, org_id)
);
create index if not exists expense_attachments_expense_idx on public.expense_attachments (expense_id, org_id);
create index if not exists expense_attachments_created_by_idx on public.expense_attachments (created_by);
create index if not exists expense_attachments_updated_by_idx on public.expense_attachments (updated_by);
create index if not exists expense_attachments_device_idx on public.expense_attachments (device_id);

-- Shared set-up of the new tables: stamp, RLS read by org, insert rules, powersync, insert-only.
do $do$
declare
  t text;
begin
  foreach t in array array['doctor_pay_orders', 'cash_ins', 'cash_in_confirms', 'expense_attachments'] loop
    if not exists (select 1 from pg_trigger where tgname = t || '_stamp') then
      execute format('create trigger %I before insert or update on public.%I
                      for each row execute function public.stamp_server_received_at()', t || '_stamp', t);
    end if;
    execute format('alter table public.%I enable row level security', t);
    if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = t and policyname = t || '_select') then
      execute format('create policy %I on public.%I for select to authenticated
                      using (org_id in (select public.my_org_ids()))', t || '_select', t);
    end if;
    if not exists (select 1 from pg_publication_tables
                   where pubname = 'powersync' and schemaname = 'public' and tablename = t) then
      execute format('alter publication powersync add table public.%I', t);
    end if;
    if t <> 'doctor_pay_orders' and not exists (select 1 from pg_trigger where tgname = t || '_insert_only') then
      execute format('create trigger %I before update or delete on public.%I
                      for each row execute function public.forbid_change()', t || '_insert_only', t);
    end if;
  end loop;
  if not exists (select 1 from pg_trigger where tgname = 'doctor_pay_orders_guard') then
    create trigger doctor_pay_orders_guard before insert or update on public.doctor_pay_orders
      for each row execute function public._doctor_pay_orders_guard();
  end if;
  if not exists (select 1 from pg_policies where tablename = 'cash_ins' and policyname = 'cash_ins_insert') then
    create policy cash_ins_insert on public.cash_ins for insert to authenticated
      with check (org_id in (select public.my_org_ids()) and public.has_permission(org_id, 'cash.cash_in'));
  end if;
  if not exists (select 1 from pg_policies where tablename = 'cash_in_confirms' and policyname = 'cash_in_confirms_insert') then
    create policy cash_in_confirms_insert on public.cash_in_confirms for insert to authenticated
      with check (org_id in (select public.my_org_ids()) and public.has_permission(org_id, 'cash.oversee'));
  end if;
  if not exists (select 1 from pg_policies where tablename = 'expense_attachments'
                 and policyname = 'expense_attachments_insert') then
    create policy expense_attachments_insert on public.expense_attachments for insert to authenticated
      with check (org_id in (select public.my_org_ids())
                  and (public.has_permission(org_id, 'expenses.record') or public.has_permission(org_id, 'expenses.manage'))
                  and path like org_id::text || '/expenses/%');
  end if;
end
$do$;
grant select, insert on public.cash_ins, public.cash_in_confirms, public.expense_attachments to authenticated;
grant select on public.doctor_pay_orders to authenticated;

-- v_cash_day: money put into the drawer adds to the expected cash (appended column cash_added_minor).
create or replace view public.v_cash_day with (security_invoker = true) as
 SELECT org_id,
    id AS cash_day_id,
    opening_minor,
    (COALESCE(( SELECT sum(p.amount_minor) AS sum
           FROM (payments p JOIN payment_methods m ON ((m.id = p.payment_method_id)))
          WHERE ((p.cash_day_id = d.id) AND (m.kind = 'cash'::text) AND (p.amount_minor > 0))), (0)::numeric))::bigint AS cash_in_minor,
    (COALESCE(( SELECT sum(p.amount_minor) AS sum
           FROM (payments p JOIN payment_methods m ON ((m.id = p.payment_method_id)))
          WHERE ((p.cash_day_id = d.id) AND (m.kind = 'cash'::text) AND (p.amount_minor < 0))), (0)::numeric))::bigint AS cash_out_minor,
    (COALESCE(( SELECT sum(t.amount_minor) AS sum FROM cash_transfers t WHERE (t.cash_day_id = d.id)), (0)::numeric))::bigint AS transfers_minor,
    ((((((opening_minor)::numeric + COALESCE(( SELECT sum(p.amount_minor) AS sum
           FROM (payments p JOIN payment_methods m ON ((m.id = p.payment_method_id)))
          WHERE ((p.cash_day_id = d.id) AND (m.kind = 'cash'::text))), (0)::numeric))
      - COALESCE(( SELECT sum(t.amount_minor) AS sum FROM cash_transfers t WHERE (t.cash_day_id = d.id)), (0)::numeric))
      - COALESCE(( SELECT sum(e.amount_minor) AS sum FROM expenses e WHERE (e.cash_day_id = d.id)), (0)::numeric))
      - COALESCE(( SELECT sum(CASE WHEN (dm.amount_minor > 0) THEN (dm.amount_minor - dm.withholding_minor)
                                   ELSE (dm.amount_minor + dm.withholding_minor) END) AS sum
           FROM doctor_money dm WHERE (dm.cash_day_id = d.id)), (0)::numeric))
      + COALESCE(( SELECT sum(ci.amount_minor) AS sum FROM public.cash_ins ci WHERE (ci.cash_day_id = d.id)), (0)::numeric))::bigint AS expected_minor,
    (EXISTS ( SELECT 1 FROM cash_day_closings c WHERE (c.cash_day_id = d.id))) AS closed,
    (COALESCE(( SELECT sum(e.amount_minor) AS sum FROM expenses e WHERE (e.cash_day_id = d.id)), (0)::numeric))::bigint AS expenses_minor,
    (COALESCE(( SELECT sum(CASE WHEN (dm.amount_minor > 0) THEN (dm.amount_minor - dm.withholding_minor)
                                ELSE (dm.amount_minor + dm.withholding_minor) END) AS sum
           FROM doctor_money dm WHERE (dm.cash_day_id = d.id)), (0)::numeric))::bigint AS doctor_payouts_minor,
    (COALESCE(( SELECT sum(ci.amount_minor) AS sum FROM public.cash_ins ci WHERE (ci.cash_day_id = d.id)), (0)::numeric))::bigint AS cash_added_minor
   FROM public.cash_days d;

-- 5 ---------------------------------------------------------------------------------------------------------------
alter table public.queue_moves
  add column if not exists action_id uuid,
  add column if not exists undoes_action uuid;
create unique index if not exists queue_moves_undoes_action_once on public.queue_moves (undoes_action)
  where undoes_action is not null;
create index if not exists queue_moves_action_idx on public.queue_moves (action_id) where action_id is not null;

-- merge_row: the new plan columns and the pay orders (anchor patches; each stops when already applied).
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_pairs text[][] := array[
    array[$a$'show_statement',
      'note', 'deleted_at', 'updated_at', 'device_id']$a$,
          $a$'show_statement',
      'note', 'pay_every', 'pay_day', 'target_minor', 'deleted_at', 'updated_at', 'device_id']
    when 'doctor_pay_orders' then array['branch_id', 'doctor_id', 'kind', 'period_from', 'period_to', 'amount_minor',
      'assign_to', 'assignee_role_id', 'assignee_member_id', 'status', 'money_id', 'note', 'done_by', 'done_at',
      'deleted_at', 'updated_at', 'device_id']$a$],
    array[$a$    when p_table = 'doctor_shifts_worked' then null$a$,
          $a$    when p_table = 'doctor_pay_orders' then 'doctors.pay'
    when p_table = 'doctor_shifts_worked' then null$a$]
  ];
  i int;
begin
  for i in 1 .. array_length(v_pairs, 1) loop
    if position(v_pairs[i][2] in v_def) > 0 then
      continue;
    end if;
    if (length(v_def) - length(replace(v_def, v_pairs[i][1], ''))) / length(v_pairs[i][1]) <> 1 then
      raise exception 'merge_row anchor % not found exactly once (pay orders)', i;
    end if;
    v_def := replace(v_def, v_pairs[i][1], v_pairs[i][2]);
  end loop;
  execute v_def;
end;
$mig$;
revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;

-- 6 ---------------------------------------------------------------------------------------------------------------
create or replace function public.permission_catalogue()
returns table (key text, group_key text, requires text[], is_sensitive boolean)
language sql
immutable
set search_path = ''
as $$
  select * from (values
    ('patients.view', 'patients', array[]::text[], false),
    ('patients.create', 'patients', array['patients.view'], false),
    ('patients.edit', 'patients', array['patients.view'], false),
    ('patients.alerts.view', 'patients', array['patients.view'], false),
    ('patients.merge', 'patients', array['patients.edit'], true),
    ('appointments.manage', 'appointments', array['patients.view'], false),
    ('doctors.absence', 'appointments', array['appointments.manage'], false),
    ('queue.manage', 'appointments', array['patients.view'], false),
    ('tts.words', 'appointments', array[]::text[], false),
    ('visits.record', 'visits', array['patients.view'], false),
    ('visits.record_past', 'visits', array['visits.record', 'appointments.manage'], true),
    ('appointments.overbook', 'appointments', array['appointments.manage'], true),
    ('booking.settings', 'appointments', array['appointments.manage'], false),
    ('room.use', 'visits', array['visits.record'], false),
    ('billing.collect', 'billing', array[]::text[], false),
    ('billing.void', 'billing', array['billing.collect'], true),
    ('billing.refund', 'billing', array['billing.collect'], true),
    ('billing.review', 'billing', array[]::text[], true),
    ('billing.price_edit', 'billing', array['billing.collect'], true),
    ('cash.manage', 'cash', array[]::text[], false),
    ('cash.oversee', 'cash', array['cash.manage'], true),
    ('expenses.record', 'cash', array[]::text[], false),
    ('expenses.manage', 'cash', array['expenses.record'], true),
    ('expenses.categories', 'cash', array['expenses.record'], true),
    ('doctors.pay', 'cash', array['cash.manage'], false),
    ('settings.clinic', 'setup', array[]::text[], true),
    ('catalog.manage', 'setup', array[]::text[], false),
    ('doctors.manage', 'setup', array[]::text[], true),
    ('staff.manage', 'staff', array[]::text[], true),
    ('roles.edit', 'staff', array[]::text[], true),
    ('tasks.manage', 'staff', array[]::text[], false),
    ('devices.register', 'staff', array[]::text[], true),
    ('devices.manage', 'staff', array[]::text[], true),
    ('sync.discard', 'staff', array[]::text[], true),
    ('admin.approve_requests', 'approvals', array['billing.collect'], true),
    ('admin.view_audit_log', 'approvals', array[]::text[], true),
    ('reports.view', 'reports', array[]::text[], true),
    ('reports.export', 'reports', array['reports.view'], true),
    ('reports.money_ads', 'reports', array[]::text[], true),
    ('reports.growth', 'reports', array['inbox.view', 'automation.view'], true),
    ('inbox.view', 'messages', array[]::text[], false),
    ('inbox.reply', 'messages', array['inbox.view'], false),
    ('tags.manage', 'messages', array['patients.view'], true),
    ('automation.view', 'automation', array[]::text[], false),
    ('automation.manage', 'automation', array['automation.view'], true),
    ('doctors.pay_orders', 'cash', array['doctors.pay'], true),
    ('cash.cash_in', 'cash', array['cash.manage'], true)
  ) as t(key, group_key, requires, is_sensitive)
$$;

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
         '{"patients.view": true, "patients.create": true, "patients.edit": true, "patients.alerts.view": true, "appointments.manage": true, "doctors.absence": true, "queue.manage": true, "tts.words": true, "visits.record": true, "billing.collect": true, "billing.void": true, "cash.manage": true, "expenses.record": true, "doctors.pay": true, "inbox.view": true, "inbox.reply": true}'::jsonb
  union all
  select 'accountant', 'accountant', true,
         '{"patients.view": true, "billing.review": true, "cash.manage": true, "cash.oversee": true, "expenses.record": true, "expenses.manage": true, "expenses.categories": true, "doctors.pay": true, "doctors.manage": true, "admin.view_audit_log": true, "reports.view": true, "reports.export": true, "doctors.pay_orders": true, "cash.cash_in": true}'::jsonb
  union all
  select 'branch_manager', 'branch_manager', true,
         '{"patients.view": true, "patients.create": true, "patients.edit": true, "patients.alerts.view": true, "patients.merge": true, "appointments.manage": true, "doctors.absence": true, "queue.manage": true, "tts.words": true, "visits.record": true, "visits.record_past": true, "booking.settings": true, "billing.collect": true, "billing.void": true, "billing.refund": true, "billing.review": true, "billing.price_edit": true, "cash.manage": true, "expenses.record": true, "doctors.pay": true, "tasks.manage": true, "admin.approve_requests": true, "admin.view_audit_log": true, "reports.view": true, "reports.export": true, "inbox.view": true, "inbox.reply": true, "tags.manage": true, "automation.view": true, "doctors.pay_orders": true, "cash.cash_in": true}'::jsonb
  union all
  select 'doctor', 'doctor', true,
         '{"patients.view": true, "patients.alerts.view": true, "visits.record": true, "room.use": true}'::jsonb
  union all
  select 'room_assistant', 'room_assistant', false,
         '{"patients.view": true, "patients.create": true, "patients.alerts.view": true, "queue.manage": true, "tts.words": true, "visits.record": true}'::jsonb
  union all
  select 'cashier', 'cashier', false,
         '{"patients.view": true, "billing.collect": true, "cash.manage": true, "expenses.record": true, "doctors.pay": true}'::jsonb
$$;

update public.roles r
   set permissions = r.permissions || (select jsonb_object_agg(c.key, true) from public.permission_catalogue() c),
       updated_at = now()
 where r.key in ('owner', 'synapse_team')
   and exists (select 1 from public.permission_catalogue() c where not (r.permissions ? c.key));

update public.roles r
   set permissions = r.permissions || '{"doctors.pay_orders": true, "cash.cash_in": true}'::jsonb, updated_at = now()
 where r.key in ('accountant', 'branch_manager')
   and r.permissions ->> 'doctors.pay' = 'true' and not r.permissions ? 'doctors.pay_orders';
