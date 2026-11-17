-- Many vaults a day (one per receptionist shift): a PC may open a new cash day on the same business date
-- after the last one was closed. "At most one open per PC" stays a client rule (DayGuard) that is checked on open.
-- Without this, record_money's `on conflict do nothing` silently dropped the second vault of the day.
alter table public.cash_days drop constraint if exists cash_days_device_date_key;
create index if not exists cash_days_device_date_idx on public.cash_days (device_id, business_date);
