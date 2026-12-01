-- Spec 024 (sites, pages, forms), T005: tables, RLS, seeds and the three synced changes. Non-destructive.
--
-- 1. Platform lists: site_languages (ar, en; open for more), site_reserved_names (SEC-026; switched off, never
--    removed), site_templates (seeded in 20270305100200), site_secrets (hash of the Worker's shared secret).
-- 2. Clinic tables (org_id + RLS, read with sites.view, NOT synced, no member writes: every write is a SQL function):
--    sites, site_pages, site_versions (immutable), site_submissions, site_ip_hits, site_daily_stats,
--    site_page_codes, site_audit (insert-only).
-- 3. platform_settings key `sites` (limits and caps; caps null = no limit until pricing decides).
-- 4. Synced changes: catalog_items.shown_online, doctors.shown_online, doctors.name_i18n (merge_row columns);
--    flow_tasks.data, web_request tasks read and written only by appointments.manage holders, outcome `declined`
--    accepted by engine_task_outcome. The CHECK constraints of flow_tasks.kind / outcome are replaced in
--    20270305100010_sites_task_kind (holds DROP CONSTRAINT: applied by the main session).

-- 1 ---------------------------------------------------------------------------------------------------------------
create table if not exists public.site_languages (
  code       text primary key check (code ~ '^[a-z]{2}(-[A-Z]{2})?$'),
  dir        text not null check (dir in ('rtl', 'ltr')),
  name       text not null check (char_length(name) between 1 and 40),
  position   smallint not null default 0,
  is_active  boolean not null default true
);
insert into public.site_languages (code, dir, name, position) values
  ('ar', 'rtl', 'العربية', 1),
  ('en', 'ltr', 'English', 2)
on conflict (code) do nothing;

create table if not exists public.site_reserved_names (
  name       text primary key check (name ~ '^[a-z0-9-]{1,40}$'),
  is_active  boolean not null default true,
  created_at timestamptz not null default now()
);
insert into public.site_reserved_names (name)
select unnest(array[
  'www', 'app', 'api', 'admin', 'mail', 'editor', 'cdn', 'login', 'status', 'sites', 'sites-api', 'synapse', 'bondx',
  'bondxtech', 'support', 'help', 'billing', 'pay', 'secure', 'account', 'docs', 'blog', 'dev', 'test', 'staging',
  'smtp', 'imap', 'pop', 'ftp', 'ns1', 'ns2', 'mx', 'webmail', 'auth', 'oauth', 'sso', 'signin', 'signup',
  'register', 'dashboard', 'console', 'static', 'assets', 'media', 'files', 'img', 'images', 'preview', 'beta',
  'demo', 'root', 'system', 'official', 'payments', 'wallet', 'bank', 'verify', 'security', 'team', 'company',
  -- offensive words (Latin script; Arabic words cannot appear in a subdomain)
  'sex', 'porn', 'xxx', 'fuck', 'shit', 'bitch', 'nazi', 'casino', 'bet', 'escort', 'nude', 'kos', 'sharmouta',
  'sharmoota', 'metnak', 'khawal'])
on conflict (name) do nothing;

create table if not exists public.site_templates (
  key        text primary key check (key ~ '^[a-z0-9_]{2,40}$'),
  name       jsonb not null check (jsonb_typeof(name) = 'object'),
  kind       text not null check (kind in ('clinic', 'landing')),
  vertical   text,
  pages      jsonb not null check (jsonb_typeof(pages) = 'array'),
  position   smallint not null default 0,
  is_active  boolean not null default true,
  updated_at timestamptz not null default now()
);

create table if not exists public.site_secrets (
  key        text primary key check (key ~ '^[a-z_]{2,40}$'),
  sha256     text not null check (sha256 ~ '^[0-9a-f]{64}$'),
  updated_at timestamptz not null default now()
);

-- 2 ---------------------------------------------------------------------------------------------------------------
create table if not exists public.sites (
  id             uuid primary key default gen_random_uuid(),
  org_id         uuid not null references public.organizations (id),
  subdomain      text not null check (subdomain ~ '^[a-z0-9]([a-z0-9-]{1,38})[a-z0-9]$' and subdomain !~ '--'),
  template_key   text references public.site_templates (key),
  default_lang   text not null default 'ar' references public.site_languages (code),
  extra_langs    text[] not null default '{}' check (cardinality(extra_langs) <= 5),
  theme          jsonb not null default '{}' check (jsonb_typeof(theme) = 'object'),
  settings       jsonb not null default '{"show_prices": false}' check (jsonb_typeof(settings) = 'object'),
  state          text not null default 'draft' check (state in ('draft', 'live', 'taken_down')),
  live_version   int check (live_version > 0),
  form_state     text not null default 'open' check (form_state in ('open', 'closed_cap', 'closed_admin')),
  submission_cap int check (submission_cap between 0 and 1000000),
  data_hash      text,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  created_by     uuid references public.members (id),
  deleted_at     timestamptz,
  unique (id, org_id)
);
create unique index if not exists sites_one_per_org on public.sites (org_id) where deleted_at is null;
create unique index if not exists sites_subdomain_live on public.sites (subdomain) where deleted_at is null;
create index if not exists sites_subdomain_idx on public.sites (subdomain);
create index if not exists sites_template_idx on public.sites (template_key);
create index if not exists sites_default_lang_idx on public.sites (default_lang);
create index if not exists sites_created_by_idx on public.sites (created_by);

create table if not exists public.site_pages (
  id         uuid primary key default gen_random_uuid(),
  org_id     uuid not null references public.organizations (id),
  site_id    uuid not null,
  kind       text not null check (kind in ('home', 'page', 'landing')),
  slug       text not null check (slug = '' or slug ~ '^[a-z0-9-]{1,40}$'),
  title      jsonb not null default '{}' check (jsonb_typeof(title) = 'object'),
  position   smallint not null default 0,
  draft      jsonb not null default '{"v": 1, "sections": []}'
               check (jsonb_typeof(draft) = 'object' and octet_length(draft::text) <= 200000),
  draft_at   timestamptz not null default now(),
  draft_by   uuid references public.members (id),
  deleted_at timestamptz,
  check ((kind = 'home') = (slug = '')),
  foreign key (site_id, org_id) references public.sites (id, org_id)
);
create unique index if not exists site_pages_slug on public.site_pages (site_id, slug) where deleted_at is null;
create index if not exists site_pages_site_idx on public.site_pages (site_id, org_id);
create index if not exists site_pages_org_idx on public.site_pages (org_id);
create index if not exists site_pages_draft_by_idx on public.site_pages (draft_by);

create table if not exists public.site_versions (
  id           uuid primary key default gen_random_uuid(),
  org_id       uuid not null references public.organizations (id),
  site_id      uuid not null,
  number       int not null check (number > 0),
  pages        jsonb not null check (jsonb_typeof(pages) = 'array'),
  data         jsonb not null check (jsonb_typeof(data) = 'object'),
  files        jsonb not null default '[]' check (jsonb_typeof(files) = 'array'),
  bytes        bigint not null default 0 check (bytes >= 0),
  renderer     text check (char_length(renderer) <= 40),
  published_by uuid references public.members (id),
  published_at timestamptz not null default now(),
  unique (site_id, number),
  foreign key (site_id, org_id) references public.sites (id, org_id)
);
create index if not exists site_versions_site_idx on public.site_versions (site_id, org_id);
create index if not exists site_versions_org_idx on public.site_versions (org_id);
create index if not exists site_versions_by_idx on public.site_versions (published_by);

create table if not exists public.site_submissions (
  id              uuid primary key default gen_random_uuid(),
  org_id          uuid not null references public.organizations (id),
  site_id         uuid not null,
  page_slug       text not null,
  version         int,
  answers         jsonb not null check (jsonb_typeof(answers) = 'object'),
  consent_version text check (char_length(consent_version) <= 40),
  source          jsonb not null default '{}' check (jsonb_typeof(source) = 'object'),
  contact_id      uuid,
  touch_id        uuid,
  is_new_lead     boolean not null default false,
  ip_hash         text check (char_length(ip_hash) <= 64),
  created_at      timestamptz not null default now(),
  foreign key (site_id, org_id) references public.sites (id, org_id),
  foreign key (contact_id, org_id) references public.contacts (id, org_id),
  foreign key (touch_id, org_id) references public.ad_touches (id, org_id)
);
create index if not exists site_submissions_site_idx on public.site_submissions (site_id, org_id, created_at);
create index if not exists site_submissions_org_idx on public.site_submissions (org_id, created_at);
create index if not exists site_submissions_phone_idx on public.site_submissions (site_id, (answers ->> 'phone'), created_at);
create index if not exists site_submissions_contact_idx on public.site_submissions (contact_id, org_id);
create index if not exists site_submissions_touch_idx on public.site_submissions (touch_id, org_id);
create index if not exists site_submissions_ip_idx on public.site_submissions (created_at) where ip_hash is not null;

create table if not exists public.site_ip_hits (
  site_id uuid not null,
  org_id  uuid not null references public.organizations (id),
  ip_hash text not null check (char_length(ip_hash) <= 64),
  minute  timestamptz not null,
  n       int not null default 0 check (n >= 0),
  primary key (site_id, ip_hash, minute),
  foreign key (site_id, org_id) references public.sites (id, org_id)
);
create index if not exists site_ip_hits_ip_idx on public.site_ip_hits (ip_hash, minute);
create index if not exists site_ip_hits_minute_idx on public.site_ip_hits (minute);
create index if not exists site_ip_hits_org_idx on public.site_ip_hits (site_id, org_id);
create index if not exists site_ip_hits_org_only_idx on public.site_ip_hits (org_id);

create table if not exists public.site_daily_stats (
  site_id     uuid not null,
  page_slug   text not null,
  day         date not null,
  org_id      uuid not null references public.organizations (id),
  visits      int not null default 0 check (visits >= 0),
  form_opens  int not null default 0 check (form_opens >= 0),
  submissions int not null default 0 check (submissions >= 0),
  refused     int not null default 0 check (refused >= 0),
  primary key (site_id, page_slug, day),
  foreign key (site_id, org_id) references public.sites (id, org_id)
);
create index if not exists site_daily_stats_org_idx on public.site_daily_stats (org_id, day);
create index if not exists site_daily_stats_site_org_idx on public.site_daily_stats (site_id, org_id);

create table if not exists public.site_page_codes (
  code       text primary key check (code ~ '^SP-[A-Z0-9]{6}$'),
  org_id     uuid not null references public.organizations (id),
  site_id    uuid not null,
  page_slug  text not null,
  created_at timestamptz not null default now(),
  unique (site_id, page_slug),
  foreign key (site_id, org_id) references public.sites (id, org_id)
);
create index if not exists site_page_codes_org_idx on public.site_page_codes (org_id);
create index if not exists site_page_codes_site_org_idx on public.site_page_codes (site_id, org_id);

create table if not exists public.site_audit (
  id              uuid primary key default gen_random_uuid(),
  org_id          uuid not null references public.organizations (id),
  site_id         uuid not null,
  actor_member_id uuid references public.members (id),
  admin_id        uuid,
  action          text not null check (action in ('created', 'template_applied', 'published', 'rolled_back',
                    'unpublished', 'form_closed_cap', 'form_closed_admin', 'form_reopened', 'cap_changed',
                    'taken_down', 'restored', 'subdomain_changed', 'settings_changed')),
  detail          jsonb not null default '{}' check (jsonb_typeof(detail) = 'object'),
  at              timestamptz not null default now(),
  foreign key (site_id, org_id) references public.sites (id, org_id)
);
create index if not exists site_audit_site_idx on public.site_audit (site_id, org_id, at);
create index if not exists site_audit_org_idx on public.site_audit (org_id);
create index if not exists site_audit_actor_idx on public.site_audit (actor_member_id);

-- RLS on every table. Clinic tables: read with sites.view; no write policy (functions only).
do $do$
declare
  t text;
begin
  foreach t in array array['site_languages', 'site_reserved_names', 'site_templates', 'site_secrets', 'sites',
                           'site_pages', 'site_versions', 'site_submissions', 'site_ip_hits', 'site_daily_stats',
                           'site_page_codes', 'site_audit'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
  end loop;
  foreach t in array array['sites', 'site_pages', 'site_versions', 'site_submissions', 'site_daily_stats',
                           'site_page_codes', 'site_audit'] loop
    if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = t
                   and policyname = t || '_select') then
      execute format('create policy %I on public.%I for select to authenticated
                      using (public.has_permission(org_id, ''sites.view''))', t || '_select', t);
    end if;
    execute format('grant select on public.%I to authenticated', t);
  end loop;
  if not exists (select 1 from pg_policies where tablename = 'site_languages' and policyname = 'site_languages_select') then
    create policy site_languages_select on public.site_languages for select to authenticated using (is_active);
  end if;
  if not exists (select 1 from pg_policies where tablename = 'site_templates' and policyname = 'site_templates_select') then
    create policy site_templates_select on public.site_templates for select to authenticated using (is_active);
  end if;
  grant select on public.site_languages, public.site_templates to authenticated;
  -- Immutable versions and insert-only audit.
  if not exists (select 1 from pg_trigger where tgname = 'site_versions_insert_only') then
    create trigger site_versions_insert_only before update or delete on public.site_versions
      for each row execute function public.forbid_change();
  end if;
  if not exists (select 1 from pg_trigger where tgname = 'site_audit_insert_only') then
    create trigger site_audit_insert_only before update or delete on public.site_audit
      for each row execute function public.forbid_change();
  end if;
end
$do$;

-- 3 ---------------------------------------------------------------------------------------------------------------
insert into public.platform_settings (key, value)
values ('sites', '{"root_domain": "bondxtech.com", "submission_cap": null, "view_cap": null, "rate_ip_per_min": 5,
                   "rate_ip_per_day": 30, "rate_phone_per_day": 3, "rate_site_per_hour": 120, "min_seconds": 3,
                   "meta_event": "Contact"}'::jsonb)
on conflict (key) do nothing;

-- 4 ---------------------------------------------------------------------------------------------------------------
alter table public.catalog_items add column if not exists shown_online boolean not null default true;
alter table public.doctors add column if not exists shown_online boolean not null default true;
alter table public.doctors add column if not exists name_i18n jsonb not null default '{}'
  check (jsonb_typeof(name_i18n) = 'object' and octet_length(name_i18n::text) <= 2000);
alter table public.flow_tasks add column if not exists data jsonb
  check (data is null or (jsonb_typeof(data) = 'object' and octet_length(data::text) <= 4000));

-- web_request tasks are read only by appointments.manage holders (FR-024); other tasks as before.
alter policy flow_tasks_select on public.flow_tasks to authenticated
  using (org_id in (select public.my_org_ids())
         and (kind <> 'web_request' or public.has_permission(org_id, 'appointments.manage')));

-- merge_row: the new synced columns, and a web_request task is closed by appointments.manage holders.
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_pairs text[][] := array[
    array[$a$'default_price_minor', 'preset_key', 'is_active', 'deleted_at',$a$,
          $a$'default_price_minor', 'preset_key', 'is_active', 'shown_online', 'deleted_at',$a$],
    array[$a$'offers_all_of_specialty', 'is_active', 'follow_up', 'gender', 'spoken_name', 'deleted_at',$a$,
          $a$'offers_all_of_specialty', 'is_active', 'follow_up', 'gender', 'spoken_name', 'shown_online', 'name_i18n', 'deleted_at',$a$],
    array[$a$    when p_table = 'flow_tasks' then 'inbox.reply'$a$,
          $a$    when p_table = 'flow_tasks' and exists (select 1 from public.flow_tasks t
                                            where t.id = p_id and t.kind = 'web_request') then 'appointments.manage'
    when p_table = 'flow_tasks' then 'inbox.reply'$a$]
  ];
  i int;
begin
  for i in 1 .. array_length(v_pairs, 1) loop
    if position(v_pairs[i][2] in v_def) > 0 then
      continue;
    end if;
    if (length(v_def) - length(replace(v_def, v_pairs[i][1], ''))) / length(v_pairs[i][1]) <> 1 then
      raise exception 'merge_row anchor % not found exactly once (sites)', i;
    end if;
    v_def := replace(v_def, v_pairs[i][1], v_pairs[i][2]);
  end loop;
  execute v_def;
end;
$mig$;
revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;

-- _engine_merge_guard: a declined web_request needs a reason (3+ characters).
do $mig$
declare
  v_def text := pg_get_functiondef('public._engine_merge_guard(text,uuid,jsonb,uuid)'::regprocedure);
  v_old text := $a$    if v_old is null then
      raise exception 'server_only' using errcode = 'P0001';
    end if;
    if nullif(p_data ->> 'done_by', '') is not null$a$;
  v_new text := $a$    if v_old is null then
      raise exception 'server_only' using errcode = 'P0001';
    end if;
    if coalesce(p_data ->> 'outcome', '') = 'declined'
       and (v_old ->> 'kind' is distinct from 'web_request'
            or char_length(btrim(coalesce(p_data ->> 'outcome_note', v_old ->> 'outcome_note', ''))) < 3) then
      raise exception 'reason_required' using errcode = 'P0001';
    end if;
    if nullif(p_data ->> 'done_by', '') is not null$a$;
begin
  if position('''declined''' in v_def) > 0 then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_old, ''))) / length(v_old) <> 1 then
    raise exception '_engine_merge_guard anchor not found exactly once (sites)';
  end if;
  execute replace(v_def, v_old, v_new);
end;
$mig$;
revoke all on function public._engine_merge_guard(text, uuid, jsonb, uuid) from public, anon, authenticated;

-- engine_task_outcome: accepts `declined` (a web_request the clinic turned down).
create or replace function public.engine_task_outcome(p_task uuid, p_outcome text, p_note text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  tk public.flow_tasks;
  r public.flow_runs;
  st public.flow_steps;
  s public.flow_sends;
begin
  select * into tk from public.flow_tasks where id = p_task;
  if tk.id is null then
    return;
  end if;
  if p_outcome not in ('booked', 'reached', 'no_answer', 'not_interested', 'wrong_number', 'declined') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  update public.flow_tasks set status = 'done', outcome = p_outcome, outcome_note = coalesce(left(p_note, 500), outcome_note),
         done_at = coalesce(done_at, now()), updated_at = now()
   where id = p_task and (status <> 'done' or outcome is distinct from p_outcome);
  insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, data, source)
  values (gen_random_uuid(), tk.org_id, tk.contact_id, 'task_outcome', now(),
          jsonb_build_object('task_id', tk.id, 'outcome', p_outcome, 'run_id', tk.run_id), 'server');
  if p_outcome = 'booked' then
    perform public._engine_stat(tk.run_id, (select x.current_step_id from public.flow_runs x where x.id = tk.run_id), 'booked');
  end if;
  select * into s from public.flow_sends where id = tk.send_id;
  if s.id is not null then
    update public.flow_sends set state = 'done', updated_at = now() where id = s.id and state = 'task_open';
  end if;
  select * into r from public.flow_runs where id = tk.run_id;
  if r.id is null or r.status <> 'waiting' or r.waiting_for is distinct from 'task:' || tk.id then
    return;
  end if;
  select * into st from public.flow_steps where id = r.current_step_id;
  if st.kind = 'task' then
    update public.flow_runs set status = 'active', waiting_for = null, next_at = now(),
           current_step_id = case when p_outcome = 'booked' then st.next_step_id else coalesce(st.else_step_id, st.next_step_id) end,
           updated_at = now()
     where id = r.id;
    if (select current_step_id from public.flow_runs where id = r.id) is null then
      perform public._engine_end_run(r.id, 'ended', 'end');
    end if;
  else
    perform public._engine_send_done(s.id);
  end if;
end;
$$;
revoke all on function public.engine_task_outcome(uuid, text, text) from public, anon, authenticated;
