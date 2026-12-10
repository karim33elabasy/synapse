-- QA integration: 20270550100500 (site clicks) redefined site_stats_add and dropped the 80 % / 100 % cap alerts that
-- 20270325010100 added (pgTAP 024_sites_security tests 32 and 34). Restored: the alerts of the sites in a batch.
-- Also: site_domains is for the server only (the site-domain function uses the service role): no grant for anon.
create or replace function public.site_stats_add(p_rows jsonb)
returns integer
language plpgsql
security definer
set search_path = ''
as $function$
declare
  r jsonb;
  s public.sites;
  v_day date;
  v_visits int;
  v_opens int;
  v_wa int;
  v_call int;
  v_n int := 0;
  v_sites uuid[] := '{}';
  v_site uuid;
begin
  if jsonb_typeof(p_rows) is distinct from 'array' or jsonb_array_length(p_rows) > 500 then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  for r in select * from jsonb_array_elements(p_rows) loop
    continue when jsonb_typeof(r) <> 'object';
    select * into s from public.sites x
     where x.subdomain = public._site_host_label(r ->> 'host') and x.deleted_at is null;
    continue when s.id is null;
    continue when coalesce(r ->> 'page', '-') !~ '^(|[a-z0-9-]{1,40})$'
               or coalesce(r ->> 'day', '') !~ '^\d{4}-\d{2}-\d{2}$'
               or coalesce(r ->> 'visits', '0') !~ '^\d{1,6}$' or coalesce(r ->> 'form_opens', '0') !~ '^\d{1,6}$'
               or coalesce(r ->> 'wa_clicks', '0') !~ '^\d{1,6}$' or coalesce(r ->> 'call_clicks', '0') !~ '^\d{1,6}$';
    v_day := (r ->> 'day')::date;
    continue when v_day not between current_date - 2 and current_date + 1;
    v_visits := coalesce((r ->> 'visits')::int, 0);
    v_opens := coalesce((r ->> 'form_opens')::int, 0);
    v_wa := coalesce((r ->> 'wa_clicks')::int, 0);
    v_call := coalesce((r ->> 'call_clicks')::int, 0);
    insert into public.site_daily_stats (site_id, page_slug, day, org_id, visits, form_opens, wa_clicks, call_clicks)
    values (s.id, r ->> 'page', v_day, s.org_id, v_visits, v_opens, v_wa, v_call)
    on conflict (site_id, page_slug, day) do update
      set visits = public.site_daily_stats.visits + excluded.visits,
          form_opens = public.site_daily_stats.form_opens + excluded.form_opens,
          wa_clicks = public.site_daily_stats.wa_clicks + excluded.wa_clicks,
          call_clicks = public.site_daily_stats.call_clicks + excluded.call_clicks;
    v_n := v_n + 1;
    v_sites := array_append(v_sites, s.id);
  end loop;
  for v_site in select distinct x from unnest(v_sites) x loop
    perform public._site_cap_alerts(v_site);
  end loop;
  return v_n;
end;
$function$;

revoke all on public.site_domains from anon, authenticated;
