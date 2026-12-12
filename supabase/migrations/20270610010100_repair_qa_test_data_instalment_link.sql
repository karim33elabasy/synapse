-- DATA REPAIR (test data only), QA2 F53. Not a schema change; a no-op on any database that does not hold these rows.
--
-- The QA clinic ("Elmagd") collected the first instalment (2,000.00, receipt QUBA-N-R000001) of its 12,000.00 plan
-- BEFORE collections were linked to instalments: the money was taken as a plain deposit, so the plan still showed
-- that instalment as due and a second Collect took it again (receipt QUBA-O-R000002: 300.00 allocated to the
-- unrelated invoice QUBA-L-I000002 and 1,700.00 more credit).
--
-- Repair: link the 2,000.00 deposit to the plan's instalment 0, so the plan, Instalments due, Money at a glance and the
-- patient's card agree (instalment 0 collected with its receipt, the next instalment due). Receipt QUBA-O-R000002 is
-- left as it is: the patient did owe the 300.00 on that invoice, and the 1,700.00 stays as the patient's credit.
-- `payments` is insert-only, so the update runs with that one trigger switched off, inside this migration's transaction.

do $$
declare
  v_pay constant uuid := 'fbb786e5-65c3-41bd-9927-97a8927c314a';
  v_sched constant uuid := '9d99cd9f-5122-4fbc-9b00-54b9e0f5142d';
begin
  if exists (select 1 from public.payments p
              where p.id = v_pay and p.receipt_no = 'QUBA-N-R000001' and p.kind = 'deposit'
                and p.amount_minor = 200000 and p.schedule_id is null)
     and exists (select 1 from public.payment_schedules s
                  where s.id = v_sched and s.contact_id = (select contact_id from public.payments where id = v_pay)) then
    alter table public.payments disable trigger payments_insert_only;
    update public.payments set schedule_id = v_sched, schedule_seq = 0 where id = v_pay;
    alter table public.payments enable trigger payments_insert_only;
  end if;
end $$;
