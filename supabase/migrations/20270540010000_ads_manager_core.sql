-- specs/029 Ads Manager (core): the clinic owner's side of the Meta ads connection.
--   * ads_connected_accounts(p_org): the one clean read of "which ad accounts is this clinic connected to" for any
--     screen (Settings > Ads, the shared Meta connection screen of specs/028). No money, no token.
--   * ads_adopt_meta_token(p_org, p_token, p_expires, p_page): the hand-over from the shared Meta connection
--     (Embedded Signup / Facebook Login for Business, specs/028): after a login whose scopes include ads_read, that
--     flow calls this once (service role) and Ads uses the token from then on. There is no second login.
--   * ad_actions: every change made to Meta from inside the app (pause, resume, daily budget), who did it, from what
--     to what, and Meta's answer. Server only; the owner reads it through meta-ads `my_overview`.
--   * ad_leads + ads_lead_ingest: instant-form (lead ad) leads become a lead in the CRM with the ad attached, a
--     `form_filled` event (flows can auto-reply / assign) and an open task due now (the speed-to-lead timer).
-- Additive only: no DROP, DELETE or TRUNCATE. Safe to run again.

-- ------------------------------------------------------------------------------------------------ tables
create table if not exists public.ad_actions (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  member_id uuid references public.members (id),
  meta_account_id text check (meta_account_id is null or meta_account_id ~ '^[0-9]{1,30}$'),
  level text not null check (level in ('campaign', 'adset', 'ad')),
  meta_id text not null check (meta_id ~ '^[0-9]{1,30}$'),
  name text check (name is null or char_length(name) <= 400),
  action text not null check (action in ('pause', 'resume', 'budget')),
  from_value text check (from_value is null or char_length(from_value) <= 40),
  to_value text check (to_value is null or char_length(to_value) <= 40),
  state text not null check (state in ('done', 'refused', 'sample')),
  meta_code text check (meta_code is null or meta_code ~ '^[a-z0-9_]{1,60}$'),
  created_at timestamptz not null default now()
);
create index if not exists ad_actions_org_idx on public.ad_actions (org_id, created_at desc);
create index if not exists ad_actions_member_idx on public.ad_actions (member_id);
alter table public.ad_actions enable row level security;
revoke all on public.ad_actions from public, anon, authenticated;
comment on table public.ad_actions is
  'specs/029: changes made to Meta ads from inside the app (pause, resume, daily budget). Server only. Kept 25 months.';

create table if not exists public.ad_leads (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  leadgen_id text not null check (leadgen_id ~ '^[0-9]{1,40}$'),
  form_id text check (form_id is null or form_id ~ '^[0-9]{1,40}$'),
  form_name text check (form_name is null or char_length(form_name) <= 200),
  ad_id text check (ad_id is null or ad_id ~ '^[0-9]{1,30}$'),
  contact_id uuid references public.contacts (id),
  touch_id uuid references public.ad_touches (id),
  task_id uuid references public.flow_tasks (id),
  is_new_lead boolean not null default false,
  state text not null default 'made' check (state in ('made', 'no_phone')),
  lead_created_at timestamptz,
  created_at timestamptz not null default now(),
  unique (org_id, leadgen_id)
);
create index if not exists ad_leads_contact_idx on public.ad_leads (contact_id);
create index if not exists ad_leads_touch_idx on public.ad_leads (touch_id);
create index if not exists ad_leads_task_idx on public.ad_leads (task_id);
alter table public.ad_leads enable row level security;
revoke all on public.ad_leads from public, anon, authenticated;
comment on table public.ad_leads is
  'specs/029: one row per Meta instant-form lead received (dedup by leadgen id). Server only. Kept 25 months.';

alter table public.ad_settings add column if not exists leads_synced_at timestamptz;
alter table public.ad_settings add column if not exists token_scopes text
  check (token_scopes is null or char_length(token_scopes) <= 600);

-- ------------------------------------------------------------------------------------------------ reads
-- The clinic's ad connection for any member of the clinic (the same facts Settings > Ads shows from the synced rows),
-- for the service role and for platform admins. No money, no token: only whether one is stored.
create or replace function public.ads_connected_accounts(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.ad_settings;
begin
  if not (coalesce(auth.role(), '') = 'service_role' or public.is_platform_admin()
          or p_org in (select public.my_org_ids())) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  select * into s from public.ad_settings x where x.org_id = p_org and x.deleted_at is null;
  if s.id is null then
    return jsonb_build_object('mode', 'off', 'state', 'not_connected', 'has_token', false, 'accounts', '[]'::jsonb);
  end if;
  return jsonb_build_object(
    'mode', s.mode, 'state', s.state, 'broken_reason', s.broken_reason,
    'has_token', exists (select 1 from public.ad_secrets x where x.org_id = p_org and x.token_secret_id is not null),
    'token_expires_at', s.token_expires_at, 'token_scopes', s.token_scopes,
    'dataset_id', s.dataset_id, 'dataset_name', s.dataset_name, 'page_id', s.page_id,
    'spend_updated_at', s.spend_updated_at, 'leads_synced_at', s.leads_synced_at,
    'accounts', coalesce((select jsonb_agg(jsonb_build_object(
        'meta_account_id', a.meta_account_id, 'name', a.name, 'currency', a.currency,
        'timezone_name', a.timezone_name, 'meta_status', a.meta_status, 'is_sample', a.is_sample,
        'connected_at', a.connected_at) order by a.connected_at)
      from public.ad_accounts a where a.org_id = p_org and a.state = 'connected'), '[]'::jsonb));
end;
$$;
revoke all on function public.ads_connected_accounts(uuid) from public, anon;
grant execute on function public.ads_connected_accounts(uuid) to authenticated, service_role;

-- ------------------------------------------------------------------------------------------------ the shared token
-- Called by the shared Meta connection flow (service role) after a successful login that granted ads_read. The token
-- goes to Vault (never returned, never logged). A live clinic whose connection was broken is healed; a clinic with no
-- ad account yet stays "not connected" until the owner picks accounts in Settings > Ads.
create or replace function public.ads_adopt_meta_token(p_org uuid, p_token text, p_expires timestamptz default null,
                                                       p_page text default null, p_scopes text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.ad_settings;
begin
  if coalesce(char_length(p_token), 0) not between 20 and 1000 or p_token ~ '\s'
     or (p_page is not null and p_page !~ '^[0-9]{1,30}$') then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  select * into s from public.ad_settings x where x.org_id = p_org for update;
  if s.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if s.mode = 'sample' then
    -- A sample clinic never holds a real token: the Synapse team switches it to live first.
    raise exception 'sample_mode' using errcode = 'P0001';
  end if;
  perform public._ads_vault_put(p_org, 'token', p_token);
  update public.ad_settings
     set token_expires_at = p_expires,
         token_scopes = left(nullif(btrim(coalesce(p_scopes, '')), ''), 600),
         page_id = coalesce(p_page, page_id),
         state = case when mode = 'live' and exists (select 1 from public.ad_accounts a
                                                      where a.org_id = p_org and a.state = 'connected')
                      then 'connected' else state end,
         broken_reason = case when mode = 'live' then null else broken_reason end,
         updated_at = now()
   where org_id = p_org;
  return jsonb_build_object('ok', true, 'accounts',
    (select count(*) from public.ad_accounts a where a.org_id = p_org and a.state = 'connected'));
end;
$$;
revoke all on function public.ads_adopt_meta_token(uuid, text, timestamptz, text, text) from public, anon, authenticated;
grant execute on function public.ads_adopt_meta_token(uuid, text, timestamptz, text, text) to service_role;

-- ------------------------------------------------------------------------------------------------ actions
-- At most 30 changes an hour per clinic from inside the app (a runaway click loop never reaches Meta's limits).
create or replace function public.ads_actions_left(p_org uuid)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select greatest(30 - (select count(*) from public.ad_actions a
                         where a.org_id = p_org and a.created_at > now() - interval '1 hour')::int, 0)
$$;
revoke all on function public.ads_actions_left(uuid) from public, anon, authenticated;
grant execute on function public.ads_actions_left(uuid) to service_role;

-- Records one change (the Edge Function calls it after Meta answered) and, when it was done for real, one audit_log
-- row the owner sees with every other sensitive action. `p_user` is the signed-in auth user; the member is looked up.
create or replace function public.ads_action_log(p_org uuid, p_user uuid, p_account text, p_level text, p_meta_id text,
                                                 p_name text, p_action text, p_from text, p_to text, p_state text,
                                                 p_code text default null)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_member uuid;
  v_id uuid := gen_random_uuid();
  v_settings uuid;
begin
  select m.id into v_member from public.members m
   where m.org_id = p_org and m.user_id = p_user and m.is_active order by m.created_at limit 1;
  insert into public.ad_actions (id, org_id, member_id, meta_account_id, level, meta_id, name, action, from_value,
                                 to_value, state, meta_code)
  values (v_id, p_org, v_member, p_account, p_level, p_meta_id, left(p_name, 400), p_action, left(p_from, 40),
          left(p_to, 40), p_state, case when p_code ~ '^[a-z0-9_]{1,60}$' then p_code end);
  if p_state = 'done' then
    begin
      select x.id into v_settings from public.ad_settings x where x.org_id = p_org;
      insert into public.audit_log (id, org_id, actor_member_id, entity, entity_id, action, diff, at)
      values (gen_random_uuid(), p_org, v_member, 'ad_settings', v_settings,
              case p_action when 'pause' then 'ads_object_paused' when 'resume' then 'ads_object_resumed'
                            else 'ads_budget_changed' end,
              jsonb_strip_nulls(jsonb_build_object('level', p_level, 'meta_id', p_meta_id, 'name', left(p_name, 200),
                                                   'from', p_from, 'to', p_to)), now());
    exception when others then
      -- The audit actions are added by 20270540010100; until it is applied the ad_actions row is the record.
      null;
    end;
  end if;
  return v_id;
end;
$$;
revoke all on function public.ads_action_log(uuid, uuid, text, text, text, text, text, text, text, text, text)
  from public, anon, authenticated;
grant execute on function public.ads_action_log(uuid, uuid, text, text, text, text, text, text, text, text, text)
  to service_role;

-- The owner's recent changes (meta-ads `my_overview`).
create or replace function public.ads_actions_recent(p_org uuid, p_limit integer default 20)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(to_jsonb(x) order by x.created_at desc), '[]'::jsonb)
    from (select a.id, a.level, a.meta_id, a.name, a.action, a.from_value, a.to_value, a.state, a.meta_code,
                 a.created_at, m.display_name as member_name
            from public.ad_actions a left join public.members m on m.id = a.member_id
           where a.org_id = p_org
           order by a.created_at desc
           limit least(greatest(coalesce(p_limit, 20), 1), 50)) x
$$;
revoke all on function public.ads_actions_recent(uuid, integer) from public, anon, authenticated;
grant execute on function public.ads_actions_recent(uuid, integer) to service_role;

-- The clinic that owns a Facebook Page (lead webhooks name the Page only).
create or replace function public.ads_org_of_page(p_page text)
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select s.org_id from public.ad_settings s
      where s.page_id = p_page and s.deleted_at is null and s.mode = 'live' order by s.updated_at desc limit 1),
    (select c.org_id from public.channel_connections c
      where c.page_id = p_page and c.deleted_at is null order by c.created_at limit 1))
$$;
revoke all on function public.ads_org_of_page(text) from public, anon, authenticated;
grant execute on function public.ads_org_of_page(text) to service_role;

-- ------------------------------------------------------------------------------------------------ lead forms
-- One instant-form lead as meta-ads read it from Meta: {leadgen_id, form_id, form_name, ad_id, created_time, name,
-- phone, note}. Makes (or finds, by phone) the person as a lead, an ad touch that carries the ad (so the person is
-- counted under that ad in From ad to cash), a `form_filled` event (flows on it auto-reply / assign exactly as for a
-- website request) and an open task due now: how long it stays open is the speed-to-lead time. A lead seen twice
-- (webhook and the poll) is made once.
create or replace function public.ads_lead_ingest(p_org uuid, p_lead jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_leadgen text := p_lead ->> 'leadgen_id';
  v_form text := case when coalesce(p_lead ->> 'form_id', '') ~ '^[0-9]{1,40}$' then p_lead ->> 'form_id' end;
  v_form_name text := left(nullif(btrim(coalesce(p_lead ->> 'form_name', '')), ''), 200);
  v_ad text := case when coalesce(p_lead ->> 'ad_id', '') ~ '^[0-9]{1,30}$' then p_lead ->> 'ad_id' end;
  v_name text := left(regexp_replace(btrim(coalesce(p_lead ->> 'name', '')), '[<>\s]+', ' ', 'g'), 80);
  v_phone text;
  v_note text := left(nullif(btrim(coalesce(p_lead ->> 'note', '')), ''), 500);
  v_at timestamptz;
  v_contact uuid;
  v_new boolean := false;
  v_touch uuid := gen_random_uuid();
  v_task uuid := gen_random_uuid();
  v_row uuid;
begin
  if jsonb_typeof(p_lead) is distinct from 'object' or coalesce(v_leadgen, '') !~ '^[0-9]{1,40}$' then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.ad_settings s where s.org_id = p_org and s.deleted_at is null) then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  begin
    v_at := (p_lead ->> 'created_time')::timestamptz;
  exception when others then
    v_at := null;
  end;
  v_at := least(coalesce(v_at, now()), now());
  v_phone := case when char_length(coalesce(p_lead ->> 'phone', '')) <= 30 then public._grow_phone(p_lead ->> 'phone') end;

  insert into public.ad_leads (org_id, leadgen_id, form_id, form_name, ad_id, lead_created_at, state)
  values (p_org, v_leadgen, v_form, v_form_name, v_ad, v_at, case when v_phone is null then 'no_phone' else 'made' end)
  on conflict (org_id, leadgen_id) do nothing
  returning id into v_row;
  if v_row is null then
    return jsonb_build_object('ok', true, 'result', 'seen');
  end if;
  if v_phone is null then
    return jsonb_build_object('ok', true, 'result', 'no_phone');
  end if;
  if char_length(v_name) < 2 then
    v_name := v_phone;
  end if;

  select c.id into v_contact from public.contacts c
   where c.org_id = p_org and c.phone_e164 = v_phone and c.deleted_at is null and c.merged_into_id is null
   order by (c.lifecycle = 'lead'), c.created_at
   limit 1;
  if v_contact is null then
    v_contact := public._grow_new_lead(p_org, v_name, v_phone, 'form');
    v_new := true;
  end if;

  insert into public.ad_touches (id, org_id, contact_id, channel, ad_id, headline, source_type, touched_at)
  values (v_touch, p_org, v_contact, 'form', v_ad, left(coalesce(v_form_name, 'Meta lead form'), 300),
          case when v_ad is not null then 'ad' else 'page' end, v_at);
  update public.contacts set first_touch_id = v_touch where id = v_contact and first_touch_id is null;
  update public.opportunities set touch_id = v_touch
   where contact_id = v_contact and org_id = p_org and touch_id is null and stage = 'lead';

  insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, data, source)
  values (gen_random_uuid(), p_org, v_contact, 'form_filled', now(),
          jsonb_strip_nulls(jsonb_build_object('source', 'meta_lead_form', 'leadgen_id', v_leadgen, 'form_id', v_form,
                                               'touch_id', v_touch, 'ad_id', v_ad)), 'system');

  insert into public.flow_tasks (id, org_id, contact_id, kind, title_en, title_ar, note, due_at, status, data)
  values (v_task, p_org, v_contact, 'web_request', 'Lead from an ad form',
          U&'\0637\0644\0628 \0645\0646 \0646\0645\0648\0630\062C \0625\0639\0644\0627\0646', v_note, now(), 'open',
          jsonb_strip_nulls(jsonb_build_object('source', 'meta_lead_form', 'leadgen_id', v_leadgen, 'name', v_name,
                                               'phone', v_phone, 'form', v_form_name, 'ad_id', v_ad)));

  update public.ad_leads set contact_id = v_contact, touch_id = v_touch, task_id = v_task, is_new_lead = v_new
   where id = v_row;
  return jsonb_build_object('ok', true, 'result', 'made', 'new_lead', v_new);
end;
$$;
revoke all on function public.ads_lead_ingest(uuid, jsonb) from public, anon, authenticated;
grant execute on function public.ads_lead_ingest(uuid, jsonb) to service_role;

-- The clinics whose lead forms are polled (live, connected, a Page known, a token stored), oldest poll first.
create or replace function public.ads_lead_targets(p_org uuid default null)
returns table (org_id uuid, page_id text, since timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select s.org_id, s.page_id, coalesce(s.leads_synced_at, now() - interval '7 days')
    from public.ad_settings s
    join public.ad_secrets x on x.org_id = s.org_id and x.token_secret_id is not null
   where s.deleted_at is null and s.mode = 'live' and s.state = 'connected' and s.page_id is not null
     and (p_org is null or s.org_id = p_org)
   order by s.leads_synced_at nulls first
   limit 50
$$;
revoke all on function public.ads_lead_targets(uuid) from public, anon, authenticated;
grant execute on function public.ads_lead_targets(uuid) to service_role;

create or replace function public.ads_leads_synced(p_org uuid, p_at timestamptz)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.ad_settings set leads_synced_at = p_at, updated_at = now() where org_id = p_org
$$;
revoke all on function public.ads_leads_synced(uuid, timestamptz) from public, anon, authenticated;
grant execute on function public.ads_leads_synced(uuid, timestamptz) to service_role;

-- Speed to lead for the owner (meta-ads `my_overview`): leads of the last 30 days, how many were answered (their task
-- closed) and the median minutes it took.
create or replace function public.ads_lead_speed(p_org uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'leads', count(*),
    'waiting', count(*) filter (where t.status = 'open'),
    'answered', count(*) filter (where t.status = 'done'),
    'median_minutes', (percentile_cont(0.5) within group (
        order by extract(epoch from (t.done_at - l.created_at)) / 60.0)
        filter (where t.status = 'done' and t.done_at is not null))::int,
    'oldest_waiting_at', min(l.created_at) filter (where t.status = 'open'))
    from public.ad_leads l
    left join public.flow_tasks t on t.id = l.task_id
   where l.org_id = p_org and l.state = 'made' and l.created_at > now() - interval '30 days'
$$;
revoke all on function public.ads_lead_speed(uuid) from public, anon, authenticated;
grant execute on function public.ads_lead_speed(uuid) to service_role;
