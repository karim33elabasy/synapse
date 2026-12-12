-- QA2 F53 (High): collecting an instalment must pay THAT instalment (specs/032 §D).
--
-- Before: a plan-only agreement (made on a treatment plan, no invoice) took its collection as a plain deposit
-- with nothing linking it to the plan, so `_payment_schedule_paid` never counted it, the instalment stayed due
-- and a second press took the same instalment again (and the FIFO split could spill onto an unrelated invoice).
--
-- Now every instalment collection carries the agreement and the instalment it pays:
--   payments.schedule_id / payments.schedule_seq   (payment or deposit rows only; nullable, additive)
-- * On an agreement with an invoice the money is still an ordinary payment ON THAT INVOICE (paid is counted from the
--   invoice as before); the link only says which instalment it was collected for (receipt number and date on the row).
-- * On a plan-only agreement the money is a deposit LINKED to the agreement: it counts as paid on the agreement until
--   it is spent on one of the plan's invoices (then the credit use counts there instead; never twice).
-- * A trigger refuses a link that does not name a real instalment of a live agreement of the same clinic, and a
--   collection of an instalment that was already collected in full (net of refunds) - the second press, or a second
--   PC with the same row. A retry of the same payment id is not a second collection.
-- Additive: new nullable columns, an index, a trigger, `create or replace` of the paid rule.

alter table public.payments add column if not exists schedule_id uuid;
alter table public.payments add column if not exists schedule_seq integer;

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'payments_schedule_fk') then
    alter table public.payments add constraint payments_schedule_fk
      foreign key (schedule_id, org_id) references public.payment_schedules (id, org_id);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'payments_schedule_link') then
    alter table public.payments add constraint payments_schedule_link check (
      (schedule_id is null and schedule_seq is null)
      or (schedule_id is not null and schedule_seq is not null and schedule_seq >= 0
          and kind in ('payment', 'deposit')));
  end if;
end $$;

create index if not exists payments_schedule_idx on public.payments (schedule_id, schedule_seq)
  where schedule_id is not null;

-- What a collection may name, checked on every insert (record_money is the only writer).
create or replace function public._payments_schedule_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_sched public.payment_schedules;
  v_row jsonb;
  v_amount bigint;
  v_got bigint;
begin
  if new.schedule_id is null then
    return new;
  end if;
  -- The same payment sent twice (a retry) is not a second collection.
  if exists (select 1 from public.payments p where p.id = new.id) then
    return new;
  end if;
  select * into v_sched from public.payment_schedules s where s.id = new.schedule_id and s.org_id = new.org_id;
  if v_sched.id is null or v_sched.status <> 'active' or v_sched.contact_id is distinct from new.contact_id then
    raise exception 'instalment_not_found' using errcode = '23514', constraint = 'payments_schedule_link';
  end if;
  select e into v_row from jsonb_array_elements(v_sched.instalments) e
   where (e ->> 'seq')::int = new.schedule_seq limit 1;
  if v_row is null then
    raise exception 'instalment_not_found' using errcode = '23514', constraint = 'payments_schedule_link';
  end if;
  v_amount := (v_row ->> 'amount_minor')::bigint;
  -- What was collected for this instalment so far, net of refunds of those collections.
  select coalesce(sum(p.amount_minor), 0) into v_got
  from public.payments p
  where p.org_id = new.org_id
    and ((p.schedule_id = new.schedule_id and p.schedule_seq = new.schedule_seq and p.kind in ('payment', 'deposit'))
         or p.reverses_payment_id in (select q.id from public.payments q
                                       where q.org_id = new.org_id and q.schedule_id = new.schedule_id
                                         and q.schedule_seq = new.schedule_seq and q.kind in ('payment', 'deposit')));
  if v_got + new.amount_minor > v_amount then
    raise exception 'instalment_already_collected' using errcode = '23514', constraint = 'payments_instalment_once';
  end if;
  return new;
end;
$$;
revoke all on function public._payments_schedule_guard() from public, anon, authenticated;

drop trigger if exists payments_schedule_guard on public.payments;
create trigger payments_schedule_guard before insert on public.payments
  for each row execute function public._payments_schedule_guard();

-- What is paid on an agreement: the net of the payments on its live invoices (its own invoice, and the invoices of
-- the visits its treatment plan's steps were done in) PLUS the deposits collected for it that the patient has not
-- spent as credit (a deposit spent on one of the plan's invoices counts there, as the credit use; spent on any
-- other invoice it is gone from the plan, so the instalment is not shown paid with money that went elsewhere).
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
  ),
  live as (
    select inv.id from inv where not exists (select 1 from public.invoice_voids v where v.invoice_id = inv.id)
  ),
  on_invoices as (
    select coalesce(sum(p.amount_minor), 0)::bigint as net
    from public.payments p where p.invoice_id in (select id from live)
  ),
  spent as (
    select coalesce(sum(p.amount_minor), 0)::bigint as used
    from public.payments p join s on p.org_id = s.org_id and p.contact_id = s.contact_id
    where p.kind = 'credit_use' and p.amount_minor > 0
      and not exists (select 1 from public.invoice_voids v where v.invoice_id = p.invoice_id)
  ),
  linked as (
    select coalesce(sum(p.amount_minor), 0)::bigint as net
    from public.payments p
    where (p.kind = 'deposit' and p.schedule_id = p_id)
       or (p.kind = 'refund' and p.reverses_payment_id in (select q.id from public.payments q
                                                           where q.schedule_id = p_id and q.kind = 'deposit'))
  )
  select (on_invoices.net + greatest(0, linked.net - spent.used))::bigint
  from on_invoices, linked, spent
$$;
revoke all on function public._payment_schedule_paid(uuid) from public, anon, authenticated;
