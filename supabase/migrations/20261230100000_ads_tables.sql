-- Growth engine part 3 (specs/018, M1): the tables of station 6 (ad spend, the owner's ad-to-cash report and the
-- outcomes sent to Meta), the owner-only permission reports.money_ads, the per-clinic ad settings with the Gulf
-- default, and the platform-wide Meta event map.
--
-- Writers:
--   * merge_row (devices, reports.money_ads): ad_settings.send_outcomes only. The route is in M6.
--   * the server functions of M2–M9 and the meta-ads Edge Function: everything else.
-- Synced: ad_settings, ad_accounts (every member, `clinic` stream: state and names, no money, no token);
--   ad_objects, ad_spend_days, ad_fx_rates (`ads` stream: members whose role holds reports.money_ads; RLS requires it
--   as well).
-- Server only (RLS on, no policy): ad_secrets, ad_pull_runs, ad_outcomes.
-- Safe to run again. The only drops are idempotent re-creations (stamp triggers, select policies, and the two
-- audit_log checks rebuilt from their live lists); no row is deleted.

-- 1. Configuration: one row per clinic.
create table if not exists public.ad_settings (
  id                  uuid primary key,
  org_id              uuid not null unique references public.organizations (id),
  mode                text not null default 'off' check (mode in ('off', 'sample', 'live')),
  state               text not null default 'not_connected' check (state in ('not_connected', 'connected', 'broken')),
  broken_reason       text check (broken_reason is null or (char_length(broken_reason) <= 60 and broken_reason ~ '^[a-z][a-z_]*$')),
  dataset_id          text check (dataset_id is null or dataset_id ~ '^[0-9]{1,30}$'),
  dataset_name        text check (dataset_name is null or char_length(dataset_name) <= 120),
  page_id             text check (page_id is null or page_id ~ '^[0-9]{1,30}$'),
  send_outcomes       boolean not null default true,
  send_outcomes_at    timestamptz,
  send_outcomes_by    uuid references public.members (id),
  test_mode           boolean not null default false,
  blocked_events      text not null default '' check (char_length(blocked_events) <= 400),
  sample_variant      text not null default 'base'
                      check (sample_variant in ('base', 'day8_corrected', 'broken_token', 'throttled')),
  token_expires_at    timestamptz,
  spend_updated_at    timestamptz,
  last_pull_at        timestamptz,
  last_pull_state     text check (last_pull_state is null or last_pull_state in ('done', 'partial', 'failed', 'throttled')),
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  created_by          uuid references public.members (id),
  updated_by          uuid references public.members (id),
  device_id           uuid references public.devices (id),
  deleted_at          timestamptz,
  server_received_at  timestamptz not null default now(),
  field_times         jsonb not null default '{}'::jsonb
);
create index if not exists ad_settings_send_outcomes_by_idx on public.ad_settings (send_outcomes_by);
create index if not exists ad_settings_created_by_idx on public.ad_settings (created_by);
create index if not exists ad_settings_updated_by_idx on public.ad_settings (updated_by);
create index if not exists ad_settings_device_idx on public.ad_settings (device_id);

-- A Meta ad account connected to one clinic (FR-004). No money and no token here.
create table if not exists public.ad_accounts (
  id                  uuid primary key default gen_random_uuid(),
  org_id              uuid not null references public.organizations (id),
  meta_account_id     text not null check (meta_account_id ~ '^[0-9]{1,30}$'),
  name                text not null default '' check (char_length(name) <= 120),
  currency            text not null check (currency ~ '^[A-Z]{3}$'),
  timezone_name       text not null default 'UTC' check (char_length(timezone_name) between 1 and 60),
  meta_status         integer,
  state               text not null default 'connected' check (state in ('connected', 'disconnected')),
  connected_at        timestamptz not null default now(),
  disconnected_at     timestamptz,
  first_pull_from     date,
  pulled_through      date,
  is_sample           boolean not null default false,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  server_received_at  timestamptz not null default now(),
  constraint ad_accounts_id_org_key unique (id, org_id),
  constraint ad_accounts_org_meta_key unique (org_id, meta_account_id)
);
create unique index if not exists ad_accounts_connected_once
  on public.ad_accounts (meta_account_id) where state = 'connected';

-- Vault ids of the clinic's ads token and test event code. Read only by ads_token_for (M2, service role).
create table if not exists public.ad_secrets (
  org_id               uuid primary key references public.organizations (id),
  token_secret_id      uuid,
  test_code_secret_id  uuid,
  updated_at           timestamptz not null default now()
);

-- Monthly rate entered by the Synapse team (research R21): minor units of to_currency per minor unit of
-- from_currency, × 1,000,000, as an integer.
create table if not exists public.ad_fx_rates (
  id                  uuid primary key default gen_random_uuid(),
  org_id              uuid not null references public.organizations (id),
  month               date not null check (extract(day from month) = 1),
  from_currency       text not null check (from_currency ~ '^[A-Z]{3}$'),
  to_currency         text not null check (to_currency ~ '^[A-Z]{3}$'),
  rate_ppm            bigint not null check (rate_ppm > 0),
  note                text check (note is null or char_length(note) <= 200),
  entered_by          uuid references auth.users (id),
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  server_received_at  timestamptz not null default now(),
  constraint ad_fx_rates_month_key unique (org_id, month, from_currency),
  constraint ad_fx_rates_two_currencies check (from_currency <> to_currency)
);
create index if not exists ad_fx_rates_entered_by_idx on public.ad_fx_rates (entered_by);

-- 2. Meta's objects and spend.
create table if not exists public.ad_objects (
  id                  uuid primary key default gen_random_uuid(),
  org_id              uuid not null references public.organizations (id),
  account_id          uuid not null,
  level               text not null check (level in ('campaign', 'adset', 'ad')),
  meta_id             text not null check (meta_id ~ '^[0-9]{1,30}$'),
  parent_meta_id      text check (parent_meta_id is null or parent_meta_id ~ '^[0-9]{1,30}$'),
  name                text not null default '' check (char_length(name) <= 400),
  first_day           date,
  last_day            date,
  removed_at_meta     timestamptz,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  server_received_at  timestamptz not null default now(),
  constraint ad_objects_meta_key unique (org_id, level, meta_id),
  constraint ad_objects_parent_shape check ((level = 'campaign') = (parent_meta_id is null)),
  constraint ad_objects_account_fk foreign key (account_id, org_id) references public.ad_accounts (id, org_id)
);
create index if not exists ad_objects_parent_idx on public.ad_objects (org_id, parent_meta_id);
create index if not exists ad_objects_account_idx on public.ad_objects (account_id, org_id);

-- One row per ad and account day. The id is _uuid_v5(org || ad_meta_id || day), so a replaced day keeps its id.
-- run_id names the pull that wrote it (no foreign key: runs live 12 months, spend 25).
create table if not exists public.ad_spend_days (
  id                  uuid primary key,
  org_id              uuid not null references public.organizations (id),
  account_id          uuid not null,
  ad_meta_id          text not null check (ad_meta_id ~ '^[0-9]{1,30}$'),
  adset_meta_id       text not null check (adset_meta_id ~ '^[0-9]{1,30}$'),
  campaign_meta_id    text not null check (campaign_meta_id ~ '^[0-9]{1,30}$'),
  day                 date not null,
  spend_minor         bigint not null default 0 check (spend_minor >= 0),
  impressions         bigint not null default 0 check (impressions >= 0),
  clicks              bigint not null default 0 check (clicks >= 0),
  meta_conversations  integer check (meta_conversations is null or meta_conversations >= 0),
  run_id              uuid,
  is_recent           boolean not null default true,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  server_received_at  timestamptz not null default now(),
  constraint ad_spend_days_ad_day_key unique (org_id, ad_meta_id, day),
  constraint ad_spend_days_account_fk foreign key (account_id, org_id) references public.ad_accounts (id, org_id)
);
create index if not exists ad_spend_days_day_idx on public.ad_spend_days (org_id, day);
create index if not exists ad_spend_days_account_idx on public.ad_spend_days (account_id, org_id, day);

create table if not exists public.ad_pull_runs (
  id                  uuid primary key default gen_random_uuid(),
  org_id              uuid not null references public.organizations (id),
  account_id          uuid not null,
  kind                text not null check (kind in ('nightly', 'retry', 'now', 'first', 'gap')),
  from_day            date not null,
  to_day              date not null,
  state               text not null default 'running' check (state in ('running', 'done', 'throttled', 'failed')),
  error_code          text check (error_code is null or char_length(error_code) <= 60),
  rows                integer not null default 0 check (rows >= 0),
  pages               integer not null default 0 check (pages >= 0),
  started_at          timestamptz not null default now(),
  ended_at            timestamptz,
  by_admin            uuid references auth.users (id),
  created_at          timestamptz not null default now(),
  server_received_at  timestamptz not null default now(),
  constraint ad_pull_runs_range check (from_day <= to_day),
  constraint ad_pull_runs_account_fk foreign key (account_id, org_id) references public.ad_accounts (id, org_id)
);
create index if not exists ad_pull_runs_account_idx on public.ad_pull_runs (account_id, started_at desc);
create index if not exists ad_pull_runs_account_org_idx on public.ad_pull_runs (account_id, org_id);
create index if not exists ad_pull_runs_org_idx on public.ad_pull_runs (org_id, started_at desc);
create index if not exists ad_pull_runs_by_admin_idx on public.ad_pull_runs (by_admin);

-- 3. Outcomes sent to Meta (the send log of FR-038). The phone and the click id are never stored here: the
--    payload is built at claim time (research R15).
create table if not exists public.ad_outcomes (
  id                  uuid primary key default gen_random_uuid(),
  org_id              uuid not null references public.organizations (id),
  contact_id          uuid not null,
  touch_id            uuid,
  kind                text not null check (kind in ('qualified', 'booked', 'arrived', 'paid')),
  source_key          text not null check (char_length(source_key) between 1 and 200),
  source_id           uuid,
  event_id            uuid not null,
  event_name          text check (event_name is null or char_length(event_name) <= 60),
  event_time          timestamptz not null,
  value_minor         bigint check (value_minor is null or value_minor > 0),
  currency            text check (currency is null or currency ~ '^[A-Z]{3}$'),
  state               text not null default 'waiting'
                      check (state in ('waiting', 'claimed', 'sent', 'accepted', 'refused', 'skipped', 'too_late')),
  reason              text check (reason is null or reason in ('do_not_message', 'stopped', 'not_from_ad', 'sending_off',
                        'gulf_off', 'no_meta_event', 'blocked_event', 'switched_off', 'licence')
                        or reason ~ '^meta_[0-9a-z_]{1,50}$'),
  meta_message        text check (meta_message is null or char_length(meta_message) <= 300),
  meta_answer         jsonb,
  is_test             boolean not null default false,
  attempts            smallint not null default 0 check (attempts >= 0),
  claimed_at          timestamptz,
  sent_at             timestamptz,
  answered_at         timestamptz,
  branch_id           uuid,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  server_received_at  timestamptz not null default now(),
  constraint ad_outcomes_source_key unique (org_id, kind, source_key),
  constraint ad_outcomes_value_paid_only check (kind = 'paid' or (value_minor is null and currency is null)),
  constraint ad_outcomes_contact_fk foreign key (contact_id, org_id) references public.contacts (id, org_id),
  constraint ad_outcomes_touch_fk foreign key (touch_id, org_id) references public.ad_touches (id, org_id),
  constraint ad_outcomes_branch_fk foreign key (branch_id, org_id) references public.branches (id, org_id)
);
create index if not exists ad_outcomes_waiting_idx on public.ad_outcomes (created_at) where state = 'waiting';
create index if not exists ad_outcomes_contact_idx on public.ad_outcomes (contact_id, org_id);
create index if not exists ad_outcomes_touch_idx on public.ad_outcomes (touch_id, org_id);
create index if not exists ad_outcomes_branch_idx on public.ad_outcomes (branch_id, org_id);
create index if not exists ad_outcomes_org_created_idx on public.ad_outcomes (org_id, created_at);

-- 4. Stamps, RLS, publication.
do $do$
declare
  t text;
begin
  -- Synced to every member of the clinic (Settings › Ads shows state and names).
  foreach t in array array['ad_settings', 'ad_accounts'] loop
    execute format('drop trigger if exists %I on public.%I', t || '_stamp', t);
    execute format('create trigger %I before insert or update on public.%I
                    for each row execute function public.stamp_server_received_at()', t || '_stamp', t);
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists %I on public.%I', t || '_select', t);
    execute format('create policy %I on public.%I for select to authenticated
                    using (org_id in (select public.my_org_ids()))', t || '_select', t);
    if not exists (select 1 from pg_publication_tables
                   where pubname = 'powersync' and schemaname = 'public' and tablename = t) then
      execute format('alter publication powersync add table public.%I', t);
    end if;
  end loop;
  -- Spend: only members whose role holds reports.money_ads (the owner and the Synapse team).
  foreach t in array array['ad_objects', 'ad_spend_days', 'ad_fx_rates'] loop
    execute format('drop trigger if exists %I on public.%I', t || '_stamp', t);
    execute format('create trigger %I before insert or update on public.%I
                    for each row execute function public.stamp_server_received_at()', t || '_stamp', t);
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists %I on public.%I', t || '_select', t);
    execute format('create policy %I on public.%I for select to authenticated
                    using (org_id in (select public.my_org_ids()) and public.has_permission(org_id, ''reports.money_ads''))',
                   t || '_select', t);
    if not exists (select 1 from pg_publication_tables
                   where pubname = 'powersync' and schemaname = 'public' and tablename = t) then
      execute format('alter publication powersync add table public.%I', t);
    end if;
  end loop;
  -- Server only.
  foreach t in array array['ad_pull_runs', 'ad_outcomes'] loop
    execute format('drop trigger if exists %I on public.%I', t || '_stamp', t);
    execute format('create trigger %I before insert or update on public.%I
                    for each row execute function public.stamp_server_received_at()', t || '_stamp', t);
    execute format('alter table public.%I enable row level security', t);
  end loop;
  alter table public.ad_secrets enable row level security;
end
$do$;
revoke all on public.ad_secrets, public.ad_pull_runs, public.ad_outcomes from anon, authenticated;

-- 5. Seeds: every clinic gets its ad settings. Gulf clinics start with sending off until the owner turns it on
--    (owner decision 2, provisional); new clinics get the row in create_clinic (below), and a clinic whose country
--    changes before anyone touched the switch follows its new country (the setup guide sets the country after
--    create_clinic).
create or replace function public._ads_gulf_country(p_country text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select coalesce(p_country in ('SA', 'AE', 'KW', 'QA', 'BH', 'OM'), false)
$$;
revoke all on function public._ads_gulf_country(text) from public, anon, authenticated;

insert into public.ad_settings (id, org_id, send_outcomes)
select public._uuid_v5(o.id::text || 'ad_settings'), o.id, not public._ads_gulf_country(o.settings ->> 'country')
  from public.organizations o
on conflict (org_id) do nothing;

create or replace function public._ads_country_follow()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if public._ads_gulf_country(new.settings ->> 'country')
     is distinct from public._ads_gulf_country(old.settings ->> 'country') then
    update public.ad_settings s
       set send_outcomes = not public._ads_gulf_country(new.settings ->> 'country'), updated_at = now()
     where s.org_id = new.id and s.send_outcomes_at is null;
  end if;
  return new;
end;
$$;
revoke all on function public._ads_country_follow() from public, anon, authenticated;
drop trigger if exists organizations_ads_country on public.organizations;
create trigger organizations_ads_country after update of settings on public.organizations
  for each row execute function public._ads_country_follow();

do $mig$
declare
  v_def text := pg_get_functiondef('public.create_clinic(text,jsonb,uuid,text,text)'::regprocedure);
  v_anchor text := $a$
  return v_org;
end;$a$;
begin
  if v_def like '%(ads)%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'create_clinic anchor not found exactly once (ads)';
  end if;
  execute replace(v_def, v_anchor, $a$
  -- (ads) the ad settings row; Gulf clinics start with sending off (specs/018 decision 2).
  insert into public.ad_settings (id, org_id, send_outcomes)
  select public._uuid_v5(v_org::text || 'ad_settings'), v_org, not public._ads_gulf_country(o.settings ->> 'country')
    from public.organizations o where o.id = v_org
  on conflict (org_id) do nothing;
$a$ || v_anchor);
end;
$mig$;

-- The platform-wide Meta event name of each outcome (research R12). null = not sent ("arrived" by default).
insert into public.platform_settings (key, value)
values ('ads_event_map', '{"qualified": "LeadSubmitted", "booked": "QualifiedLead", "arrived": null, "paid": "Purchase"}'::jsonb)
on conflict (key) do nothing;

-- 6. Permission reports.money_ads (group reports): the owner (role_templates gives the owner every catalogue key)
--    and the Synapse team (platform_team_member gives it every key; existing roles backfilled below). No custom
--    role may hold it (research R25): _check_role_input refuses it, and copy_role drops it from a copy.
do $mig$
declare
  v_def text := pg_get_functiondef('public.permission_catalogue()'::regprocedure);
  v_anchor text := $a$('reports.view', 'reports', array[]::text[], true)$a$;
begin
  if v_def like '%reports.money_ads%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'permission_catalogue anchor not found exactly once (ads)';
  end if;
  execute replace(v_def, v_anchor, v_anchor || $a$,
    ('reports.money_ads', 'reports', array[]::text[], true)$a$);
end;
$mig$;

do $mig$
declare
  v_def text := pg_get_functiondef('public._check_role_input(uuid,text,text[],jsonb,uuid)'::regprocedure);
  v_anchor text := $a$  v_reason := public.role_permissions_valid(p_perms);$a$;
begin
  if v_def like '%(ads)%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception '_check_role_input anchor not found exactly once (ads)';
  end if;
  execute replace(v_def, v_anchor, $a$  -- (ads) ad spend is for the owner and the Synapse team only (specs/018 R25).
  if 'reports.money_ads' = any (coalesce(p_perms, array[]::text[]))
     and not exists (select 1 from public.roles r where r.id = p_self and r.org_id = p_org
                     and r.key in ('owner', 'synapse_team')) then
    raise exception 'owner_only_permission' using errcode = 'P0001';
  end if;
$a$ || v_anchor);
end;
$mig$;

-- A copy of the owner's role is a custom role: it keeps everything but reports.money_ads.
do $mig$
declare
  v_def text := pg_get_functiondef('public.copy_role(uuid,uuid,text)'::regprocedure);
  v_anchor1 text := $a$jsonb_each_text(v_src.permissions) e(k, v) where v = 'true'),$a$;
  v_anchor2 text := $a$btrim(p_name), false, v_src.permissions,$a$;
begin
  if v_def like '%reports.money_ads%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor1, ''))) / length(v_anchor1) <> 1
     or (length(v_def) - length(replace(v_def, v_anchor2, ''))) / length(v_anchor2) <> 1 then
    raise exception 'copy_role anchor not found exactly once (ads)';
  end if;
  v_def := replace(v_def, v_anchor1,
    $a$jsonb_each_text(v_src.permissions) e(k, v) where v = 'true' and k <> 'reports.money_ads'),$a$);
  v_def := replace(v_def, v_anchor2, $a$btrim(p_name), false, v_src.permissions - 'reports.money_ads',$a$);
  execute v_def;
end;
$mig$;

update public.roles r set permissions = r.permissions || '{"reports.money_ads": true}'::jsonb
 where r.key in ('owner', 'synapse_team') and not (r.permissions ? 'reports.money_ads');

-- 7. The audit log learns the owner's switch (who and when). platform_audit's action check is a length only, so
--    the console and server actions of data-model.md need no change there. Read the live lists and add to them.
do $mig$
declare
  v_def text;
  v_vals text[];
  v_add text[];
  c record;
begin
  for c in select * from (values
      ('audit_log_action_check', 'action', array['ads_send_outcomes_set']),
      ('audit_log_entity_check', 'entity', array['ad_settings'])) as x(conname, col, adds)
  loop
    select pg_get_constraintdef(oid) into v_def from pg_constraint
     where conrelid = 'public.audit_log'::regclass and conname = c.conname;
    if v_def is null then
      continue;
    end if;
    if v_def ~ '''\{' then
      v_vals := string_to_array(substring(v_def from '''\{([^}]*)\}'''), ',');
    else
      select array_agg(m[1]) into v_vals from regexp_matches(v_def, '''([^'']+)''::text', 'g') as m;
    end if;
    if v_vals is null or cardinality(v_vals) = 0 then
      raise exception '% has an unexpected shape (ads)', c.conname;
    end if;
    select array_agg(a) into v_add from unnest(c.adds) as a where not a = any (v_vals);
    if v_add is null then
      continue;
    end if;
    execute format('alter table public.audit_log drop constraint %I', c.conname);
    execute format('alter table public.audit_log add constraint %I check (%I = any (%L::text[]))',
                   c.conname, c.col, v_vals || v_add);
  end loop;
end;
$mig$;
