-- Growth engine part 3 (specs/018, M9, US5): the admin console's read functions for ads (FR-039, FR-040).
--   * platform_ads_list(): every clinic with an ad connection (live, sample, or accounts kept from one): state, mode,
--     last pull and its result, spend yesterday and this month per ad account currency (the account's own days),
--     tracking rate of the last 30 days, outcomes of the last 7 days per state, Meta's match quality (null: not
--     stored yet), and the alerts of the last 48 hours (M8's nightly kinds, M2's broken token, M6's refusals).
--   * platform_ads_clinic(org): ads_status(org) (M2/M3: settings, accounts, pulls, rates, Pull now left) and the same
--     figures, with the alerts of the last 14 days.
--   * platform_ads_outcomes(org, state, limit): counts per state, outcome and reason this week, the top refusal
--     reasons, and a sample of outcomes of one state (refused by default) with hashed fields only: the phone as its
--     SHA-256, the click id as present or not, never its value. Replaces M6's ads_outcomes_summary for the console.
-- Platform admins and the service role only (_platform_need, spec 017): a clinic member, even the owner, is refused
-- (`not_allowed`). The meta-ads Edge Function's `status` and `outcomes` actions call them. Read only. No drop,
-- delete or truncate. Safe to run again. Needs M1–M8.

-- The alert kinds the console shows.
create or replace function public._ads_alert_kinds()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['ads_token_expiring', 'ads_token_broken', 'ads_pull_failed', 'ads_spend_stale', 'ads_no_result',
               'ads_tracking_broken', 'ads_outcomes_refused']
$$;

-- The figures of one clinic shared by the list and the clinic page.
create or replace function public._ads_console_figures(p_org uuid, p_alert_hours integer)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with acc as (
    select a.*, public._ads_account_yday(a.timezone_name, a.is_sample) as yday
      from public.ad_accounts a
     where a.org_id = p_org and a.state = 'connected'),
  ref as (
    select coalesce(max(acc.yday),
                    (now() at time zone coalesce((select o.timezone from public.organizations o where o.id = p_org),
                                                 'Africa/Cairo'))::date - 1) as d
      from acc)
  select jsonb_build_object(
    'spend', coalesce((
      select jsonb_agg(jsonb_build_object('currency', x.currency, 'yesterday', x.yday,
               'yesterday_minor', x.y_minor, 'month_minor', x.m_minor) order by x.currency)
        from (select acc.currency, max(acc.yday) as yday,
                     coalesce(sum((select coalesce(sum(d.spend_minor), 0) from public.ad_spend_days d
                                    where d.account_id = acc.id and d.org_id = p_org and d.day = acc.yday)), 0)::bigint as y_minor,
                     coalesce(sum((select coalesce(sum(d.spend_minor), 0) from public.ad_spend_days d
                                    where d.account_id = acc.id and d.org_id = p_org
                                      and d.day between date_trunc('month', acc.yday)::date and acc.yday)), 0)::bigint as m_minor
                from acc group by acc.currency) x), '[]'::jsonb),
    'tracking', public._ads_tracking(p_org, (select ref.d - 29 from ref), (select ref.d from ref)),
    'outcomes_week', (select jsonb_build_object(
        'waiting', count(*) filter (where o.state in ('waiting', 'claimed')),
        'sent', count(*) filter (where o.state = 'sent'),
        'accepted', count(*) filter (where o.state = 'accepted'),
        'refused', count(*) filter (where o.state = 'refused'),
        'skipped', count(*) filter (where o.state = 'skipped'),
        'too_late', count(*) filter (where o.state = 'too_late'))
        from public.ad_outcomes o where o.org_id = p_org and o.created_at > now() - interval '7 days'),
    -- Meta's event match quality is not read from Meta yet (backlog: the dataset quality API); null until it is.
    'match_quality', null,
    'alerts', coalesce((
      select jsonb_agg(jsonb_build_object('action', a.action, 'at', a.at, 'detail', a.detail) order by a.at desc)
        from (select x.action, x.at, x.detail from public.platform_audit x
               where x.org_id = p_org and x.action = any (public._ads_alert_kinds())
                 and x.at > now() - make_interval(hours => greatest(coalesce(p_alert_hours, 48), 1))
               order by x.at desc limit 50) a), '[]'::jsonb))
$$;

-- Every clinic with an ad connection (or accounts kept from one), alerts first.
create or replace function public.platform_ads_list()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public._platform_need(null, false);
  return coalesce((
    select jsonb_agg(x.j order by x.alerts desc, x.broken desc, x.name)
      from (select o.name, (s.state = 'broken') as broken,
                   jsonb_array_length(f -> 'alerts') as alerts,
                   jsonb_build_object(
                     'org_id', o.id, 'name', o.name, 'mode', s.mode, 'state', s.state,
                     'broken_reason', s.broken_reason, 'test_mode', s.test_mode, 'send_outcomes', s.send_outcomes,
                     'last_pull_at', s.last_pull_at, 'last_pull_state', s.last_pull_state,
                     'spend_updated_at', s.spend_updated_at, 'token_expires_at', s.token_expires_at,
                     'accounts', (select count(*) from public.ad_accounts a where a.org_id = o.id and a.state = 'connected'))
                   || f as j
              from public.ad_settings s
              join public.organizations o on o.id = s.org_id
              cross join lateral public._ads_console_figures(s.org_id, 48) f
             where s.deleted_at is null
               and (s.mode <> 'off' or exists (select 1 from public.ad_accounts a where a.org_id = s.org_id))) x),
    '[]'::jsonb);
end;
$$;

-- One clinic: the connection (ads_status) with the figures and the alerts of the last 14 days.
create or replace function public.platform_ads_clinic(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public._platform_need(null, false);
  if not exists (select 1 from public.ad_settings s where s.org_id = p_org) then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  return public.ads_status(p_org) || public._ads_console_figures(p_org, 24 * 14);
end;
$$;

-- One clinic's outcomes (FR-038, FR-039): this week's counts, the top refusal reasons and a sample of one state.
create or replace function public.platform_ads_outcomes(p_org uuid, p_state text default 'refused',
                                                        p_limit integer default 10)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_state text := coalesce(p_state, 'refused');
begin
  perform public._platform_need(null, false);
  if v_state not in ('waiting', 'claimed', 'sent', 'accepted', 'refused', 'skipped', 'too_late') then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.ad_settings s where s.org_id = p_org) then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  return (
    select jsonb_build_object(
      'send_outcomes', s.send_outcomes, 'send_outcomes_at', s.send_outcomes_at, 'test_mode', s.test_mode,
      'blocked_events', s.blocked_events, 'mode', s.mode, 'state', v_state,
      'event_map', (select ps.value from public.platform_settings ps where ps.key = 'ads_event_map'),
      'match_quality', null,
      'week', coalesce((select jsonb_agg(jsonb_build_object('state', w.state, 'reason', w.reason, 'kind', w.kind,
                           'count', w.n) order by w.state, w.kind, w.reason)
                          from (select x.state, x.reason, x.kind, count(*) as n from public.ad_outcomes x
                                 where x.org_id = p_org and x.created_at > now() - interval '7 days'
                                 group by x.state, x.reason, x.kind) w), '[]'::jsonb),
      'top_reasons', coalesce((select jsonb_agg(jsonb_build_object('reason', t.reason, 'count', t.n)
                                 order by t.n desc, t.reason)
                                 from (select x.reason, count(*) as n from public.ad_outcomes x
                                        where x.org_id = p_org and x.state = 'refused'
                                          and x.created_at > now() - interval '7 days'
                                        group by x.reason order by count(*) desc limit 5) t), '[]'::jsonb),
      'items', coalesce((select jsonb_agg(r.j order by r.at desc nulls last)
                           from (select coalesce(x.answered_at, x.updated_at) as at, jsonb_build_object(
                                   'kind', x.kind, 'state', x.state, 'reason', x.reason, 'meta_message', x.meta_message,
                                   'is_test', x.is_test, 'answered_at', x.answered_at, 'created_at', x.created_at,
                                   'event', (public._ads_event(x.id) #- '{user_data,ctwa_clid}')
                                     || jsonb_build_object('has_click_id',
                                          (public._ads_event(x.id) #> '{user_data,ctwa_clid}') is not null)) as j
                                   from public.ad_outcomes x
                                  where x.org_id = p_org and x.state = v_state
                                  order by coalesce(x.answered_at, x.updated_at) desc nulls last
                                  limit greatest(1, least(coalesce(p_limit, 10), 50))) r), '[]'::jsonb))
      from public.ad_settings s where s.org_id = p_org);
end;
$$;

revoke all on function public._ads_alert_kinds() from public, anon, authenticated;
revoke all on function public._ads_console_figures(uuid, integer) from public, anon, authenticated;
do $do$
declare
  f text;
begin
  foreach f in array array['public.platform_ads_list()', 'public.platform_ads_clinic(uuid)',
                           'public.platform_ads_outcomes(uuid,text,integer)'] loop
    execute format('revoke all on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated, service_role', f);
  end loop;
end
$do$;
