-- Spec 024, T028: life rule for raw request details (SEC-024). Holds a DELETE: applied by the owner / main session,
-- never by an agent.
--   * site_submissions.ip_hash is cleared 30 days after the submission (the submission stays with the lead);
--   * site_ip_hits rows older than one day are removed (they only feed the per-IP limits);
--   * daily totals (site_daily_stats) are kept.
-- Runs every night at 02:40 UTC through pg_cron.

create or replace function public.sites_life_rule()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_cleared int;
  v_removed int;
begin
  update public.site_submissions set ip_hash = null
   where ip_hash is not null and created_at < now() - interval '30 days';
  get diagnostics v_cleared = row_count;
  delete from public.site_ip_hits where minute < now() - interval '1 day';
  get diagnostics v_removed = row_count;
  return jsonb_build_object('ip_hash_cleared', v_cleared, 'ip_hits_removed', v_removed);
end;
$$;
revoke all on function public.sites_life_rule() from public, anon, authenticated;

do $do$
begin
  if not exists (select 1 from cron.job where jobname = 'sites-life-rule') then
    perform cron.schedule('sites-life-rule', '40 2 * * *', 'select public.sites_life_rule()');
  end if;
end
$do$;
