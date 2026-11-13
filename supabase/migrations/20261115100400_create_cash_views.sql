-- Cash day views (specs/006 data-model §8, research R3). Expected cash is computed, never stored:
-- opening + cash payments and deposits - cash refunds - transfers out (a reversal adds back).
-- Credit use and non-cash methods never count.

create view public.v_cash_day with (security_invoker = true) as
select d.org_id,
       d.id as cash_day_id,
       d.opening_minor,
       coalesce((select sum(p.amount_minor) from public.payments p
                 join public.payment_methods m on m.id = p.payment_method_id
                 where p.cash_day_id = d.id and m.kind = 'cash' and p.amount_minor > 0), 0)::bigint
         as cash_in_minor,
       coalesce((select sum(p.amount_minor) from public.payments p
                 join public.payment_methods m on m.id = p.payment_method_id
                 where p.cash_day_id = d.id and m.kind = 'cash' and p.amount_minor < 0), 0)::bigint
         as cash_out_minor,
       coalesce((select sum(t.amount_minor) from public.cash_transfers t
                 where t.cash_day_id = d.id), 0)::bigint as transfers_minor,
       (d.opening_minor
        + coalesce((select sum(p.amount_minor) from public.payments p
                    join public.payment_methods m on m.id = p.payment_method_id
                    where p.cash_day_id = d.id and m.kind = 'cash'), 0)
        - coalesce((select sum(t.amount_minor) from public.cash_transfers t
                    where t.cash_day_id = d.id), 0))::bigint as expected_minor,
       exists (select 1 from public.cash_day_closings c where c.cash_day_id = d.id) as closed
from public.cash_days d;

-- Rows that reached the server after their day had already been closed.
create view public.v_cash_day_late with (security_invoker = true) as
select p.org_id, p.cash_day_id, 'payments'::text as entity, p.id as entity_id
from public.payments p
join public.cash_day_closings c on c.cash_day_id = p.cash_day_id
where p.server_received_at > c.server_received_at
union all
select t.org_id, t.cash_day_id, 'cash_transfers', t.id
from public.cash_transfers t
join public.cash_day_closings c on c.cash_day_id = t.cash_day_id
where t.server_received_at > c.server_received_at;
