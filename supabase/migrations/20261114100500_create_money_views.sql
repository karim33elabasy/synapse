-- Money views (specs/005 data-model §11). Balances are never stored (constitution III).

-- Net paid on an invoice: payments and credit used on it, minus refunds.
create view public.v_invoice_state with (security_invoker = true) as
select i.org_id,
       i.id as invoice_id,
       coalesce(sum(p.amount_minor) filter (where p.kind in ('payment', 'credit_use')), 0)::bigint as paid_minor,
       coalesce(-sum(p.amount_minor) filter (where p.kind = 'refund'), 0)::bigint as refunded_minor,
       case
         when v.id is not null then 'void'
         when coalesce(sum(p.amount_minor), 0) = i.total_minor then 'paid'
         when coalesce(sum(p.amount_minor), 0) > i.total_minor then 'overpaid'
         when coalesce(sum(p.amount_minor), 0) > 0 then 'partly_paid'
         else 'open'
       end as status
from public.invoices i
left join public.invoice_voids v on v.invoice_id = i.id
left join public.payments p on p.invoice_id = i.id
group by i.org_id, i.id, i.total_minor, v.id;

-- What a patient owes (positive) or has in credit (negative).
create view public.v_contact_balance with (security_invoker = true) as
select c.org_id,
       c.id as contact_id,
       (coalesce((select sum(i.total_minor) from public.invoices i
                  where i.contact_id = c.id and not exists (
                    select 1 from public.invoice_voids v where v.invoice_id = i.id)), 0)
        - coalesce((select sum(p.amount_minor) from public.payments p
                    where p.contact_id = c.id), 0))::bigint as owed_minor
from public.contacts c;

-- Numbers used more than once; must be empty (the admin console shows the count).
create view public.v_money_numbers_check with (security_invoker = true) as
select org_id, 'invoice'::text as kind, number, count(*)::int as n
from public.invoices group by org_id, number having count(*) > 1
union all
select org_id, 'receipt', receipt_no, count(distinct group_id)::int
from public.payments group by org_id, receipt_no having count(distinct group_id) > 1;
