-- Spec 024 US9: idempotency keys of the online booking are needed only for a few minutes (a double submit, a retry
-- after a dropped connection). Keys older than 2 days are removed every night (pg_cron `site-booking-keys-clean`).
-- Contains a DELETE: applied by the main session, not by the build agent.
create or replace function public.site_booking_keys_clean()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_n integer;
begin
  delete from public.site_booking_keys where created_at < now() - interval '2 days';
  get diagnostics v_n = row_count;
  return v_n;
end;
$$;
revoke all on function public.site_booking_keys_clean() from public, anon, authenticated;

select cron.schedule('site-booking-keys-clean', '17 3 * * *', 'select public.site_booking_keys_clean()')
where exists (select 1 from pg_extension where extname = 'pg_cron')
  and not exists (select 1 from cron.job where jobname = 'site-booking-keys-clean');
