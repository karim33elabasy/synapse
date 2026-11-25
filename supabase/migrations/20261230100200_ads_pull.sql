-- Growth engine part 3 (specs/018, M3, US2): which days to pull for each connected ad account, the pull runs, the
-- one-transaction save of a pulled range, the "Pull now" limit and the monthly rates.
--
-- Callers: the meta-ads Edge Function with the service role (jobs entry `pull`, console `pull_now` / `set_rate` /
-- `status`); growth_tick (M4) reads ads_pull_targets. Everything here is revoked from public, anon and
-- authenticated.
--
-- A saved range **replaces** the account's stored days of that range (research R4): the rows Meta returned are
-- upserted by their stable id (_uuid_v5(org || ad_meta_id || day), so a replaced day keeps its id on the PCs) and a
-- stored day of the range that Meta no longer returns becomes zero. Nothing is deleted, nothing is added on top of
-- a corrected day, and a half-read range is never stored (only a run still `running` can save, in one transaction).
-- No drop, delete or truncate. Safe to run again.

-- The next range to pull for each connected account (research R4), one row per account:
--   * first: from first_pull_from (or the last 28 days) in 31-day pieces, until the 28-day window is reached;
--   * gap:   after a missed stretch, from pulled_through + 1, at most 90 days back, in 31-day pieces;
--   * nightly: yesterday − 27 … yesterday in the account's time zone, once the account is behind yesterday;
--   * retry: a nightly range after a throttled or failed run tonight (UTC day), at most 4 tries, an hour apart;
--   * now: p_force (console "Pull now"): the next piece, or the 28-day window when nothing is due.
-- Skipped: clinics not in live or sample mode, broken, switched off (app_config switch `ads`), or whose licence
-- cannot write; accounts with a run still running (a run older than 10 minutes is ended `failed` / `timeout` here).
-- A sample account's "yesterday" never passes the sample's last day.
create or replace function public.ads_pull_targets(p_org uuid default null, p_force boolean default false)
returns table (org_id uuid, account_id uuid, meta_account_id text, kind text, from_day date, to_day date,
               mode text, sample_variant text, currency text, is_sample boolean)
language plpgsql
security definer
set search_path = ''
as $$
declare
  a record;
  v_yday date;
  v_from date;
  v_kind text;
  v_tries int;
begin
  update public.ad_pull_runs r set state = 'failed', error_code = 'timeout', ended_at = now()
   where r.state = 'running' and r.started_at < now() - interval '10 minutes';
  for a in
    select x.*, s.mode as s_mode, s.sample_variant as s_variant
      from public.ad_accounts x join public.ad_settings s on s.org_id = x.org_id
     where x.state = 'connected' and s.mode in ('live', 'sample') and s.state <> 'broken'
       and (p_org is null or x.org_id = p_org)
       and (s.mode = 'sample') = x.is_sample
       and public._engine_switch_on(x.org_id, 'ads')
       and coalesce((public._licence_compute(x.org_id, now())).can_write, false)
     order by x.org_id, x.connected_at
  loop
    continue when exists (select 1 from public.ad_pull_runs r where r.account_id = a.id and r.state = 'running');
    v_tries := (select count(*) from public.ad_pull_runs r where r.account_id = a.id
                 and r.state in ('throttled', 'failed') and r.started_at >= date_trunc('day', now()));
    continue when not p_force and (v_tries >= 4 or exists (
      select 1 from public.ad_pull_runs r where r.account_id = a.id and r.state in ('throttled', 'failed')
         and coalesce(r.ended_at, r.started_at) > now() - interval '55 minutes'));
    v_yday := (now() at time zone a.timezone_name)::date - 1;
    if a.is_sample then
      v_yday := least(v_yday, public._ads_sample_last_day());
    end if;
    if a.pulled_through is null then
      v_kind := 'first';
      v_from := greatest(least(coalesce(a.first_pull_from, v_yday - 27), v_yday - 27),
                         (v_yday - interval '12 months')::date);
    elsif a.pulled_through < v_yday - 28 then
      v_kind := case when exists (select 1 from public.ad_pull_runs r where r.account_id = a.id and r.state = 'done'
                                     and r.kind <> 'first') then 'gap' else 'first' end;
      v_from := greatest(a.pulled_through + 1, v_yday - 89);
    elsif a.pulled_through < v_yday or p_force then
      v_kind := case when v_tries > 0 then 'retry' else 'nightly' end;
      v_from := v_yday - 27;
    else
      continue;
    end if;
    if p_force then
      v_kind := 'now';
    end if;
    org_id := a.org_id; account_id := a.id; meta_account_id := a.meta_account_id; kind := v_kind;
    from_day := v_from; to_day := least(v_from + 30, v_yday); mode := a.s_mode; sample_variant := a.s_variant;
    currency := a.currency; is_sample := a.is_sample;
    return next;
  end loop;
end;
$$;

-- A run starts `running` for one account and range; refused while another run of the account is running.
create or replace function public.ads_pull_start(p_account uuid, p_kind text, p_from date, p_to date,
                                                 p_admin uuid default null)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org uuid;
  v_id uuid := gen_random_uuid();
begin
  if coalesce(p_kind, '') not in ('nightly', 'retry', 'now', 'first', 'gap') or p_from is null or p_to is null
     or p_from > p_to or p_to - p_from > 92 then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  select a.org_id into v_org from public.ad_accounts a where a.id = p_account and a.state = 'connected' for update;
  if v_org is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.ad_pull_runs r where r.account_id = p_account and r.state = 'running'
               and r.started_at > now() - interval '10 minutes') then
    raise exception 'busy' using errcode = 'P0001';
  end if;
  insert into public.ad_pull_runs (id, org_id, account_id, kind, from_day, to_day, by_admin)
  values (v_id, v_org, p_account, p_kind, p_from, p_to, p_admin);
  return v_id;
end;
$$;

-- A run that read nothing to save: throttled (retried next hour) or failed (Meta's code, `network`,
-- `unknown_currency`, `no_token`…). A run no longer running is left as it is.
create or replace function public.ads_pull_end(p_run uuid, p_state text, p_code text, p_pages integer default 0)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org uuid;
begin
  if coalesce(p_state, '') not in ('throttled', 'failed') then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  update public.ad_pull_runs set state = p_state, error_code = left(coalesce(p_code, 'unknown'), 60),
         pages = greatest(coalesce(p_pages, 0), 0), ended_at = now()
   where id = p_run and state = 'running'
  returning org_id into v_org;
  if v_org is null then
    return false;
  end if;
  update public.ad_settings set last_pull_at = now(), last_pull_state = p_state, updated_at = now()
   where org_id = v_org;
  return true;
end;
$$;

-- Meta's rows of one pull as a table (names cut to the column limits).
create or replace function public._ads_pull_rows(p_rows jsonb)
returns table (campaign_id text, campaign_name text, adset_id text, adset_name text, ad_id text, ad_name text,
               day date, spend_minor bigint, impressions bigint, clicks bigint, meta_conversations integer)
language sql
immutable
set search_path = ''
as $$
  select x.campaign_id, left(coalesce(x.campaign_name, ''), 400), x.adset_id, left(coalesce(x.adset_name, ''), 400),
         x.ad_id, left(coalesce(x.ad_name, ''), 400), x.day, x.spend_minor, coalesce(x.impressions, 0),
         coalesce(x.clicks, 0), x.meta_conversations
    from jsonb_to_recordset(case when jsonb_typeof(p_rows) = 'array' then p_rows else '[]'::jsonb end)
      as x(campaign_id text, campaign_name text, adset_id text, adset_name text, ad_id text, ad_name text, day date,
           spend_minor bigint, impressions bigint, clicks bigint, meta_conversations integer)
$$;

-- Saves one pulled range in one transaction (research R4, FR-011, FR-014). p_rows: Meta's ad × day rows already
-- in integer minor units: {campaign_id, campaign_name, adset_id, adset_name, ad_id, ad_name, day, spend_minor,
-- impressions, clicks, meta_conversations}. p_removed: the account's ads Meta reports deleted or archived; one of
-- them not returned at the end of the range (or not at all) is marked removed_at_meta, its spend kept.
-- Names follow the latest day (a renamed ad keeps its history under its new name). A run that is not `running`
-- writes nothing.
create or replace function public.ads_pull_save(p_run uuid, p_rows jsonb, p_removed text[] default '{}',
                                                p_pages integer default 1)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.ad_pull_runs;
  v_n int;
  v_zeroed int;
  v_bad int;
  v_last jsonb;
begin
  select * into r from public.ad_pull_runs where id = p_run for update;
  if r.id is null or r.state <> 'running' then
    return jsonb_build_object('result', 'not_running');
  end if;
  if jsonb_typeof(p_rows) is distinct from 'array' then
    raise exception 'invalid_rows' using errcode = 'P0001';
  end if;

  select count(*) into v_bad from public._ads_pull_rows(p_rows) x
   where coalesce(x.campaign_id, '') !~ '^[0-9]{1,30}$' or coalesce(x.adset_id, '') !~ '^[0-9]{1,30}$'
      or coalesce(x.ad_id, '') !~ '^[0-9]{1,30}$' or x.day is null or x.day not between r.from_day and r.to_day
      or x.spend_minor is null or x.spend_minor < 0 or x.impressions < 0 or x.clicks < 0
      or x.meta_conversations < 0;
  if v_bad > 0 or exists (select 1 from public._ads_pull_rows(p_rows) x group by x.ad_id, x.day having count(*) > 1) then
    raise exception 'invalid_rows' using errcode = 'P0001';
  end if;

  -- Campaigns, ad sets and ads: the latest name and parent; first and last day with a row.
  insert into public.ad_objects as o (org_id, account_id, level, meta_id, parent_meta_id, name, first_day, last_day)
  select r.org_id, r.account_id, v.level, v.meta_id, v.parent, v.name, v.first_day, v.last_day
    from (
      select distinct on (lv.level, lv.meta_id) lv.level, lv.meta_id, lv.parent, lv.name,
             min(lv.day) over (partition by lv.level, lv.meta_id) as first_day,
             max(lv.day) over (partition by lv.level, lv.meta_id) as last_day
        from (select 'campaign' as level, x.campaign_id as meta_id, null::text as parent, x.campaign_name as name, x.day
                from public._ads_pull_rows(p_rows) x
              union all
              select 'adset', x.adset_id, x.campaign_id, x.adset_name, x.day from public._ads_pull_rows(p_rows) x
              union all
              select 'ad', x.ad_id, x.adset_id, x.ad_name, x.day from public._ads_pull_rows(p_rows) x) lv
       order by lv.level, lv.meta_id, lv.day desc) v
  on conflict (org_id, level, meta_id) do update set
    account_id = excluded.account_id,
    parent_meta_id = case when excluded.last_day >= coalesce(o.last_day, excluded.last_day)
                          then excluded.parent_meta_id else o.parent_meta_id end,
    name = case when excluded.last_day >= coalesce(o.last_day, excluded.last_day) then excluded.name else o.name end,
    first_day = least(o.first_day, excluded.first_day),
    last_day = greatest(o.last_day, excluded.last_day),
    updated_at = now();

  -- Removed at Meta: deleted or archived there and not returned at the end of the range (or at all).
  v_last := coalesce((select jsonb_object_agg(x.ad_id, x.last_day)
                        from (select y.ad_id, max(y.day) as last_day from public._ads_pull_rows(p_rows) y group by y.ad_id) x),
                     '{}'::jsonb);
  update public.ad_objects o set
    removed_at_meta = case
      when o.meta_id = any (coalesce(p_removed, '{}'))
           and coalesce((v_last ->> o.meta_id)::date, r.from_day - 1) < r.to_day
        then coalesce(o.removed_at_meta, now())
      else null end,
    updated_at = now()
   where o.org_id = r.org_id and o.account_id = r.account_id and o.level = 'ad'
     and (o.meta_id = any (coalesce(p_removed, '{}')) or o.removed_at_meta is not null)
     and o.removed_at_meta is distinct from (case
      when o.meta_id = any (coalesce(p_removed, '{}'))
           and coalesce((v_last ->> o.meta_id)::date, r.from_day - 1) < r.to_day
        then coalesce(o.removed_at_meta, now())
      else null end);

  -- The range's days: Meta's rows replace the stored ones (same id), changed rows only.
  insert into public.ad_spend_days as d (id, org_id, account_id, ad_meta_id, adset_meta_id, campaign_meta_id, day,
                                         spend_minor, impressions, clicks, meta_conversations, run_id, is_recent)
  select public._uuid_v5(r.org_id::text || x.ad_id || x.day::text), r.org_id, r.account_id, x.ad_id, x.adset_id,
         x.campaign_id, x.day, x.spend_minor, x.impressions, x.clicks, x.meta_conversations, p_run,
         x.day >= (current_date - interval '13 months')::date
    from public._ads_pull_rows(p_rows) x
  on conflict (org_id, ad_meta_id, day) do update set
    account_id = excluded.account_id, adset_meta_id = excluded.adset_meta_id,
    campaign_meta_id = excluded.campaign_meta_id, spend_minor = excluded.spend_minor,
    impressions = excluded.impressions, clicks = excluded.clicks, meta_conversations = excluded.meta_conversations,
    run_id = excluded.run_id, is_recent = excluded.is_recent, updated_at = now()
  where (d.account_id, d.adset_meta_id, d.campaign_meta_id, d.spend_minor, d.impressions, d.clicks,
         d.meta_conversations, d.is_recent)
        is distinct from (excluded.account_id, excluded.adset_meta_id, excluded.campaign_meta_id, excluded.spend_minor,
         excluded.impressions, excluded.clicks, excluded.meta_conversations, excluded.is_recent);
  v_n := jsonb_array_length(p_rows);

  -- A stored day of the range that Meta no longer returns is zero now (a correction is never added on top).
  update public.ad_spend_days d set spend_minor = 0, impressions = 0, clicks = 0, meta_conversations = null,
         run_id = p_run, updated_at = now()
   where d.org_id = r.org_id and d.account_id = r.account_id and d.day between r.from_day and r.to_day
     and not exists (select 1 from public._ads_pull_rows(p_rows) x where x.ad_id = d.ad_meta_id and x.day = d.day)
     and (d.spend_minor, d.impressions, d.clicks) is distinct from (0::bigint, 0::bigint, 0::bigint);
  get diagnostics v_zeroed = row_count;

  update public.ad_accounts set pulled_through = greatest(coalesce(pulled_through, r.to_day), r.to_day),
         updated_at = now()
   where id = r.account_id;
  update public.ad_settings set spend_updated_at = now(), last_pull_at = now(), last_pull_state = 'done',
         state = 'connected', broken_reason = null, updated_at = now()
   where org_id = r.org_id;
  update public.ad_pull_runs set state = 'done', rows = v_n, pages = greatest(coalesce(p_pages, 1), 0),
         error_code = null, ended_at = now()
   where id = p_run;
  return jsonb_build_object('result', 'done', 'rows', v_n, 'zeroed', v_zeroed);
end;
$$;

-- "Pull now" (FR-013): 4 runs of kind `now` an hour per clinic. Answers how many are left.
create or replace function public.ads_pull_now_allowed(p_org uuid)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select greatest(4 - (select count(*) from public.ad_pull_runs r
                        where r.org_id = p_org and r.kind = 'now' and r.started_at > now() - interval '1 hour')::int, 0)
$$;

-- The monthly rate (research R21): minor units of the clinic's currency per minor unit of the account's, × 10^6.
create or replace function public.ads_set_rate(p_org uuid, p_month date, p_from text, p_rate_ppm bigint,
                                               p_note text default null, p_admin uuid default null)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_to text := (select o.currency from public.organizations o where o.id = p_org);
  v_id uuid;
begin
  if v_to is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if p_month is null or coalesce(p_from, '') !~ '^[A-Z]{3}$' or coalesce(p_rate_ppm, 0) <= 0
     or char_length(coalesce(p_note, '')) > 200 then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if p_from = v_to then
    raise exception 'same_currency' using errcode = 'P0001';
  end if;
  insert into public.ad_fx_rates as f (org_id, month, from_currency, to_currency, rate_ppm, note, entered_by)
  values (p_org, date_trunc('month', p_month)::date, p_from, v_to, p_rate_ppm, nullif(btrim(p_note), ''), p_admin)
  on conflict (org_id, month, from_currency) do update set
    to_currency = excluded.to_currency, rate_ppm = excluded.rate_ppm, note = excluded.note,
    entered_by = excluded.entered_by, updated_at = now()
  returning f.id into v_id;
  return v_id;
end;
$$;

-- The console's view of one clinic grows the pull runs of the last 14 days, the rates and the "Pull now" left.
create or replace function public.ads_status(p_org uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'settings', (select to_jsonb(s) - 'field_times' - 'device_id' from public.ad_settings s where s.org_id = p_org),
    'has_token', exists (select 1 from public.ad_secrets x join vault.secrets v on v.id = x.token_secret_id
                          where x.org_id = p_org),
    'has_test_code', exists (select 1 from public.ad_secrets x join vault.secrets v on v.id = x.test_code_secret_id
                              where x.org_id = p_org),
    'has_whatsapp', exists (select 1 from public.channel_connections c where c.org_id = p_org
                             and c.channel = 'whatsapp' and c.deleted_at is null and c.business_id is not null),
    'clinic_currency', (select o.currency from public.organizations o where o.id = p_org),
    'accounts', coalesce((select jsonb_agg(jsonb_build_object('meta_account_id', a.meta_account_id, 'name', a.name,
                  'currency', a.currency, 'timezone_name', a.timezone_name, 'state', a.state, 'is_sample', a.is_sample,
                  'connected_at', a.connected_at, 'disconnected_at', a.disconnected_at,
                  'first_pull_from', a.first_pull_from, 'pulled_through', a.pulled_through)
                  order by a.state, a.connected_at)
                from public.ad_accounts a where a.org_id = p_org), '[]'::jsonb),
    'runs', coalesce((select jsonb_agg(jsonb_build_object('kind', r.kind, 'from_day', r.from_day, 'to_day', r.to_day,
                  'state', r.state, 'error_code', r.error_code, 'rows', r.rows, 'pages', r.pages,
                  'started_at', r.started_at, 'ended_at', r.ended_at, 'by_admin', r.by_admin is not null,
                  'meta_account_id', a.meta_account_id) order by r.started_at desc)
                from public.ad_pull_runs r join public.ad_accounts a on a.id = r.account_id
               where r.org_id = p_org and r.started_at > now() - interval '14 days'), '[]'::jsonb),
    'rates', coalesce((select jsonb_agg(jsonb_build_object('month', f.month, 'from_currency', f.from_currency,
                  'to_currency', f.to_currency, 'rate_ppm', f.rate_ppm, 'note', f.note,
                  'entered_by', (select pa.display_name from public.platform_admins pa where pa.user_id = f.entered_by),
                  'updated_at', f.updated_at) order by f.month desc, f.from_currency)
                from public.ad_fx_rates f where f.org_id = p_org), '[]'::jsonb),
    'pull_now_left', public.ads_pull_now_allowed(p_org))
$$;

do $do$
declare
  f text;
begin
  foreach f in array array[
    'public._ads_pull_rows(jsonb)', 'public.ads_pull_targets(uuid,boolean)', 'public.ads_pull_start(uuid,text,date,date,uuid)',
    'public.ads_pull_end(uuid,text,text,integer)', 'public.ads_pull_save(uuid,jsonb,text[],integer)',
    'public.ads_pull_now_allowed(uuid)', 'public.ads_set_rate(uuid,date,text,bigint,text,uuid)',
    'public.ads_status(uuid)'] loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
    execute format('grant execute on function %s to service_role', f);
  end loop;
end
$do$;
