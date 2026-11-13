-- The unique key is for drawers only: any account carries the device that made it (the stamp).
drop index public.cash_accounts_device_key;
create unique index cash_accounts_device_key on public.cash_accounts (org_id, device_id)
  where kind = 'drawer' and device_id is not null and deleted_at is null;
