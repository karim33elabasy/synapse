-- QA2 F53 follow-up (coordinator decision): the app is offline-first, so two PCs can collect the same instalment while
-- offline and the money was physically taken twice. The server must not lose that record (nor break the cash day):
-- the second payment is ACCEPTED, but it is not applied to the already collected instalment. It is kept as the patient's
-- deposit credit (no link to the instalment, so no row is ever over-paid and the schedule stays correct) and a
-- "Instalment collected twice" entry waits in To review (who, the amount, both receipts) so the owner refunds it or
-- keeps it as credit. A link that names no real instalment of the person's live agreement is still refused.

alter table public.review_flags drop constraint if exists review_flags_rule_check;
alter table public.review_flags add constraint review_flags_rule_check check (rule = any (array[
  'over_discount_limit', 'no_permission', 'member_disabled', 'over_refund', 'void_with_payments',
  'licence_expired', 'totals_mismatch', 'late_entry', 'cash_difference', 'expected_mismatch',
  'approval_invalid', 'payment_account_mismatch', 'over_expense_limit', 'account_not_allowed',
  'bad_reversal', 'over_payout_limit', 'clock_backdated', 'clock_future', 'no_pay_order',
  'instalment_double']::text[]));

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
  v_other text;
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
    -- Collected twice (two PCs offline): keep the money as the patient's credit, never over-pay the instalment.
    select string_agg(p.receipt_no, ', ' order by p.paid_at) into v_other
    from public.payments p
    where p.org_id = new.org_id and p.schedule_id = new.schedule_id and p.schedule_seq = new.schedule_seq
      and p.kind in ('payment', 'deposit');
    insert into public.review_flags (org_id, entity, entity_id, rule, details)
    values (new.org_id, 'payments', new.id, 'instalment_double',
            jsonb_build_object('member_id', new.created_by, 'amount_minor', new.amount_minor,
                               'receipt_no', new.receipt_no, 'other_receipts', v_other,
                               'schedule_id', new.schedule_id, 'schedule_seq', new.schedule_seq,
                               'label', coalesce(new.receipt_no, '') || ' / ' || coalesce(v_other, '')))
    on conflict do nothing;
    new.schedule_id := null;
    new.schedule_seq := null;
    if new.kind = 'payment' then
      -- a payment on the agreement's own invoice stays on that invoice (it is real money on it); only the link goes
      null;
    end if;
  end if;
  return new;
end;
$$;
revoke all on function public._payments_schedule_guard() from public, anon, authenticated;
