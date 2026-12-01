-- specs/024 US6 (T045, FR-042, FR-046): "this page earned you X" — visit → form open → request / lead → booking →
-- arrival → cash, per page, variant, campaign (utm_campaign, ad id) and QR code, for a date range, from our own rows.
--   * People: each person counts once, at their FIRST submission on the site in the period (the anchor); a booking,
--     an arrival and cash count from the anchor on, with 018's definitions: a booking is `_appt_is_booking` created at
--     or after the anchor, an arrival is a queue ticket, cash is payments (payment, deposit, refund) within 90 days.
--   * Visits and form opens are the edge's daily totals (`site_daily_stats`); a variant B has its own slug, so its
--     visits are its own row. QR scans come from `site_qr_daily`. Campaigns have no visit count (only QR scans).
--   * `sites.view` sees counts; money (cash, spend, return) only with `reports.money_ads` (else null).
--   * No names, phones or ids of people: totals only.
--   * A / B verdict: judged by bookings, then by leads, only above the minimum sample (platform settings `sites.
--     ab_min_visits` 100 per variant, `ab_min_bookings` 10, `ab_min_leads` 20); a winner needs a 20 % better rate.
-- No daily rollup: the query reads one site's submissions of the range (index site_id, org_id, created_at) and the
-- people's appointments / tickets / payments through their contact indexes; enough for one clinic.
-- Also `ads_report_pages`: for 018's ad-to-cash report, the pages that leads of each ad came through.
-- Non-destructive.

create or replace function public._site_verdict(p_va bigint, p_vb bigint, p_ba bigint, p_bb bigint, p_la bigint,
                                               p_lb bigint, p_cfg jsonb)
returns jsonb
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_min_visits int := coalesce((p_cfg ->> 'ab_min_visits')::int, 100);
  v_min_book int := coalesce((p_cfg ->> 'ab_min_bookings')::int, 10);
  v_min_leads int := coalesce((p_cfg ->> 'ab_min_leads')::int, 20);
  ra numeric;
  rb numeric;
  v_basis text;
begin
  if least(p_va, p_vb) < v_min_visits then
    return jsonb_build_object('verdict', 'not_enough_data', 'basis', null);
  end if;
  if p_ba + p_bb >= v_min_book then
    v_basis := 'bookings';
    ra := p_ba::numeric / p_va;
    rb := p_bb::numeric / p_vb;
  elsif p_la + p_lb >= v_min_leads then
    v_basis := 'leads';
    ra := p_la::numeric / p_va;
    rb := p_lb::numeric / p_vb;
  else
    return jsonb_build_object('verdict', 'not_enough_data', 'basis', null);
  end if;
  return jsonb_build_object('basis', v_basis, 'verdict',
    case when rb >= ra * 1.2 and rb > ra then 'b' when ra >= rb * 1.2 and ra > rb then 'a' else 'no_clear_winner' end);
end;
$$;

create or replace function public.site_report(p_org uuid, p_from date, p_to date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.view', false);
  cfg jsonb := public._site_settings();
  v_money boolean := public.has_permission(p_org, 'reports.money_ads');
  v_tz text;
  v_ccy text;
  v_today date;
  v_from_ts timestamptz;
  v_to_ts timestamptz;
  v_out jsonb;
begin
  if p_from is null or p_to is null or p_to < p_from or p_to - p_from > 400 then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  select coalesce(nullif(o.timezone, ''), 'Africa/Cairo'), coalesce(o.currency, 'EGP') into v_tz, v_ccy
    from public.organizations o where o.id = p_org;
  v_today := (now() at time zone v_tz)::date;
  v_from_ts := p_from::timestamp at time zone v_tz;
  v_to_ts := (p_to + 1)::timestamp at time zone v_tz;

  with
  pg as (
    select p.id, p.slug, p.kind, p.title, p.position, p.variant_of, p.deleted_at, p.archived_at
      from public.site_pages p where p.site_id = s.id and p.org_id = p_org),
  vmap as (
    select distinct b.slug, a.slug as base from pg b join pg a on a.id = b.variant_of),
  st as (
    select d.page_slug as slug, sum(d.visits)::bigint as visits, sum(d.form_opens)::bigint as form_opens
      from public.site_daily_stats d
     where d.site_id = s.id and d.org_id = p_org and d.day between p_from and p_to
     group by d.page_slug),
  sub0 as (
    select x.id, x.contact_id, x.created_at, x.page_slug, x.source, x.is_new_lead,
           row_number() over (partition by x.contact_id order by x.created_at, x.id) as rn
      from public.site_submissions x
     where x.site_id = s.id and x.org_id = p_org and x.contact_id is not null
       and x.created_at >= v_from_ts and x.created_at < v_to_ts),
  req as (
    select sub0.page_slug as slug, count(*)::bigint as requests from sub0 group by sub0.page_slug),
  p as (
    select x.contact_id, x.created_at, x.page_slug as slug, coalesce(vm.base, x.page_slug) as base,
           case when vm.base is not null then 'b' end as variant, x.is_new_lead,
           x.source ->> 'ad_id' as ad_id,
           case when x.source ->> 'utm_source' = 'qr' then x.source ->> 'utm_campaign' end as qr_code,
           nullif(x.source ->> 'utm_campaign', '') as campaign,
           exists (select 1 from public.appointments a where a.org_id = p_org and a.contact_id = x.contact_id
                      and a.deleted_at is null and public._appt_is_booking(a.status, a.cancel_reason_code)
                      and a.created_at >= x.created_at) as booked,
           exists (select 1 from public.queue_tickets q where q.org_id = p_org and q.contact_id = x.contact_id
                      and q.deleted_at is null and q.created_at >= x.created_at) as came,
           coalesce((select sum(m.amount_minor) from public.payments m
                      where m.org_id = p_org and m.contact_id = x.contact_id
                        and m.kind in ('payment', 'deposit', 'refund')
                        and m.paid_at >= x.created_at and m.paid_at < x.created_at + interval '90 days'), 0)::bigint
             as paid_90
      from sub0 x left join vmap vm on vm.slug = x.page_slug
     where x.rn = 1),
  -- One row per page slug (a variant B is its own row, marked with its base page).
  pages as (
    select k.slug, coalesce(vm.base, k.slug) as base, case when vm.base is not null then 'b'
                                                         when exists (select 1 from vmap v2 where v2.base = k.slug) then 'a' end as variant,
           pgx.kind, pgx.title, pgx.position, pgx.archived_at is not null as archived,
           pgx.id is null or (pgx.deleted_at is not null and pgx.archived_at is null) as removed,
           coalesce(st.visits, 0) as visits, coalesce(st.form_opens, 0) as form_opens,
           coalesce(req.requests, 0) as requests,
           (select count(*) from p where p.slug = k.slug) as leads,
           (select count(*) from p where p.slug = k.slug and p.is_new_lead) as new_leads,
           (select count(*) from p where p.slug = k.slug and p.booked) as booked,
           (select count(*) from p where p.slug = k.slug and p.came) as came,
           (select count(*) from p where p.slug = k.slug and p.paid_90 > 0) as paying,
           (select coalesce(sum(p.paid_90), 0) from p where p.slug = k.slug)::bigint as paid_90
      from (select slug from pg where deleted_at is null union select slug from st union select slug from req) k
      left join vmap vm on vm.slug = k.slug
      left join lateral (select * from pg where pg.slug = k.slug order by pg.deleted_at nulls first limit 1) pgx on true
      left join st on st.slug = k.slug
      left join req on req.slug = k.slug),
  camp as (
    select case when p.qr_code is not null then 'qr' when p.ad_id is not null then 'ad'
                when p.campaign is not null then 'utm' else 'none' end as kind,
           coalesce(p.qr_code, p.ad_id, p.campaign, '') as key,
           count(*) as leads, count(*) filter (where p.is_new_lead) as new_leads,
           count(*) filter (where p.booked) as booked, count(*) filter (where p.came) as came,
           count(*) filter (where p.paid_90 > 0) as paying, sum(p.paid_90)::bigint as paid_90
      from p group by 1, 2),
  -- Spend of the period per ad (account currency), converted to the clinic's currency as 018 does.
  sm as (
    select d.ad_meta_id, date_trunc('month', d.day)::date as month, a.currency, sum(d.spend_minor) as spend
      from public.ad_spend_days d join public.ad_accounts a on a.id = d.account_id
     where d.org_id = p_org and d.day between p_from and p_to
       and d.ad_meta_id in (select c.key from camp c where c.kind = 'ad')
     group by 1, 2, 3),
  sa as (
    select sm.ad_meta_id, sum(sm.spend)::bigint as spend, min(sm.currency) as currency,
           case when bool_and(sm.currency = v_ccy or r.rate_ppm is not null)
                then sum(case when sm.currency = v_ccy then sm.spend
                              else round(sm.spend::numeric * r.rate_ppm / 1000000) end)::bigint end as spend_ccy
      from sm
      left join lateral (
        select x.rate_ppm from public.ad_fx_rates x
         where x.org_id = p_org and x.from_currency = sm.currency and x.to_currency = v_ccy and x.month <= sm.month
         order by x.month desc limit 1) r on sm.currency <> v_ccy
     group by sm.ad_meta_id),
  qr as (
    select q.id, q.code, q.name, q.page_slug, q.retired_at is not null as retired,
           coalesce((select sum(d.scans) from public.site_qr_daily d
                      where d.qr_id = q.id and d.day between p_from and p_to), 0)::bigint as scans
      from public.site_qr_codes q where q.site_id = s.id and q.org_id = p_org),
  ab as (
    select a.id as a_id, a.slug as a_slug, b.id as b_id, b.slug as b_slug, b.archived_at is not null as archived,
           coalesce((select visits from st where st.slug = a.slug), 0) as va,
           coalesce((select visits from st where st.slug = b.slug), 0) as vb,
           (select count(*) from p where p.slug = a.slug) as la, (select count(*) from p where p.slug = b.slug) as lb,
           (select count(*) from p where p.slug = a.slug and p.booked) as ba,
           (select count(*) from p where p.slug = b.slug and p.booked) as bb,
           (select count(*) from p where p.slug = a.slug and p.came) as ca,
           (select count(*) from p where p.slug = b.slug and p.came) as cb,
           (select coalesce(sum(p.paid_90), 0) from p where p.slug = a.slug)::bigint as pa,
           (select coalesce(sum(p.paid_90), 0) from p where p.slug = b.slug)::bigint as pb
      from pg b join pg a on a.id = b.variant_of
     where (b.deleted_at is null and a.deleted_at is null) or b.archived_at >= v_from_ts)
  select jsonb_build_object(
    'period', jsonb_build_object('from', p_from, 'to', p_to),
    'currency', v_ccy,
    'money', v_money,
    'still_counting', v_today < p_to + 90,
    'totals', jsonb_build_object(
      'visits', (select coalesce(sum(visits), 0) from st), 'form_opens', (select coalesce(sum(form_opens), 0) from st),
      'requests', (select count(*) from sub0), 'leads', (select count(*) from p),
      'new_leads', (select count(*) from p where p.is_new_lead), 'booked', (select count(*) from p where p.booked),
      'came', (select count(*) from p where p.came), 'paying', (select count(*) from p where p.paid_90 > 0),
      'paid_90_minor', case when v_money then (select coalesce(sum(p.paid_90), 0) from p) end,
      'qr_scans', (select coalesce(sum(scans), 0) from qr)),
    'pages', coalesce((select jsonb_agg(jsonb_build_object(
        'slug', pages.slug, 'base', pages.base, 'variant', pages.variant, 'kind', pages.kind, 'title', pages.title,
        'archived', pages.archived, 'removed', pages.removed, 'visits', pages.visits, 'form_opens', pages.form_opens,
        'requests', pages.requests, 'leads', pages.leads, 'new_leads', pages.new_leads, 'booked', pages.booked,
        'came', pages.came, 'paying', pages.paying,
        'paid_90_minor', case when v_money then pages.paid_90 end)
        order by pages.position nulls last, pages.slug) from pages), '[]'::jsonb),
    'campaigns', coalesce((select jsonb_agg(jsonb_build_object(
        'kind', c.kind, 'key', c.key,
        'name', case when c.kind = 'qr' then (select qr.name from qr where qr.code = c.key)
                     when c.kind = 'ad' then (select o.name from public.ad_objects o
                                               where o.org_id = p_org and o.level = 'ad' and o.meta_id = c.key) end,
        'scans', case when c.kind = 'qr' then (select qr.scans from qr where qr.code = c.key) end,
        'leads', c.leads, 'new_leads', c.new_leads, 'booked', c.booked, 'came', c.came, 'paying', c.paying,
        'paid_90_minor', case when v_money then c.paid_90 end,
        'spend_minor', case when v_money and c.kind = 'ad' then coalesce(sa.spend_ccy, case when sa.ad_meta_id is null then 0 end) end,
        'spend_account_minor', case when v_money and c.kind = 'ad' then coalesce(sa.spend, 0) end,
        'account_currency', case when v_money and c.kind = 'ad' then sa.currency end,
        'return_x', case when v_money and c.kind = 'ad' and sa.spend_ccy > 0
                         then round(c.paid_90::numeric / sa.spend_ccy, 2) end)
        order by c.booked desc, c.leads desc, c.key)
      from camp c left join sa on c.kind = 'ad' and sa.ad_meta_id = c.key), '[]'::jsonb),
    'qr', coalesce((select jsonb_agg(jsonb_build_object(
        'id', qr.id, 'code', qr.code, 'name', qr.name, 'page_slug', qr.page_slug, 'retired', qr.retired,
        'scans', qr.scans, 'leads', coalesce(c.leads, 0), 'booked', coalesce(c.booked, 0), 'came', coalesce(c.came, 0),
        'paying', coalesce(c.paying, 0), 'paid_90_minor', case when v_money then coalesce(c.paid_90, 0) end)
        order by qr.retired, qr.scans desc, qr.code)
      from qr left join camp c on c.kind = 'qr' and c.key = qr.code), '[]'::jsonb),
    'ab', coalesce((select jsonb_agg(jsonb_build_object(
        'page_id', ab.a_id, 'page_slug', ab.a_slug, 'variant_id', ab.b_id, 'variant_slug', ab.b_slug,
        'archived', ab.archived,
        'min_visits', coalesce((cfg ->> 'ab_min_visits')::int, 100),
        'min_bookings', coalesce((cfg ->> 'ab_min_bookings')::int, 10),
        'variants', jsonb_build_array(
          jsonb_build_object('variant', 'a', 'slug', ab.a_slug, 'visits', ab.va, 'leads', ab.la, 'booked', ab.ba,
                             'came', ab.ca, 'paid_90_minor', case when v_money then ab.pa end),
          jsonb_build_object('variant', 'b', 'slug', ab.b_slug, 'visits', ab.vb, 'leads', ab.lb, 'booked', ab.bb,
                             'came', ab.cb, 'paid_90_minor', case when v_money then ab.pb end)))
        || public._site_verdict(ab.va, ab.vb, ab.ba, ab.bb, ab.la, ab.lb, cfg)
        order by ab.a_slug) from ab), '[]'::jsonb))
    into v_out;
  return v_out;
end;
$$;

/**
 * For 018's ad-to-cash report (US6 AS5): per ad, the site pages its leads came through (people whose first touch is a
 * form touch with that ad id, first touch in the period). The report's figures keep 018's definitions; this only adds
 * the page as a step of the path. `reports.money_ads`, as `ads_report`.
 */
create or replace function public.ads_report_pages(p_org uuid, p_from date, p_to date)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_tz text;
begin
  if not (public.has_permission(p_org, 'reports.money_ads') or public.is_platform_admin()) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_org is null or p_from is null or p_to is null or p_to < p_from or p_to - p_from > 400 then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  select coalesce(nullif(o.timezone, ''), 'Africa/Cairo') into v_tz from public.organizations o where o.id = p_org;
  return coalesce((
    select jsonb_agg(jsonb_build_object('ad_id', z.ad_id, 'pages', z.pages) order by z.ad_id)
      from (select y.ad_id, jsonb_agg(jsonb_build_object('slug', y.page_slug, 'leads', y.n) order by y.n desc, y.page_slug) as pages
              from (select t.ad_id, x.page_slug, count(distinct c.id) as n
                      from public.contacts c
                      join public.ad_touches t on t.id = c.first_touch_id and t.channel = 'form' and t.ad_id is not null
                      join public.site_submissions x on x.touch_id = t.id
                     where c.org_id = p_org and c.deleted_at is null and c.merged_into_id is null
                       and t.org_id = p_org
                       and t.touched_at >= p_from::timestamp at time zone v_tz
                       and t.touched_at < (p_to + 1)::timestamp at time zone v_tz
                     group by t.ad_id, x.page_slug) y
             group by y.ad_id) z), '[]'::jsonb);
end;
$$;

revoke all on function public._site_verdict(bigint, bigint, bigint, bigint, bigint, bigint, jsonb) from public, anon, authenticated;
revoke all on function public.site_report(uuid, date, date) from public, anon;
revoke all on function public.ads_report_pages(uuid, date, date) from public, anon;
grant execute on function public.site_report(uuid, date, date) to authenticated;
grant execute on function public.ads_report_pages(uuid, date, date) to authenticated;
