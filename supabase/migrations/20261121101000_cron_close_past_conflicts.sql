-- Slice 010 / T027: close open booking conflicts whose day has passed (org-local date), daily via pg_cron.
create or replace function public.close_past_booking_conflicts()
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_n int;
begin
  with closed as (
    update public.booking_conflicts c
       set status = 'closed',
           closed_at = now(),
           closed_reason = 'day_passed'
      from public.organizations o
     where o.id = c.org_id
       and c.status = 'open'
       and c.date < (now() at time zone o.timezone)::date
    returning c.id
  )
  select count(*) into v_n from closed;
  return v_n;
end;
$$;

revoke all on function public.close_past_booking_conflicts() from public, anon, authenticated;

do $cron$
begin
  perform cron.unschedule('close-past-booking-conflicts')
    where exists (select 1 from cron.job where jobname = 'close-past-booking-conflicts');
  perform cron.schedule('close-past-booking-conflicts', '30 0 * * *',
    $$select public.close_past_booking_conflicts()$$);
end;
$cron$;
