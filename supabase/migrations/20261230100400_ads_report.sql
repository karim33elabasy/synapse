-- Growth engine part 3 (specs/018, M5, US3): the owner's report "From ad to cash" on the server (research R22).
--
-- ads_report(org, from, to, include_returning) answers one jsonb with the shape of
-- specs/018-ad-to-cash/fixtures/expected_report.json's `new_only` / `with_returning` sections: campaigns → ad sets →
-- ads (each with the figures of FR-016, "also touched", "removed at Meta" and its people), the account line, the
-- buckets of FR-019 (ad not in a connected account, boosted post, direct message, unknown), the tracking rate of
-- FR-020, the marks of FR-021 and the rates of FR-022. The PC's lib/features/ad_cash/data/ad_report_sql.dart applies
-- the same rules to the synced tables (offline); the database is the authority (constitution IV).
--
-- Rules (R22, decisions 4–6):
--   * a person counts for their first ad touch (contacts.first_touch_id) when it falls in the period (clinic days);
--     "returning via ad" when they had a visit, a queue ticket or a payment / deposit before it (only with
--     p_include_returning, FR-018); deleted and merged people never count;
--   * direct message = no first ad touch and a first message without an ad in the period; unknown = no touch at all
--     and created in the period;
--   * booked / came = an appointment / queue ticket created at or after the touch (any later status);
--   * money = payments of kinds payment, deposit and refund (credit use and opening balance never) with paid_at on or
--     after the touch: the first 90 days and in total; a paying patient has a positive 90-day net;
--   * conversations = every ad touch of the ad in the period; spend = the ad's days in the period (account days);
--   * costs and ROAS in the clinic's currency: spend converted per ad and month with that month's rate or the latest
--     earlier one ("last month's rate"), rounded half away from zero, then summed (R21); any division without a base
--     or a missing rate is null with its reason in `dashes`.
--
-- Callable by members holding reports.money_ads, platform admins and the service role (console); refused
-- (`not_allowed`) for everyone else. Read only. Also two indexes the report's reads need. No drop, delete or
-- truncate. Safe to run again.

create index if not exists ad_touches_org_touched_idx on public.ad_touches (org_id, touched_at);
create index if not exists queue_tickets_contact_created_idx on public.queue_tickets (org_id, contact_id, created_at);

-- The figures of one row (an ad, ad set, campaign or the account): costs and ROAS with the reason of each dash.
create or replace function public._ads_figures(p_spend bigint, p_spend_ccy bigint, p_conversations bigint,
  p_meta_conversations bigint, p_leads bigint, p_booked bigint, p_came bigint, p_paying bigint, p_paid_90 bigint,
  p_paid_total bigint, p_still_counting boolean)
returns jsonb
language plpgsql
immutable
set search_path = ''
as $$
declare
  v jsonb;
  v_dash jsonb := '{}'::jsonb;
  v_base text;
begin
  -- Why a cost or ROAS cannot be worked out, before looking at the count.
  v_base := case when p_spend_ccy is null and coalesce(p_spend, 0) > 0 then 'no_rate'
                 when coalesce(p_spend, 0) = 0 then 'no_spend' end;
  v := jsonb_build_object('spend_minor', p_spend, 'conversations', p_conversations,
    'meta_conversations', p_meta_conversations, 'leads', p_leads, 'booked', p_booked, 'came', p_came,
    'paying', p_paying, 'paid_90_minor', p_paid_90, 'paid_total_minor', p_paid_total,
    'still_counting', p_still_counting);
  v := v || jsonb_build_object(
    'cost_per_lead_minor', case when v_base is null and p_leads > 0 then round(p_spend_ccy::numeric / p_leads)::bigint end,
    'cost_per_booking_minor', case when v_base is null and p_booked > 0 then round(p_spend_ccy::numeric / p_booked)::bigint end,
    'cost_per_paying_minor', case when v_base is null and p_paying > 0 then round(p_spend_ccy::numeric / p_paying)::bigint end,
    'roas_x1000', case when v_base is null then round(p_paid_90::numeric * 1000 / p_spend_ccy)::bigint end);
  if v_base is not null then
    v_dash := jsonb_build_object('cost_per_lead_minor', v_base, 'cost_per_booking_minor', v_base,
                                 'cost_per_paying_minor', v_base, 'roas_x1000', v_base);
  else
    if p_leads = 0 then v_dash := v_dash || '{"cost_per_lead_minor": "no_leads"}'; end if;
    if p_booked = 0 then v_dash := v_dash || '{"cost_per_booking_minor": "no_bookings"}'; end if;
    if p_paying = 0 then v_dash := v_dash || '{"cost_per_paying_minor": "no_paying"}'; end if;
  end if;
  if v_dash <> '{}'::jsonb then
    v := v || jsonb_build_object('dashes', v_dash);
  end if;
  return v;
end;
$$;

create or replace function public.ads_report(p_org uuid, p_from date, p_to date,
                                             p_include_returning boolean default false)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_tz text;
  v_ccy text;
  v_today date;
  v_from_ts timestamptz;
  v_to_ts timestamptz;
  v_still boolean;
  v_out jsonb;
begin
  if not (public.has_permission(p_org, 'reports.money_ads') or public.is_platform_admin()
          or coalesce((select auth.role()), '') = 'service_role') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_org is null or p_from is null or p_to is null or p_to < p_from or p_to - p_from > 400 then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  select coalesce(o.timezone, 'Africa/Cairo'), coalesce(o.currency, 'EGP') into v_tz, v_ccy
    from public.organizations o where o.id = p_org;
  if v_tz is null then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  v_today := (now() at time zone v_tz)::date;
  v_from_ts := p_from::timestamp at time zone v_tz;
  v_to_ts := (p_to + 1)::timestamp at time zone v_tz;
  v_still := v_today < p_to + 90;

  with
  ad as (
    select o.meta_id, o.parent_meta_id as adset_id, o.name, o.removed_at_meta is not null as removed
      from public.ad_objects o where o.org_id = p_org and o.level = 'ad'),
  -- Every touch of the period with its bucket (an ad of a connected account, a boosted post, another account's ad,
  -- or a message without an ad).
  touch as (
    select t.id, t.contact_id, t.ad_id, t.touched_at,
           case when t.ad_id is null then 'direct'
                when exists (select 1 from ad where ad.meta_id = t.ad_id) then 'ad'
                when t.source_type = 'post' then 'post'
                else 'not_connected' end as bucket
      from public.ad_touches t
     where t.org_id = p_org and t.touched_at >= v_from_ts and t.touched_at < v_to_ts),
  live as (
    select c.id, c.code, c.full_name, c.first_touch_id, c.created_at
      from public.contacts c
     where c.org_id = p_org and c.deleted_at is null and c.merged_into_id is null
       and c.lifecycle is distinct from 'merged'),
  -- The period's people, grouped per person first (R23): their anchor moment and bucket.
  p0 as (
    select c.id, c.code, c.full_name, t.touched_at as anchor, t.ad_id, t.bucket
      from live c join touch t on t.id = c.first_touch_id
    union all
    select c.id, c.code, c.full_name, d.at, null, 'direct'
      from live c
      join (select x.contact_id, min(x.touched_at) as at from public.ad_touches x
             where x.org_id = p_org and x.ad_id is null group by x.contact_id) d on d.contact_id = c.id
     where c.first_touch_id is null and d.at >= v_from_ts and d.at < v_to_ts
    union all
    select c.id, c.code, c.full_name, c.created_at, null, 'unknown'
      from live c
     where c.first_touch_id is null and c.created_at >= v_from_ts and c.created_at < v_to_ts
       and not exists (select 1 from public.ad_touches x where x.org_id = p_org and x.contact_id = c.id)),
  p1 as (
    select p0.*,
           (p0.bucket in ('ad', 'post', 'not_connected') and (
              exists (select 1 from public.visits v where v.org_id = p_org and v.contact_id = p0.id
                         and v.deleted_at is null and v.visited_at < p0.anchor)
              or exists (select 1 from public.queue_tickets q where q.org_id = p_org and q.contact_id = p0.id
                            and q.deleted_at is null and q.created_at < p0.anchor)
              or exists (select 1 from public.payments m where m.org_id = p_org and m.contact_id = p0.id
                            and m.kind in ('payment', 'deposit') and m.paid_at < p0.anchor))) as returning
      from p0),
  p as (
    select p1.*,
           exists (select 1 from public.appointments a where a.org_id = p_org and a.contact_id = p1.id
                      and a.deleted_at is null and a.created_at >= p1.anchor) as booked,
           exists (select 1 from public.queue_tickets q where q.org_id = p_org and q.contact_id = p1.id
                      and q.deleted_at is null and q.created_at >= p1.anchor) as came,
           coalesce(m.paid_90, 0) as paid_90, coalesce(m.paid_total, 0) as paid_total
      from p1
      left join lateral (
        select sum(x.amount_minor) filter (where x.paid_at < p1.anchor + interval '90 days') as paid_90,
               sum(x.amount_minor) as paid_total
          from public.payments x
         where x.org_id = p_org and x.contact_id = p1.id and x.kind in ('payment', 'deposit', 'refund')
           and x.paid_at >= p1.anchor) m on true
     where p_include_returning or not p1.returning),
  -- Spend per ad and month, converted to the clinic's currency with the month's rate or the latest earlier one.
  sm as (
    select d.ad_meta_id, date_trunc('month', d.day)::date as month, a.currency, sum(d.spend_minor) as spend,
           sum(d.meta_conversations) as meta_conv
      from public.ad_spend_days d join public.ad_accounts a on a.id = d.account_id
     where d.org_id = p_org and d.day between p_from and p_to
     group by 1, 2, 3),
  smr as (
    select sm.*, r.rate_ppm, r.month as rate_month,
           case when sm.currency = v_ccy then sm.spend
                when r.rate_ppm is not null then round(sm.spend::numeric * r.rate_ppm / 1000000)::bigint end as spend_ccy
      from sm
      left join lateral (
        select x.rate_ppm, x.month from public.ad_fx_rates x
         where x.org_id = p_org and x.from_currency = sm.currency and x.to_currency = v_ccy and x.month <= sm.month
         order by x.month desc limit 1) r on sm.currency <> v_ccy),
  sa as (
    select smr.ad_meta_id, sum(smr.spend)::bigint as spend,
           case when bool_and(smr.spend_ccy is not null) then sum(smr.spend_ccy)::bigint end as spend_ccy,
           sum(smr.meta_conv)::bigint as meta_conv
      from smr group by smr.ad_meta_id),
  ca as (select t.ad_id, count(*) as n from touch t where t.bucket = 'ad' group by t.ad_id),
  aa as (
    select t.ad_id, count(distinct t.contact_id) as n
      from touch t join live c on c.id = t.contact_id
      join public.ad_touches f on f.id = c.first_touch_id
     where t.bucket = 'ad' and t.id <> c.first_touch_id and f.ad_id is distinct from t.ad_id
     group by t.ad_id),
  pa as (
    select p.ad_id, count(*) as leads, count(*) filter (where p.booked) as booked,
           count(*) filter (where p.came) as came, count(*) filter (where p.paid_90 > 0) as paying,
           sum(p.paid_90)::bigint as paid_90, sum(p.paid_total)::bigint as paid_total,
           jsonb_agg(jsonb_build_object('contact_id', p.id, 'code', p.code, 'name', p.full_name,
             'first_touch', (p.anchor at time zone v_tz)::date,
             'stage', case when p.paid_90 > 0 then 'paid' when p.came then 'came' when p.booked then 'booked'
                           else 'lead' end,
             'paid_90_minor', p.paid_90, 'paid_total_minor', p.paid_total, 'returning', p.returning)
             order by p.anchor, p.code) as people
      from p where p.bucket = 'ad' group by p.ad_id),
  -- One line per ad with spend, conversations, people or "also touched" in the period.
  al as (
    select ad.meta_id, coalesce(ad.adset_id, '') as adset_id, ad.name, ad.removed,
           coalesce(sa.spend, 0) as spend, case when sa.ad_meta_id is null then 0 else sa.spend_ccy end as spend_ccy,
           sa.meta_conv, coalesce(ca.n, 0) as conv, coalesce(pa.leads, 0) as leads, coalesce(pa.booked, 0) as booked,
           coalesce(pa.came, 0) as came, coalesce(pa.paying, 0) as paying, coalesce(pa.paid_90, 0) as paid_90,
           coalesce(pa.paid_total, 0) as paid_total, coalesce(aa.n, 0) as also,
           coalesce(pa.people, '[]'::jsonb) as people
      from ad
      left join sa on sa.ad_meta_id = ad.meta_id
      left join ca on ca.ad_id = ad.meta_id
      left join aa on aa.ad_id = ad.meta_id
      left join pa on pa.ad_id = ad.meta_id
     where sa.ad_meta_id is not null or ca.ad_id is not null or aa.ad_id is not null or pa.ad_id is not null),
  sl as (
    select al.adset_id, coalesce(s.parent_meta_id, '') as campaign_id, coalesce(s.name, '') as name,
           sum(al.spend)::bigint as spend,
           case when bool_and(al.spend_ccy is not null) then sum(al.spend_ccy)::bigint end as spend_ccy,
           sum(coalesce(al.meta_conv, 0))::bigint as meta_conv, sum(al.conv)::bigint as conv,
           sum(al.leads)::bigint as leads, sum(al.booked)::bigint as booked, sum(al.came)::bigint as came,
           sum(al.paying)::bigint as paying, sum(al.paid_90)::bigint as paid_90,
           sum(al.paid_total)::bigint as paid_total,
           jsonb_agg(public._ads_figures(al.spend, al.spend_ccy, al.conv, al.meta_conv, al.leads, al.booked, al.came,
                       al.paying, al.paid_90, al.paid_total, v_still)
                     || jsonb_build_object('level', 'ad', 'meta_id', al.meta_id, 'name', al.name,
                          'removed_at_meta', al.removed, 'also_touched', al.also, 'people', al.people)
                     order by al.spend desc, al.name, al.meta_id) as ads
      from al
      left join public.ad_objects s on s.org_id = p_org and s.level = 'adset' and s.meta_id = al.adset_id
     group by al.adset_id, s.parent_meta_id, s.name),
  cl as (
    select sl.campaign_id, coalesce(c.name, '') as name, sum(sl.spend)::bigint as spend,
           case when bool_and(sl.spend_ccy is not null) then sum(sl.spend_ccy)::bigint end as spend_ccy,
           sum(sl.meta_conv)::bigint as meta_conv, sum(sl.conv)::bigint as conv, sum(sl.leads)::bigint as leads,
           sum(sl.booked)::bigint as booked, sum(sl.came)::bigint as came, sum(sl.paying)::bigint as paying,
           sum(sl.paid_90)::bigint as paid_90, sum(sl.paid_total)::bigint as paid_total,
           jsonb_agg(public._ads_figures(sl.spend, sl.spend_ccy, sl.conv, sl.meta_conv, sl.leads, sl.booked, sl.came,
                       sl.paying, sl.paid_90, sl.paid_total, v_still)
                     || jsonb_build_object('level', 'adset', 'meta_id', sl.adset_id, 'name', sl.name, 'ads', sl.ads)
                     order by sl.spend desc, sl.name, sl.adset_id) as adsets
      from sl
      left join public.ad_objects c on c.org_id = p_org and c.level = 'campaign' and c.meta_id = sl.campaign_id
     group by sl.campaign_id, c.name),
  acc as (
    select coalesce(sum(cl.spend), 0)::bigint as spend,
           case when bool_and(cl.spend_ccy is not null) is not false then coalesce(sum(cl.spend_ccy), 0) end::bigint as spend_ccy,
           coalesce(sum(cl.meta_conv), 0)::bigint as meta_conv, coalesce(sum(cl.conv), 0)::bigint as conv,
           coalesce(sum(cl.leads), 0)::bigint as leads, coalesce(sum(cl.booked), 0)::bigint as booked,
           coalesce(sum(cl.came), 0)::bigint as came, coalesce(sum(cl.paying), 0)::bigint as paying,
           coalesce(sum(cl.paid_90), 0)::bigint as paid_90, coalesce(sum(cl.paid_total), 0)::bigint as paid_total,
           coalesce(jsonb_agg(public._ads_figures(cl.spend, cl.spend_ccy, cl.conv, cl.meta_conv, cl.leads, cl.booked,
                       cl.came, cl.paying, cl.paid_90, cl.paid_total, v_still)
                     || jsonb_build_object('level', 'campaign', 'meta_id', cl.campaign_id, 'name', cl.name,
                          'adsets', cl.adsets)
                     order by cl.spend desc, cl.name, cl.campaign_id), '[]'::jsonb) as campaigns
      from cl),
  bk as (
    select b.bucket,
           (select count(*) from touch t where t.bucket = b.bucket) as conv,
           count(p.id) as leads, count(p.id) filter (where p.booked) as booked,
           count(p.id) filter (where p.came) as came, count(p.id) filter (where p.paid_90 > 0) as paying,
           coalesce(sum(p.paid_90), 0)::bigint as paid_90, coalesce(sum(p.paid_total), 0)::bigint as paid_total
      from (values ('not_connected'), ('post'), ('direct'), ('unknown')) b(bucket)
      left join p on p.bucket = b.bucket
     group by b.bucket)
  select jsonb_build_object(
    'period', jsonb_build_object('from', p_from, 'to', p_to),
    'include_returning', p_include_returning,
    'clinic_currency', v_ccy,
    'account_currency', (select case when count(distinct a.currency) = 1 then min(a.currency) end
                           from public.ad_accounts a where a.org_id = p_org and a.state = 'connected'),
    'still_counting', v_still,
    'may_change', exists (select 1 from public.ad_spend_days d where d.org_id = p_org
                            and d.day between greatest(p_from, v_today - 6) and p_to),
    'campaigns', acc.campaigns,
    'account', public._ads_figures(acc.spend, acc.spend_ccy, acc.conv, acc.meta_conv, acc.leads, acc.booked,
                 acc.came, acc.paying, acc.paid_90, acc.paid_total, v_still),
    'buckets', (select jsonb_object_agg(bk.bucket,
                  jsonb_build_object('leads', bk.leads, 'booked', bk.booked, 'came', bk.came, 'paying', bk.paying,
                    'paid_90_minor', bk.paid_90, 'paid_total_minor', bk.paid_total, 'still_counting', v_still)
                  || case when bk.bucket = 'unknown' then '{}'::jsonb
                          else jsonb_build_object('conversations', bk.conv) end) from bk),
    'tracking', (select jsonb_build_object(
                   'known_ad', count(*) filter (where p.bucket in ('ad', 'post', 'not_connected')),
                   'direct', count(*) filter (where p.bucket = 'direct'),
                   'unknown', count(*) filter (where p.bucket = 'unknown'),
                   'new_people', count(*)) from p),
    'returning_people', (select count(*) from p where p.returning),
    'rates', (select coalesce(jsonb_agg(distinct jsonb_build_object('from_currency', smr.currency, 'month', smr.month,
                'rate_ppm', smr.rate_ppm, 'rate_month', smr.rate_month)), '[]'::jsonb)
                from smr where smr.currency <> v_ccy),
    'spend_updated_at', (select s.spend_updated_at from public.ad_settings s where s.org_id = p_org))
    into v_out
    from acc;
  return v_out;
end;
$$;

revoke all on function public._ads_figures(bigint, bigint, bigint, bigint, bigint, bigint, bigint, bigint, bigint,
  bigint, boolean) from public, anon, authenticated;
revoke all on function public.ads_report(uuid, date, date, boolean) from public, anon;
grant execute on function public.ads_report(uuid, date, date, boolean) to authenticated, service_role;
