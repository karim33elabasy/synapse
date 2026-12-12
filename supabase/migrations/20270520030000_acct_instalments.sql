-- Accounts round 3 (specs/032 §D): instalment plans for long treatments (orthodontics, implants).
--
--   payment_schedules  the agreement: what the patient pays and when. Attached to an invoice (the recommended
--                      path: ONE invoice for the agreed total) and/or a treatment plan (treatment_plan_id; the
--                      other path: an invoice per visit, the plan's visits carry the invoices). The instalments
--                      (down payment = seq 0, then 1..N) live in ONE jsonb column so the agreement and its total
--                      always travel together (a PC never holds a header without its rows, so the totals rule
--                      can never be half-synced).
--
-- Never a second ledger: collections stay ordinary payments (record_money). What is paid on the agreement is
-- the net of the payments on its invoices (payments + credit used - refunds; a held payment is not in the
-- payments table, so it is outside like every total). It is allocated to the instalments oldest due first, so
-- each one is paid / partly paid / due / overdue, worked out each time (a refund or a void re-opens the latest
-- instalments by itself; nothing is stored).
--
-- Server rules (trigger, so every write path is checked): the instalments add up to the agreed total, to the
-- piastre; an agreement on an invoice has exactly that invoice's total; a voided invoice takes no new agreement.
-- Written only through save_payment_schedule (billing.collect or billing.issue; the owner always).
-- Read like invoices (readiness D1 map).
--
-- Also (round 2 Low finding): an expense that pays a vendor's bills can never name a doctor or a patient's
-- service line (the bill on account already charged the doctor the lab cost: it would be charged twice).
-- Additive only.

create table if not exists public.payment_schedules (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  branch_id          uuid,
  contact_id         uuid not null,
  invoice_id         uuid,
  treatment_plan_id  uuid,
  total_minor        bigint not null check (total_minor > 0),
  currency           text not null check (currency ~ '^[A-Z]{3}$'),
  instalments        jsonb not null default '[]'::jsonb,
  status             text not null default 'active' check (status in ('active', 'cancelled')),
  note               text check (note is null or char_length(note) <= 300),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  server_received_at timestamptz not null default now(),
  constraint payment_schedules_id_org_key unique (id, org_id),
  constraint payment_schedules_link check (invoice_id is not null or treatment_plan_id is not null),
  constraint payment_schedules_branch_fk foreign key (branch_id, org_id) references public.branches (id, org_id),
  constraint payment_schedules_contact_fk foreign key (contact_id, org_id) references public.contacts (id, org_id),
  constraint payment_schedules_invoice_fk foreign key (invoice_id, org_id) references public.invoices (id, org_id),
  constraint payment_schedules_plan_fk foreign key (treatment_plan_id, org_id)
    references public.treatment_plans (id, org_id)
);
create unique index if not exists payment_schedules_invoice_key on public.payment_schedules (invoice_id)
  where invoice_id is not null and status = 'active';
create index if not exists payment_schedules_contact_idx on public.payment_schedules (contact_id, org_id);
create index if not exists payment_schedules_plan_idx on public.payment_schedules (treatment_plan_id, org_id)
  where treatment_plan_id is not null;
create index if not exists payment_schedules_org_idx on public.payment_schedules (org_id, status);
create index if not exists payment_schedules_branch_fk_idx on public.payment_schedules (branch_id, org_id);
create index if not exists payment_schedules_created_by_idx on public.payment_schedules (created_by);
create index if not exists payment_schedules_updated_by_idx on public.payment_schedules (updated_by);
create index if not exists payment_schedules_device_idx on public.payment_schedules (device_id);

alter table public.payment_schedules enable row level security;
revoke all on public.payment_schedules from public, anon, authenticated;
grant select on public.payment_schedules to authenticated;
do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'payment_schedules'
                 and policyname = 'payment_schedules_select') then
    create policy payment_schedules_select on public.payment_schedules for select to authenticated
      using (org_id in (select public.my_orgs_with_any(array['billing.collect', 'billing.issue', 'visits.record',
                                                             'billing.review', 'reports.view'])));
  end if;
end $$;

create or replace trigger payment_schedules_stamp before insert or update on public.payment_schedules
  for each row execute function public.stamp_server_received_at();

-- The rules of an agreement, on every write.
create or replace function public._payment_schedule_check()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_n int;
  v_sum numeric := 0;
  v_seqs int;
  e jsonb;
  v_inv public.invoices;
  v_plan_contact uuid;
begin
  if jsonb_typeof(new.instalments) is distinct from 'array' then
    raise exception 'bad_schedule' using errcode = 'P0001', detail = 'instalments';
  end if;
  v_n := jsonb_array_length(new.instalments);
  if v_n < 1 or v_n > 120 then
    raise exception 'bad_schedule' using errcode = 'P0001', detail = 'count';
  end if;
  for e in select * from jsonb_array_elements(new.instalments) loop
    if jsonb_typeof(e) <> 'object' or jsonb_typeof(e -> 'amount_minor') <> 'number'
       or jsonb_typeof(e -> 'seq') <> 'number'
       or (e ->> 'amount_minor')::numeric <> trunc((e ->> 'amount_minor')::numeric)
       or (e ->> 'amount_minor')::numeric <= 0
       or (e ->> 'seq')::numeric not between 0 and 120 then
      raise exception 'bad_schedule' using errcode = 'P0001', detail = 'instalment';
    end if;
    begin
      perform (e ->> 'due_on')::date;
    exception when others then
      raise exception 'bad_schedule' using errcode = 'P0001', detail = 'due_on';
    end;
    if e ->> 'due_on' is null then
      raise exception 'bad_schedule' using errcode = 'P0001', detail = 'due_on';
    end if;
    v_sum := v_sum + (e ->> 'amount_minor')::numeric;
  end loop;
  select count(distinct (x ->> 'seq')::int) into v_seqs from jsonb_array_elements(new.instalments) x;
  if v_seqs <> v_n then
    raise exception 'bad_schedule' using errcode = 'P0001', detail = 'seq';
  end if;
  if v_sum <> new.total_minor then
    raise exception 'bad_schedule' using errcode = 'P0001', detail = 'total';
  end if;

  if new.treatment_plan_id is not null then
    select p.contact_id into v_plan_contact from public.treatment_plans p
     where p.id = new.treatment_plan_id and p.org_id = new.org_id and p.deleted_at is null;
    if v_plan_contact is null then
      raise exception 'bad_schedule' using errcode = 'P0001', detail = 'plan';
    end if;
    new.contact_id := v_plan_contact;
  end if;
  if new.invoice_id is not null then
    select * into v_inv from public.invoices i where i.id = new.invoice_id and i.org_id = new.org_id;
    if v_inv.id is null then
      raise exception 'bad_schedule' using errcode = 'P0001', detail = 'invoice';
    end if;
    if new.total_minor <> v_inv.total_minor then
      raise exception 'bad_schedule' using errcode = 'P0001', detail = 'invoice_total';
    end if;
    if new.status = 'active' and exists (select 1 from public.invoice_voids v where v.invoice_id = new.invoice_id) then
      if tg_op = 'INSERT' then
        raise exception 'bad_schedule' using errcode = 'P0001', detail = 'invoice_voided';
      elsif old.invoice_id is distinct from new.invoice_id or old.status <> 'active' then
        raise exception 'bad_schedule' using errcode = 'P0001', detail = 'invoice_voided';
      end if;
    end if;
    new.contact_id := v_inv.contact_id;
    new.branch_id := coalesce(new.branch_id, v_inv.branch_id);
  end if;
  return new;
end;
$$;
revoke all on function public._payment_schedule_check() from public, anon, authenticated;

create or replace trigger payment_schedules_check before insert or update on public.payment_schedules
  for each row execute function public._payment_schedule_check();

-- Write (insert or edit) one agreement. A PATCH from a PC carries only the changed columns: they are laid over the
-- row the server holds. Idempotent on id.
create or replace function public.save_payment_schedule(p_row jsonb)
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
  v_role_key text;
  v_old public.payment_schedules;
  v_new jsonb;
  v_device uuid;
begin
  if p_row is null or jsonb_typeof(p_row) <> 'object' then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'row';
  end if;
  begin
    v_id := (p_row ->> 'id')::uuid;
    v_org := (p_row ->> 'org_id')::uuid;
    v_author := coalesce(nullif(p_row ->> 'updated_by', ''), nullif(p_row ->> 'created_by', ''))::uuid;
    v_device := nullif(p_row ->> 'device_id', '')::uuid;
  exception when invalid_text_representation then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'id';
  end;
  select * into v_old from public.payment_schedules s where s.id = v_id;
  if v_old.id is not null then
    v_org := coalesce(v_org, v_old.org_id);
    if v_org <> v_old.org_id then
      raise exception 'bad_row' using errcode = 'P0001', detail = 'org';
    end if;
  end if;
  if v_id is null or v_org is null or v_author is null then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'id';
  end if;

  select m.user_id, m.is_active, r.permissions, r.key into v_user, v_active, v_perms, v_role_key
  from public.members m join public.roles r on r.id = m.role_id and r.org_id = m.org_id
  where m.id = v_author and m.org_id = v_org;
  if v_user is distinct from (select auth.uid()) then
    raise exception 'not_author' using errcode = 'P0001';
  end if;
  if not coalesce(v_active, false)
     or (v_role_key is distinct from 'owner' and coalesce(v_perms ->> 'billing.collect', '') <> 'true'
         and coalesce(v_perms ->> 'billing.issue', '') <> 'true') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  perform public._licence_assert_write(v_org, now());

  v_new := coalesce(to_jsonb(v_old), '{}'::jsonb)
           || (p_row - array['org_id', 'created_at', 'created_by', 'server_received_at', 'currency'])
           || jsonb_build_object(
                'id', v_id, 'org_id', v_org,
                'status', coalesce(nullif(p_row ->> 'status', ''), v_old.status, 'active'),
                'currency', coalesce(v_old.currency, (select o.currency from public.organizations o where o.id = v_org)),
                'created_by', coalesce(v_old.created_by, v_author), 'updated_by', v_author,
                'created_at', coalesce(v_old.created_at, now()), 'updated_at', now(),
                'device_id', case when exists (select 1 from public.devices d where d.id = v_device and d.org_id = v_org)
                                  then v_device else v_old.device_id end);
  if jsonb_typeof(v_new -> 'instalments') = 'string' then
    v_new := jsonb_set(v_new, '{instalments}', (v_new ->> 'instalments')::jsonb);
  end if;

  begin
    if v_old.id is null then
      insert into public.payment_schedules
      select * from jsonb_populate_record(null::public.payment_schedules, v_new);
    else
      update public.payment_schedules s set
        (branch_id, contact_id, invoice_id, treatment_plan_id, total_minor, instalments, status, note, updated_at,
         updated_by, device_id) =
        (select r.branch_id, r.contact_id, r.invoice_id, r.treatment_plan_id, r.total_minor, r.instalments,
                r.status, r.note, r.updated_at, r.updated_by, r.device_id
         from jsonb_populate_record(null::public.payment_schedules, v_new) r)
      where s.id = v_id;
    end if;
  exception
    when check_violation or not_null_violation or foreign_key_violation or invalid_text_representation
         or unique_violation then
      raise exception 'bad_schedule' using errcode = 'P0001', detail = sqlerrm;
  end;
  return jsonb_build_object('id', v_id);
end;
$$;
revoke execute on function public.save_payment_schedule(jsonb) from public, anon;
grant execute on function public.save_payment_schedule(jsonb) to authenticated;

-- What is paid on an agreement: the net of the payments on its live invoices (its own invoice, and the invoices of
-- the visits its treatment plan's steps were done in).
create or replace function public._payment_schedule_paid(p_id uuid)
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  with s as (select * from public.payment_schedules where id = p_id),
  inv as (
    select s.invoice_id as id from s where s.invoice_id is not null
    union
    select i.id from s join public.invoices i on i.org_id = s.org_id
     where s.treatment_plan_id is not null
       and i.visit_id in (select t.visit_id from public.treatment_plan_items t
                           where t.plan_id = s.treatment_plan_id and t.deleted_at is null and t.visit_id is not null)
  )
  select coalesce(sum(p.amount_minor), 0)::bigint
  from public.payments p
  where p.invoice_id in (select inv.id from inv
                          where not exists (select 1 from public.invoice_voids v where v.invoice_id = inv.id))
$$;
revoke all on function public._payment_schedule_paid(uuid) from public, anon, authenticated;

-- Each instalment of an agreement with what is paid of it, oldest due first, and its state on [p_on]
-- (default: today in the clinic's time zone): paid / partly_paid / due / overdue; stopped when the agreement is
-- cancelled or its invoice was voided. Readable by whoever reads invoices.
create or replace function public.payment_schedule_lines(p_id uuid, p_on date default null)
returns table (seq int, due_on date, amount_minor bigint, paid_minor bigint, status text)
language sql
stable
security definer
set search_path = ''
as $$
  with s as (
    select ps.*,
           coalesce(p_on, (now() at time zone coalesce(o.timezone, 'Africa/Cairo'))::date) as today,
           public._payment_schedule_paid(ps.id) as paid,
           ps.status = 'cancelled'
             or (ps.invoice_id is not null
                 and exists (select 1 from public.invoice_voids v where v.invoice_id = ps.invoice_id)) as stopped
    from public.payment_schedules ps join public.organizations o on o.id = ps.org_id
    where ps.id = p_id
      and (ps.org_id in (select public.my_orgs_with_any(array['billing.collect', 'billing.issue', 'visits.record',
                                                              'billing.review', 'reports.view']))
           or (select auth.uid()) is null)
  ),
  items as (
    select (e ->> 'seq')::int as seq, (e ->> 'due_on')::date as due_on, (e ->> 'amount_minor')::bigint as amt,
           s.paid, s.today, s.stopped
    from s, jsonb_array_elements(s.instalments) e
  ),
  cum as (
    select items.*, sum(amt) over (order by due_on, seq rows between unbounded preceding and current row) as upto
    from items
  ),
  alloc as (
    select cum.*, greatest(0, least(amt, paid - (upto - amt)))::bigint as got from cum
  )
  select seq, due_on, amt, got,
         case when stopped then 'stopped'
              when got >= amt then 'paid'
              when due_on < today then 'overdue'
              when got > 0 then 'partly_paid'
              else 'due' end
  from alloc
  order by due_on, seq
$$;
revoke execute on function public.payment_schedule_lines(uuid, date) from public, anon;
grant execute on function public.payment_schedule_lines(uuid, date) to authenticated;

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'powersync')
     and not exists (select 1 from pg_publication_tables where pubname = 'powersync'
                     and schemaname = 'public' and tablename = 'payment_schedules') then
    alter publication powersync add table public.payment_schedules;
  end if;
end $$;

-- Round 2 Low: an expense that pays a vendor's bills never names a doctor or a patient's service line.
create or replace function public._expense_pays_vendor_guard()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.pays_vendor and (new.invoice_line_id is not null or new.doctor_id is not null) then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'pays_vendor_with_service',
      hint = 'Paying a vendor''s bills cannot also charge a doctor or a patient''s service (the bill already did).';
  end if;
  return new;
end;
$$;
revoke all on function public._expense_pays_vendor_guard() from public, anon, authenticated;

create or replace trigger expenses_pays_vendor_guard before insert or update on public.expenses
  for each row execute function public._expense_pays_vendor_guard();
