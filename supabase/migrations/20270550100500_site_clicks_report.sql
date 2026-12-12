-- Spec 030: the website's WhatsApp and call buttons, and the owner's site report, counted by PEOPLE.
--  * `site_daily_stats` counts taps on the WhatsApp / call buttons per page and day (`wa_clicks`, `call_clicks`):
--    anonymous, the Worker sends them with the visits (`POST /_api/click`, Worker + sites-public deploy pending).
--    A chat that follows carries the page's code: the person's first WhatsApp touch is that page / campaign.
--  * `_site_messages_code_trigger`: the WhatsApp touch is also the person's LAST touch.
--  * `site_report`: one row per PERSON (merged files count once, through the survivor), people who arrived by WhatsApp
--    from a page count as leads of that page (with their bookings, visits and money), `requests` stays the number of
--    form submissions, and the totals / pages carry the taps (`wa_clicks`, `call_clicks`).
alter table public.site_daily_stats add column if not exists wa_clicks integer not null default 0;
alter table public.site_daily_stats add column if not exists call_clicks integer not null default 0;

create or replace function public.site_stats_add(p_rows jsonb)
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  r jsonb;
  s public.sites;
  v_day date;
  v_visits int;
  v_opens int;
  v_wa int;
  v_call int;
  v_n int := 0;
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
  end loop;
  return v_n;
end;
$$;
revoke all on function public.site_stats_add(jsonb) from public, anon, authenticated;

create or replace function pg_temp._rep(t text, a text, b text) returns text language plpgsql as $f$
begin
  if t is null or strpos(t, a) = 0 or strpos(substr(t, strpos(t, a) + 1), a) > 0 then
    raise exception 'site clicks patch: anchor not found exactly once: %', left(a, 80);
  end if;
  return replace(t, a, b);
end $f$;

do $patch$
declare
  v_def text;
begin
  -- the WhatsApp touch is the last touch too
  select pg_get_functiondef('public._site_messages_code_trigger()'::regprocedure) into v_def;
  if v_def not like '%last_touch_id = v_touch%' then
    v_def := pg_temp._rep(v_def,
      'update public.contacts set first_touch_id = v_touch where id = cv.contact_id and first_touch_id is null;',
      'update public.contacts set first_touch_id = coalesce(first_touch_id, v_touch), last_touch_id = v_touch where id = cv.contact_id;');
    execute v_def;
  end if;

  select pg_get_functiondef('public.site_report(uuid,date,date)'::regprocedure) into v_def;
  if v_def like '%sub1 as (%' then return; end if;
  v_def := pg_temp._rep(v_def, $a$  sub0 as (
    select x.id, x.contact_id, x.created_at, x.page_slug, x.source, x.is_new_lead,
           row_number() over (partition by x.contact_id order by x.created_at, x.id) as rn
      from public.site_submissions x
     where x.site_id = s.id and x.org_id = p_org and x.contact_id is not null
       and x.created_at >= v_from_ts and x.created_at < v_to_ts),
$a$, $a$  sub1 as (
    select x.id, coalesce(c2.merged_into_id, c1.merged_into_id, x.contact_id) as contact_id, x.created_at, x.page_slug,
           x.source, x.is_new_lead, 'form'::text as kind
      from public.site_submissions x
      left join public.contacts c1 on c1.id = x.contact_id
      left join public.contacts c2 on c2.id = c1.merged_into_id
     where x.site_id = s.id and x.org_id = p_org and x.contact_id is not null
       and x.created_at >= v_from_ts and x.created_at < v_to_ts
    union all
    select t.id, coalesce(c2.merged_into_id, c1.merged_into_id, t.contact_id), t.touched_at,
           split_part(regexp_replace(t.source_url, '^https://[^/]+/', ''), '/', 1),
           jsonb_strip_nulls(jsonb_build_object('utm_campaign', case when t.headline like 'page:%' then null else t.headline end)),
           coalesce(c1.first_touch_id = t.id, false), 'wa'
      from public.ad_touches t
      left join public.contacts c1 on c1.id = t.contact_id
      left join public.contacts c2 on c2.id = c1.merged_into_id
     where t.org_id = p_org and t.channel = 'whatsapp' and t.source_type = 'page' and t.contact_id is not null
       and t.source_url like 'https://' || s.subdomain || '.%'
       and t.touched_at >= v_from_ts and t.touched_at < v_to_ts),
  sub0 as (
    select sub1.*, row_number() over (partition by sub1.contact_id order by sub1.created_at, sub1.id) as rn from sub1),
$a$);
  v_def := pg_temp._rep(v_def, $a$select sub0.page_slug as slug, count(*)::bigint as requests from sub0 group by sub0.page_slug),$a$,
                               $a$select sub0.page_slug as slug, count(*)::bigint as requests from sub0 where sub0.kind = 'form' group by sub0.page_slug),$a$);
  v_def := pg_temp._rep(v_def, 'a.contact_id = x.contact_id', 'a.contact_id in (select public.contact_ids_of(x.contact_id))');
  v_def := pg_temp._rep(v_def, 'q.contact_id = x.contact_id', 'q.contact_id in (select public.contact_ids_of(x.contact_id))');
  v_def := pg_temp._rep(v_def, 'm.contact_id = x.contact_id', 'm.contact_id in (select public.contact_ids_of(x.contact_id))');
  v_def := pg_temp._rep(v_def, 'sum(d.form_opens)::bigint as form_opens',
                               'sum(d.form_opens)::bigint as form_opens, sum(d.wa_clicks)::bigint as wa_clicks, sum(d.call_clicks)::bigint as call_clicks');
  v_def := pg_temp._rep(v_def, 'coalesce(st.visits, 0) as visits, coalesce(st.form_opens, 0) as form_opens,',
                               'coalesce(st.visits, 0) as visits, coalesce(st.form_opens, 0) as form_opens, coalesce(st.wa_clicks, 0) as wa_clicks, coalesce(st.call_clicks, 0) as call_clicks,');
  v_def := pg_temp._rep(v_def, $a$'requests', (select count(*) from sub0), 'leads', (select count(*) from p),$a$,
                               $a$'requests', (select count(*) from sub0 where kind = 'form'), 'leads', (select count(*) from p),
      'wa_clicks', (select coalesce(sum(wa_clicks), 0) from st), 'call_clicks', (select coalesce(sum(call_clicks), 0) from st),
      'from_whatsapp', (select count(*) from p where p.kind = 'wa'),$a$);
  v_def := pg_temp._rep(v_def, $a$'requests', pages.requests, 'leads', pages.leads,$a$,
                               $a$'requests', pages.requests, 'wa_clicks', pages.wa_clicks, 'call_clicks', pages.call_clicks, 'leads', pages.leads,$a$);
  -- the person's row carries where it came from (form or WhatsApp)
  v_def := pg_temp._rep(v_def, 'x.page_slug as slug, coalesce(vm.base, x.page_slug) as base,', 'x.page_slug as slug, x.kind, coalesce(vm.base, x.page_slug) as base,');
  execute v_def;
end
$patch$;
