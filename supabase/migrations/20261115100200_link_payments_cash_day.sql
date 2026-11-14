-- payments.cash_day_id (present since slice 005, always empty until now) now points at the cash day.

alter table public.payments
  add constraint payments_cash_day_fk foreign key (cash_day_id, org_id)
  references public.cash_days (id, org_id);

create index payments_cash_day_idx on public.payments (org_id, cash_day_id);
