-- Review D item 19 (part 2): removing a PC also ends the Auth sessions used on it, so their refresh tokens stop
-- working and PowerSync (authorised by the JWT alone) stops within the access-token lifetime.
-- Removes rows from auth.sessions (refresh tokens go with them): apply from the main session.
-- `revoke_device` calls it at once for a stolen PC; a replaced PC's sessions end at its cut time, when
-- `_end_due_device_sessions()` runs (pg_cron every 15 minutes, below).

create or replace function public._end_device_sessions(p_device uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_n integer;
begin
  delete from auth.sessions s
  where s.id in (select r.session_id from public.revoked_sessions r
                 where r.device_id = p_device and r.effective_at <= now());
  get diagnostics v_n = row_count;
  return v_n;
end;
$$;
revoke all on function public._end_device_sessions(uuid) from public, anon, authenticated;

create or replace function public._end_due_device_sessions()
returns integer
language sql
security definer
set search_path = ''
as $$
  with gone as (
    delete from auth.sessions s
    where s.id in (select r.session_id from public.revoked_sessions r where r.effective_at <= now())
    returning 1)
  select count(*)::integer from gone;
$$;
revoke all on function public._end_due_device_sessions() from public, anon, authenticated;

select cron.schedule('end-revoked-device-sessions', '*/15 * * * *', 'select public._end_due_device_sessions()')
where exists (select 1 from pg_extension where extname = 'pg_cron')
  and not exists (select 1 from cron.job where jobname = 'end-revoked-device-sessions');
