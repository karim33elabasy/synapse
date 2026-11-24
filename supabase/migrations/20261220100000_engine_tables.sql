-- Growth engine part 2 (specs/017, M1): the tables and columns of the rules and flows engine, the AI rating columns,
-- spend tracking, the price table, presets, the seeds with the owner's decided defaults (2026-11-24) and the
-- permissions automation.view / automation.manage.
--
-- Writers:
--   * merge_row (devices, automation.manage): messaging_settings, message_templates, flows, flow_versions,
--     flow_steps, rules; flow_tasks (the outcome only, inbox.reply). The routes are in M2.
--   * the engine functions of M2 and M3 (server): everything else.
-- Server-only tables (engine_queue, engine_seen, engine_listeners, engine_calls, flow_sends, spend_days,
-- rule_fires, conversation_ratings, conversation_ratings_monthly, ai_usage, ai_settings) have RLS on and no policy.
-- Safe to run again.

-- 0. Changed tables.
alter table public.conversations
  add column if not exists ai_item_id        uuid,
  add column if not exists ai_service_key    text check (ai_service_key is null or ai_service_key in ('item', 'general_checkup', 'unclear')),
  add column if not exists ai_concerns       smallint not null default 0 check (ai_concerns between 0 and 63),
  add column if not exists ai_score          smallint check (ai_score is null or ai_score between 0 and 100),
  add column if not exists ai_confidence     text check (ai_confidence is null or ai_confidence in ('high', 'medium', 'low')),
  add column if not exists ai_reason         text check (ai_reason is null or char_length(ai_reason) <= 200),
  add column if not exists rating_checked    boolean not null default false,
  add column if not exists rated_upto_at     timestamptz,
  add column if not exists new_since_rating  integer not null default 0,
  add column if not exists needs_rating      boolean not null default false,
  add column if not exists rating_priority   smallint not null default 1 check (rating_priority between 1 and 3),
  add column if not exists rating_claim_at   timestamptz;
create index if not exists conversations_rating_queue_idx
  on public.conversations (rating_priority desc, last_message_at desc) where needs_rating;
create index if not exists conversations_ai_item_idx on public.conversations (ai_item_id) where ai_item_id is not null;

alter table public.messages drop constraint if exists messages_kind_check;
alter table public.messages add constraint messages_kind_check
  check (kind in ('text', 'image', 'audio', 'video', 'document', 'button', 'template', 'interactive', 'other'));
alter table public.messages
  add column if not exists template_id          uuid,
  add column if not exists run_id               uuid,
  add column if not exists send_id              uuid,
  add column if not exists reply_payload        text check (reply_payload is null or char_length(reply_payload) <= 256),
  add column if not exists context_provider_id  text,
  add column if not exists pricing_category     text check (pricing_category is null or pricing_category in
                                                  ('marketing', 'utility', 'authentication', 'service')),
  add column if not exists billable             boolean,
  add column if not exists cost_usd_micro       integer check (cost_usd_micro is null or cost_usd_micro >= 0),
  add column if not exists cost_confirmed       boolean not null default false;
create index if not exists messages_run_idx on public.messages (run_id) where run_id is not null;
create index if not exists messages_send_idx on public.messages (send_id) where send_id is not null;

alter table public.channel_identities add column if not exists marketing_held_until timestamptz;

-- intent_weight stays 0 until trial T5 passes (specs/017 T046, T053); the decided default 50 is set then.
alter table public.engagement_settings
  add column if not exists intent_weight smallint not null default 0 check (intent_weight between 0 and 100),
  add column if not exists hot_min       smallint not null default 70 check (hot_min between 1 and 100),
  add column if not exists warm_min      smallint not null default 40 check (warm_min between 0 and 99);
alter table public.engagement_settings drop constraint if exists engagement_settings_min_order;
alter table public.engagement_settings add constraint engagement_settings_min_order check (warm_min < hot_min);

alter table public.contacts add column if not exists live_flows smallint not null default 0 check (live_flows >= 0);
alter table public.channel_connections add column if not exists waba_status_fields boolean not null default false;

-- Spend alerts (decision 2) are written by the server, not by an admin.
alter table public.platform_audit alter column admin_id drop not null;

-- 1. Configuration (edited on devices, synced to every member of the clinic).
create table if not exists public.messaging_settings (
  id                         uuid primary key,
  org_id                     uuid not null unique references public.organizations (id),
  quiet_from                 smallint not null default 1320 check (quiet_from between 0 and 1439),
  quiet_to                   smallint not null default 540 check (quiet_to between 0 and 1439),
  weekly_cap                 smallint not null default 4 check (weekly_cap between 0 and 50),
  weekly_marketing_cap       smallint not null default 2 check (weekly_marketing_cap between 0 and 50),
  daily_spend_cap_usd_micro  bigint not null default 5000000 check (daily_spend_cap_usd_micro between 0 and 1000000000),
  spend_today_usd_micro      bigint not null default 0,
  spend_month_usd_micro      bigint not null default 0,
  spend_day                  date,
  test_numbers               text not null default '' check (char_length(test_numbers) <= 120),
  engine_paused              boolean not null default false,
  engine_paused_reason       text check (engine_paused_reason is null or char_length(engine_paused_reason) <= 300),
  rate_now_used              smallint not null default 0,
  rate_now_day               date,
  created_at                 timestamptz not null default now(),
  updated_at                 timestamptz not null default now(),
  created_by                 uuid references public.members (id),
  updated_by                 uuid references public.members (id),
  device_id                  uuid references public.devices (id),
  deleted_at                 timestamptz,
  server_received_at         timestamptz not null default now(),
  field_times                jsonb not null default '{}'::jsonb,
  constraint messaging_settings_caps check (weekly_marketing_cap <= weekly_cap)
);

-- Global, written by the Synapse team (M7). The row with the latest valid_from <= today wins.
create table if not exists public.presets (
  id                 uuid primary key default gen_random_uuid(),
  key                text not null check (key ~ '^[a-z][a-z0-9_]{1,60}$'),
  kind               text not null check (kind in ('bundle', 'flow', 'rule', 'template', 'tag')),
  name_en            text not null check (char_length(name_en) between 1 and 120),
  name_ar            text check (name_ar is null or char_length(name_ar) <= 120),
  description_en     text check (description_en is null or char_length(description_en) <= 1000),
  description_ar     text check (description_ar is null or char_length(description_ar) <= 1000),
  department_hint    text check (department_hint is null or char_length(department_hint) <= 200),
  country_hint       text check (country_hint is null or country_hint ~ '^[A-Z]{2}$'),
  version            integer not null default 1 check (version >= 1),
  content            jsonb not null default '{}'::jsonb check (jsonb_typeof(content) = 'object'),
  updated_by         uuid references auth.users (id),
  archived_at        timestamptz,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  server_received_at timestamptz not null default now()
);
create unique index if not exists presets_key on public.presets (key) where archived_at is null;
create index if not exists presets_updated_by_idx on public.presets (updated_by);

create table if not exists public.message_templates (
  id                  uuid primary key,
  org_id              uuid not null references public.organizations (id),
  key                 text not null check (key ~ '^[a-z][a-z0-9_]{1,40}$'),
  version             smallint not null default 1 check (version between 1 and 999),
  kind                text not null default 'template' check (kind in ('template', 'session')),
  category            text check (category is null or category in ('marketing', 'utility', 'authentication')),
  language            text not null default 'ar' check (language ~ '^[a-z]{2}(_[A-Z]{2})?$'),
  name_en             text check (name_en is null or char_length(name_en) <= 120),
  name_ar             text check (name_ar is null or char_length(name_ar) <= 120),
  description_en      text check (description_en is null or char_length(description_en) <= 500),
  description_ar      text check (description_ar is null or char_length(description_ar) <= 500),
  header_text         text check (header_text is null or char_length(header_text) <= 60),
  body                text not null default '' check (char_length(body) <= 1024),
  footer              text check (footer is null or char_length(footer) <= 60),
  buttons             jsonb not null default '[]'::jsonb
                      check (jsonb_typeof(buttons) = 'array' and jsonb_array_length(buttons) <= 10),
  variable_fallbacks  jsonb not null default '{}'::jsonb check (jsonb_typeof(variable_fallbacks) = 'object'),
  department_id       uuid,
  sub_specialty       text check (sub_specialty is null or char_length(sub_specialty) <= 60),
  status              text not null default 'draft'
                      check (status in ('draft', 'submitted', 'approved', 'rejected', 'paused', 'disabled', 'archived')),
  status_reason       text check (status_reason is null or char_length(status_reason) <= 300),
  status_at           timestamptz,
  quality             text not null default 'unknown' check (quality in ('green', 'yellow', 'red', 'unknown')),
  meta_template_id    text,
  submitted_by        uuid references public.members (id),
  submitted_at        timestamptz,
  replaces_id         uuid,
  preset_id           uuid references public.presets (id),
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  created_by          uuid references public.members (id),
  updated_by          uuid references public.members (id),
  device_id           uuid references public.devices (id),
  deleted_at          timestamptz,
  server_received_at  timestamptz not null default now(),
  field_times         jsonb not null default '{}'::jsonb,
  constraint message_templates_id_org_key unique (id, org_id),
  constraint message_templates_kind_shape check ((kind = 'session') = (category is null)),
  constraint message_templates_session_buttons check (kind = 'template' or jsonb_array_length(buttons) <= 3),
  constraint message_templates_department_fk foreign key (department_id, org_id) references public.departments (id, org_id),
  constraint message_templates_replaces_fk foreign key (replaces_id, org_id) references public.message_templates (id, org_id)
);
create unique index if not exists message_templates_key_version
  on public.message_templates (org_id, key, version) where deleted_at is null;
create index if not exists message_templates_org_status_idx on public.message_templates (org_id, status);
create index if not exists message_templates_department_idx on public.message_templates (department_id, org_id);
create index if not exists message_templates_replaces_idx on public.message_templates (replaces_id, org_id);
create index if not exists message_templates_preset_idx on public.message_templates (preset_id);

create table if not exists public.flows (
  id                  uuid primary key,
  org_id              uuid not null references public.organizations (id),
  key                 text not null check (key ~ '^[a-z][a-z0-9_]{1,40}$'),
  name_en             text check (name_en is null or char_length(name_en) <= 120),
  name_ar             text check (name_ar is null or char_length(name_ar) <= 120),
  description_en      text check (description_en is null or char_length(description_en) <= 1000),
  description_ar      text check (description_ar is null or char_length(description_ar) <= 1000),
  department_id       uuid,
  sub_specialty       text check (sub_specialty is null or char_length(sub_specialty) <= 60),
  kind                text not null default 'sales' check (kind in ('care', 'sales')),
  priority            smallint not null default 5 check (priority between 1 and 10),
  state               text not null default 'draft' check (state in ('draft', 'active', 'paused', 'archived')),
  current_version_id  uuid,
  draft_version_id    uuid,
  reentry             text not null default 'never' check (reentry in ('never', 'after_days', 'always')),
  reentry_days        smallint check (reentry_days is null or reentry_days between 1 and 3650),
  daily_entry_cap     integer not null default 200 check (daily_entry_cap between 1 and 5000),
  reply_stops         boolean not null default true,
  goal_event          text check (goal_event is null or goal_event ~ '^[a-z][a-z_]{1,40}$'),
  goal_conditions     jsonb not null default '{}'::jsonb check (jsonb_typeof(goal_conditions) = 'object'),
  activation_problem  text check (activation_problem is null or char_length(activation_problem) <= 300),
  preset_id           uuid references public.presets (id),
  activated_at        timestamptz,
  activated_by        uuid references public.members (id),
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  created_by          uuid references public.members (id),
  updated_by          uuid references public.members (id),
  device_id           uuid references public.devices (id),
  deleted_at          timestamptz,
  server_received_at  timestamptz not null default now(),
  field_times         jsonb not null default '{}'::jsonb,
  constraint flows_id_org_key unique (id, org_id),
  constraint flows_reentry_days check (reentry <> 'after_days' or reentry_days is not null),
  constraint flows_department_fk foreign key (department_id, org_id) references public.departments (id, org_id)
);
create unique index if not exists flows_org_key on public.flows (org_id, key) where deleted_at is null;
create index if not exists flows_org_state_idx on public.flows (org_id, state) where deleted_at is null;
create index if not exists flows_department_idx on public.flows (department_id, org_id);
create index if not exists flows_preset_idx on public.flows (preset_id);
create index if not exists flows_activated_by_idx on public.flows (activated_by);

create table if not exists public.flow_versions (
  id                  uuid primary key,
  org_id              uuid not null references public.organizations (id),
  flow_id             uuid not null,
  version_no          smallint not null check (version_no between 1 and 9999),
  first_step_id       uuid,
  published_at        timestamptz,
  note                text check (note is null or char_length(note) <= 300),
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  created_by          uuid references public.members (id),
  updated_by          uuid references public.members (id),
  device_id           uuid references public.devices (id),
  deleted_at          timestamptz,
  server_received_at  timestamptz not null default now(),
  field_times         jsonb not null default '{}'::jsonb,
  constraint flow_versions_id_org_key unique (id, org_id),
  constraint flow_versions_flow_fk foreign key (flow_id, org_id) references public.flows (id, org_id)
);
create unique index if not exists flow_versions_flow_no on public.flow_versions (flow_id, version_no) where deleted_at is null;
create index if not exists flow_versions_flow_idx on public.flow_versions (flow_id, org_id);

alter table public.flows drop constraint if exists flows_current_version_fk;
alter table public.flows add constraint flows_current_version_fk
  foreign key (current_version_id, org_id) references public.flow_versions (id, org_id);
alter table public.flows drop constraint if exists flows_draft_version_fk;
alter table public.flows add constraint flows_draft_version_fk
  foreign key (draft_version_id, org_id) references public.flow_versions (id, org_id);
create index if not exists flows_current_version_idx on public.flows (current_version_id, org_id);
create index if not exists flows_draft_version_idx on public.flows (draft_version_id, org_id);

create table if not exists public.flow_steps (
  id                    uuid primary key,
  org_id                uuid not null references public.organizations (id),
  version_id            uuid not null,
  step_key              text not null check (step_key ~ '^[a-z0-9_]{1,40}$'),
  sort                  smallint not null default 0,
  kind                  text not null check (kind in ('message', 'wait', 'branch', 'tag', 'stage', 'task', 'notify', 'split', 'goto_flow', 'end')),
  next_step_id          uuid,
  else_step_id          uuid,
  method                text check (method is null or method in ('wa_auto', 'wa_manual', 'call_task', 'sms', 'email')),
  fallback1             text check (fallback1 is null or fallback1 in ('wa_auto', 'wa_manual', 'call_task', 'sms', 'email')),
  fallback2             text check (fallback2 is null or fallback2 in ('wa_auto', 'wa_manual', 'call_task', 'sms', 'email')),
  template_id           uuid,
  session_template_id   uuid,
  not_after_minutes     integer check (not_after_minutes is null or not_after_minutes between 1 and 525600),
  not_after_anchor      text check (not_after_anchor is null or not_after_anchor in ('due', 'subject')),
  wait_kind             text check (wait_kind is null or wait_kind in ('duration', 'until_time', 'until_event', 'relative_to_subject')),
  wait_minutes          integer check (wait_minutes is null or wait_minutes between -525600 and 525600),
  wait_event            text check (wait_event is null or wait_event ~ '^[a-z][a-z_]{1,40}$'),
  wait_max_minutes      integer check (wait_max_minutes is null or wait_max_minutes between 1 and 525600),
  wait_at_minute        smallint check (wait_at_minute is null or wait_at_minute between 0 and 1439),
  condition             jsonb check (condition is null or jsonb_typeof(condition) = 'object'),
  tag_id                uuid,
  tag_action            text check (tag_action is null or tag_action in ('add', 'remove')),
  tag_days              smallint check (tag_days is null or tag_days between 1 and 3650),
  stage                 text check (stage is null or stage in ('lead', 'booked', 'attended', 'plan', 'completed', 'returned', 'lost')),
  subject_item_id       uuid,
  task_title_en         text check (task_title_en is null or char_length(task_title_en) <= 120),
  task_title_ar         text check (task_title_ar is null or char_length(task_title_ar) <= 120),
  task_role_id          uuid,
  notify_role_id        uuid,
  notify_member_id      uuid,
  notify_text_en        text check (notify_text_en is null or char_length(notify_text_en) <= 300),
  notify_text_ar        text check (notify_text_ar is null or char_length(notify_text_ar) <= 300),
  split_percent         smallint check (split_percent is null or split_percent between 1 and 99),
  target_flow_id        uuid,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  created_by            uuid references public.members (id),
  updated_by            uuid references public.members (id),
  device_id             uuid references public.devices (id),
  deleted_at            timestamptz,
  server_received_at    timestamptz not null default now(),
  field_times           jsonb not null default '{}'::jsonb,
  constraint flow_steps_id_org_key unique (id, org_id),
  constraint flow_steps_version_fk foreign key (version_id, org_id) references public.flow_versions (id, org_id),
  constraint flow_steps_template_fk foreign key (template_id, org_id) references public.message_templates (id, org_id),
  constraint flow_steps_session_template_fk foreign key (session_template_id, org_id) references public.message_templates (id, org_id),
  constraint flow_steps_tag_fk foreign key (tag_id, org_id) references public.tags (id, org_id),
  constraint flow_steps_item_fk foreign key (subject_item_id, org_id) references public.catalog_items (id, org_id),
  constraint flow_steps_target_fk foreign key (target_flow_id, org_id) references public.flows (id, org_id),
  constraint flow_steps_task_role_fk foreign key (task_role_id) references public.roles (id),
  constraint flow_steps_notify_role_fk foreign key (notify_role_id) references public.roles (id),
  constraint flow_steps_notify_member_fk foreign key (notify_member_id) references public.members (id)
);
create unique index if not exists flow_steps_version_key on public.flow_steps (version_id, step_key) where deleted_at is null;
create index if not exists flow_steps_version_idx on public.flow_steps (version_id, org_id);
create index if not exists flow_steps_template_idx on public.flow_steps (template_id, org_id);
create index if not exists flow_steps_session_template_idx on public.flow_steps (session_template_id, org_id);
create index if not exists flow_steps_tag_idx on public.flow_steps (tag_id, org_id);
create index if not exists flow_steps_item_idx on public.flow_steps (subject_item_id, org_id);
create index if not exists flow_steps_target_idx on public.flow_steps (target_flow_id, org_id);
create index if not exists flow_steps_task_role_idx on public.flow_steps (task_role_id);
create index if not exists flow_steps_notify_role_idx on public.flow_steps (notify_role_id);
create index if not exists flow_steps_notify_member_idx on public.flow_steps (notify_member_id);
create index if not exists flow_steps_wait_event_idx on public.flow_steps (org_id, wait_event) where wait_event is not null;

create table if not exists public.rules (
  id                  uuid primary key,
  org_id              uuid not null references public.organizations (id),
  key                 text not null check (key ~ '^[a-z][a-z0-9_]{1,40}$'),
  name_en             text check (name_en is null or char_length(name_en) <= 120),
  name_ar             text check (name_ar is null or char_length(name_ar) <= 120),
  description_en      text check (description_en is null or char_length(description_en) <= 1000),
  description_ar      text check (description_ar is null or char_length(description_ar) <= 1000),
  department_id       uuid,
  sub_specialty       text check (sub_specialty is null or char_length(sub_specialty) <= 60),
  owner               text not null default 'clinic' check (owner in ('clinic', 'synapse', 'system')),
  priority            smallint not null default 5 check (priority between 1 and 10),
  state               text not null default 'draft' check (state in ('draft', 'active', 'paused')),
  event_key           text not null check (event_key ~ '^[a-z][a-z_]{1,40}$'),
  event_item_id       uuid,
  conditions          jsonb not null default '{"all": []}'::jsonb check (jsonb_typeof(conditions) = 'object'),
  actions             jsonb not null default '[]'::jsonb check (jsonb_typeof(actions) = 'array' and jsonb_array_length(actions) <= 5),
  backfill_days       smallint check (backfill_days is null or backfill_days in (30, 60, 90)),
  activation_problem  text check (activation_problem is null or char_length(activation_problem) <= 300),
  fired_30d           integer not null default 0,
  last_fired_at       timestamptz,
  preset_id           uuid references public.presets (id),
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  created_by          uuid references public.members (id),
  updated_by          uuid references public.members (id),
  device_id           uuid references public.devices (id),
  deleted_at          timestamptz,
  server_received_at  timestamptz not null default now(),
  field_times         jsonb not null default '{}'::jsonb,
  constraint rules_id_org_key unique (id, org_id),
  constraint rules_department_fk foreign key (department_id, org_id) references public.departments (id, org_id),
  constraint rules_item_fk foreign key (event_item_id, org_id) references public.catalog_items (id, org_id)
);
create unique index if not exists rules_org_key on public.rules (org_id, key) where deleted_at is null;
create index if not exists rules_org_event_active_idx on public.rules (org_id, event_key) where state = 'active' and deleted_at is null;
create index if not exists rules_department_idx on public.rules (department_id, org_id);
create index if not exists rules_item_idx on public.rules (event_item_id, org_id);
create index if not exists rules_preset_idx on public.rules (preset_id);

-- 2. Runtime.
create table if not exists public.engine_queue (
  id              bigint generated always as identity primary key,
  org_id          uuid not null references public.organizations (id),
  contact_id      uuid,
  event_key       text not null,
  event_ref       uuid,
  data            jsonb not null default '{}'::jsonb,
  occurred_at     timestamptz not null default now(),
  arrived_at      timestamptz not null default now(),
  not_before      timestamptz,
  depth           smallint not null default 0 check (depth between 0 and 3),
  caused_by_rule  uuid,
  processed_at    timestamptz,
  result          text check (result is null or result in ('done', 'no_rule', 'depth_limit', 'too_old', 'error'))
);
create index if not exists engine_queue_waiting_idx on public.engine_queue (arrived_at) where processed_at is null;
create index if not exists engine_queue_processed_idx on public.engine_queue (processed_at) where processed_at is not null;
create index if not exists engine_queue_org_idx on public.engine_queue (org_id);

create table if not exists public.engine_seen (
  org_id     uuid not null references public.organizations (id),
  source_id  uuid not null,
  item_id    uuid not null,
  event_key  text not null,
  at         timestamptz not null default now(),
  primary key (org_id, source_id, item_id, event_key)
);
create index if not exists engine_seen_at_idx on public.engine_seen (at);

create table if not exists public.engine_listeners (
  org_id     uuid not null references public.organizations (id),
  event_key  text not null,
  rules      integer not null default 0,
  flows      integer not null default 0,
  updated_at timestamptz not null default now(),
  primary key (org_id, event_key)
);

-- When growth_tick last called each Edge Function (at most once a minute each).
create table if not exists public.engine_calls (
  name text primary key check (name in ('flow-send', 'ai-rate', 'spend_reconcile')),
  at   timestamptz not null
);

create table if not exists public.flow_runs (
  id                  uuid primary key,
  org_id              uuid not null references public.organizations (id),
  flow_id             uuid not null,
  version_id          uuid not null,
  contact_id          uuid not null,
  identity_id         uuid,
  status              text not null default 'active'
                      check (status in ('active', 'waiting', 'goal', 'ended', 'stopped', 'handed_over', 'replaced',
                                        'expired', 'failed', 'merged')),
  kind                text not null check (kind in ('care', 'sales')),
  priority            smallint not null check (priority between 1 and 10),
  current_step_id     uuid,
  next_at             timestamptz,
  waiting_for         text check (waiting_for is null or char_length(waiting_for) <= 80),
  subject_kind        text check (subject_kind is null or subject_kind in ('appointment', 'visit', 'visit_item', 'item', 'conversation')),
  subject_id          uuid,
  subject_at          timestamptz,
  split_side          text check (split_side is null or split_side in ('a', 'b')),
  is_test             boolean not null default false,
  test_log            jsonb not null default '[]'::jsonb check (jsonb_typeof(test_log) = 'array'),
  entered_at          timestamptz not null default now(),
  ended_at            timestamptz,
  end_reason          text check (end_reason is null or char_length(end_reason) <= 80),
  entered_by          text not null default 'rule' check (entered_by in ('rule', 'member', 'preset_backfill', 'flow')),
  entered_by_ref      uuid,
  is_recent           boolean not null default true,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  server_received_at  timestamptz not null default now(),
  constraint flow_runs_id_org_key unique (id, org_id),
  constraint flow_runs_flow_fk foreign key (flow_id, org_id) references public.flows (id, org_id),
  constraint flow_runs_version_fk foreign key (version_id, org_id) references public.flow_versions (id, org_id),
  constraint flow_runs_contact_fk foreign key (contact_id, org_id) references public.contacts (id, org_id),
  constraint flow_runs_identity_fk foreign key (identity_id, org_id) references public.channel_identities (id, org_id),
  constraint flow_runs_step_fk foreign key (current_step_id, org_id) references public.flow_steps (id, org_id)
);
create index if not exists flow_runs_due_idx on public.flow_runs (next_at) where status in ('active', 'waiting');
create unique index if not exists flow_runs_live_flow_key
  on public.flow_runs (flow_id, contact_id) where status in ('active', 'waiting');
create unique index if not exists flow_runs_live_kind_key
  on public.flow_runs (org_id, contact_id, kind) where status in ('active', 'waiting') and not is_test;
create index if not exists flow_runs_flow_idx on public.flow_runs (flow_id, org_id);
create index if not exists flow_runs_version_idx on public.flow_runs (version_id, org_id);
create index if not exists flow_runs_contact_idx on public.flow_runs (contact_id, org_id);
create index if not exists flow_runs_identity_idx on public.flow_runs (identity_id, org_id);
create index if not exists flow_runs_step_idx on public.flow_runs (current_step_id, org_id);
create index if not exists flow_runs_recent_old_idx on public.flow_runs (ended_at) where is_recent and ended_at is not null;
create index if not exists flow_runs_waiting_for_idx on public.flow_runs (org_id, waiting_for)
  where status = 'waiting' and waiting_for is not null;

create table if not exists public.flow_tasks (
  id                  uuid primary key,
  org_id              uuid not null references public.organizations (id),
  run_id              uuid,
  send_id             uuid,
  rule_id             uuid,
  contact_id          uuid not null,
  kind                text not null default 'call' check (kind in ('call')),
  title_en            text check (title_en is null or char_length(title_en) <= 120),
  title_ar            text check (title_ar is null or char_length(title_ar) <= 120),
  note                text check (note is null or char_length(note) <= 500),
  role_id             uuid references public.roles (id),
  due_at              timestamptz not null default now(),
  status              text not null default 'open' check (status in ('open', 'done', 'cancelled')),
  outcome             text check (outcome is null or outcome in ('booked', 'reached', 'no_answer', 'not_interested', 'wrong_number')),
  outcome_note        text check (outcome_note is null or char_length(outcome_note) <= 500),
  done_by             uuid references public.members (id),
  done_at             timestamptz,
  is_recent           boolean not null default true,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  created_by          uuid references public.members (id),
  updated_by          uuid references public.members (id),
  device_id           uuid references public.devices (id),
  deleted_at          timestamptz,
  server_received_at  timestamptz not null default now(),
  field_times         jsonb not null default '{}'::jsonb,
  constraint flow_tasks_id_org_key unique (id, org_id),
  constraint flow_tasks_run_fk foreign key (run_id, org_id) references public.flow_runs (id, org_id),
  constraint flow_tasks_contact_fk foreign key (contact_id, org_id) references public.contacts (id, org_id),
  constraint flow_tasks_rule_fk foreign key (rule_id, org_id) references public.rules (id, org_id),
  constraint flow_tasks_done_shape check (status <> 'done' or outcome is not null)
);
create index if not exists flow_tasks_open_idx on public.flow_tasks (org_id, due_at) where status = 'open';
create index if not exists flow_tasks_run_idx on public.flow_tasks (run_id, org_id);
create index if not exists flow_tasks_contact_idx on public.flow_tasks (contact_id, org_id);
create index if not exists flow_tasks_rule_idx on public.flow_tasks (rule_id, org_id);
create index if not exists flow_tasks_role_idx on public.flow_tasks (role_id);
create index if not exists flow_tasks_done_by_idx on public.flow_tasks (done_by);
create index if not exists flow_tasks_created_by_idx on public.flow_tasks (created_by);
create index if not exists flow_tasks_updated_by_idx on public.flow_tasks (updated_by);
create index if not exists flow_tasks_device_idx on public.flow_tasks (device_id);

create table if not exists public.flow_sends (
  id                   uuid primary key default gen_random_uuid(),
  org_id               uuid not null references public.organizations (id),
  run_id               uuid not null,
  step_id              uuid not null,
  contact_id           uuid not null,
  identity_id          uuid,
  is_test              boolean not null default false,
  method               text not null check (method in ('wa_auto', 'wa_manual', 'call_task', 'sms', 'email')),
  attempt              smallint not null default 1 check (attempt between 1 and 3),
  template_id          uuid,
  variables            jsonb,
  category             text check (category is null or category in ('marketing', 'utility', 'authentication', 'service')),
  estimated_usd_micro  integer not null default 0 check (estimated_usd_micro >= 0),
  due_at               timestamptz not null default now(),
  first_due_at         timestamptz not null default now(),
  not_after            timestamptz,
  state                text not null default 'queued'
                       check (state in ('queued', 'claimed', 'sent', 'manual_pending', 'task_open', 'done', 'skipped',
                                        'expired', 'failed', 'fell_back')),
  reason               text check (reason is null or char_length(reason) <= 60),
  retries              smallint not null default 0,
  claimed_at           timestamptz,
  message_id           uuid,
  task_id              uuid,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now(),
  constraint flow_sends_id_org_key unique (id, org_id),
  constraint flow_sends_run_fk foreign key (run_id, org_id) references public.flow_runs (id, org_id),
  constraint flow_sends_step_fk foreign key (step_id, org_id) references public.flow_steps (id, org_id),
  constraint flow_sends_contact_fk foreign key (contact_id, org_id) references public.contacts (id, org_id),
  constraint flow_sends_identity_fk foreign key (identity_id, org_id) references public.channel_identities (id, org_id),
  constraint flow_sends_template_fk foreign key (template_id, org_id) references public.message_templates (id, org_id),
  constraint flow_sends_message_fk foreign key (message_id, org_id) references public.messages (id, org_id),
  constraint flow_sends_task_fk foreign key (task_id, org_id) references public.flow_tasks (id, org_id)
);
create index if not exists flow_sends_due_idx on public.flow_sends (due_at) where state = 'queued';
create index if not exists flow_sends_claimed_idx on public.flow_sends (claimed_at) where state = 'claimed';
create unique index if not exists flow_sends_step_attempt_key on public.flow_sends (run_id, step_id, attempt);
create index if not exists flow_sends_run_idx on public.flow_sends (run_id, org_id);
create index if not exists flow_sends_step_idx on public.flow_sends (step_id, org_id);
create index if not exists flow_sends_contact_idx on public.flow_sends (contact_id, org_id);
create index if not exists flow_sends_identity_idx on public.flow_sends (identity_id, org_id);
create index if not exists flow_sends_template_idx on public.flow_sends (template_id, org_id);
create index if not exists flow_sends_message_idx on public.flow_sends (message_id, org_id);
create index if not exists flow_sends_task_idx on public.flow_sends (task_id, org_id);
create index if not exists flow_sends_created_idx on public.flow_sends (created_at);

alter table public.flow_tasks drop constraint if exists flow_tasks_send_fk;
alter table public.flow_tasks add constraint flow_tasks_send_fk foreign key (send_id, org_id) references public.flow_sends (id, org_id);
create index if not exists flow_tasks_send_idx on public.flow_tasks (send_id, org_id);

create table if not exists public.flow_step_stats (
  id                  uuid primary key,
  org_id              uuid not null references public.organizations (id),
  flow_id             uuid not null,
  version_id          uuid not null,
  step_id             uuid not null,
  day                 date not null,
  split_side          text not null default '' check (split_side in ('', 'a', 'b')),
  entered             integer not null default 0,
  sent                integer not null default 0,
  delivered           integer not null default 0,
  read                integer not null default 0,
  replied             integer not null default 0,
  failed              integer not null default 0,
  skipped             jsonb not null default '{}'::jsonb check (jsonb_typeof(skipped) = 'object'),
  expired             integer not null default 0,
  booked              integer not null default 0,
  paid_minor          bigint not null default 0,
  cost_usd_micro      bigint not null default 0,
  free_count          integer not null default 0,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  server_received_at  timestamptz not null default now(),
  constraint flow_step_stats_flow_fk foreign key (flow_id, org_id) references public.flows (id, org_id),
  constraint flow_step_stats_version_fk foreign key (version_id, org_id) references public.flow_versions (id, org_id),
  constraint flow_step_stats_step_fk foreign key (step_id, org_id) references public.flow_steps (id, org_id)
);
create unique index if not exists flow_step_stats_key on public.flow_step_stats (step_id, day, split_side);
create index if not exists flow_step_stats_flow_idx on public.flow_step_stats (flow_id, org_id, day);
create index if not exists flow_step_stats_version_idx on public.flow_step_stats (version_id, org_id);
create index if not exists flow_step_stats_step_fk_idx on public.flow_step_stats (step_id, org_id);
create index if not exists flow_step_stats_day_idx on public.flow_step_stats (day);

-- Decision 2: one row per clinic and clinic day. Shown in the admin console; copied to messaging_settings.spend_*.
create table if not exists public.spend_days (
  org_id                   uuid not null references public.organizations (id),
  day                      date not null,
  estimated_usd_micro      bigint not null default 0,
  confirmed_usd_micro      bigint not null default 0,
  confirmed_est_usd_micro  bigint not null default 0,
  paid_sends               integer not null default 0,
  free_sends               integer not null default 0,
  held_sends               integer not null default 0,
  alert80_at               timestamptz,
  alert100_at              timestamptz,
  meta_usd_micro           bigint,
  diff_usd_micro           bigint,
  reconciled_at            timestamptz,
  updated_at               timestamptz not null default now(),
  primary key (org_id, day)
);
create index if not exists spend_days_day_idx on public.spend_days (day);

create table if not exists public.rule_fires (
  id              bigint generated always as identity primary key,
  org_id          uuid not null references public.organizations (id),
  rule_id         uuid not null,
  contact_id      uuid,
  queue_id        bigint,
  at              timestamptz not null default now(),
  actions_done    smallint not null default 0,
  skipped_reason  text check (skipped_reason is null or char_length(skipped_reason) <= 60)
);
create index if not exists rule_fires_rule_idx on public.rule_fires (rule_id, at);
create index if not exists rule_fires_at_idx on public.rule_fires (at);
create index if not exists rule_fires_org_idx on public.rule_fires (org_id);

-- 3. AI rating (station 5; used from M6 on).
create table if not exists public.conversation_ratings (
  id               bigint generated always as identity primary key,
  org_id           uuid not null references public.organizations (id),
  conversation_id  uuid not null,
  contact_id       uuid,
  source           text not null check (source in ('ai', 'automatic', 'manual')),
  grade            text not null check (grade in ('hot', 'warm', 'cold')),
  score            smallint check (score is null or score between 0 and 100),
  item_id          uuid,
  service_key      text check (service_key is null or service_key in ('item', 'general_checkup', 'unclear')),
  concerns         smallint not null default 0 check (concerns between 0 and 63),
  confidence       text check (confidence is null or confidence in ('high', 'medium', 'low')),
  reason           text check (reason is null or char_length(reason) <= 200),
  model            text check (model is null or char_length(model) <= 80),
  upto_at          timestamptz,
  by_member        uuid references public.members (id),
  at               timestamptz not null default now()
);
create index if not exists conversation_ratings_conversation_idx on public.conversation_ratings (conversation_id, at);
create index if not exists conversation_ratings_at_idx on public.conversation_ratings (at);
create index if not exists conversation_ratings_org_idx on public.conversation_ratings (org_id);
create index if not exists conversation_ratings_member_idx on public.conversation_ratings (by_member);

create table if not exists public.conversation_ratings_monthly (
  org_id  uuid not null references public.organizations (id),
  month   date not null,
  source  text not null,
  grade   text not null,
  n       integer not null default 0,
  primary key (org_id, month, source, grade)
);

create table if not exists public.ai_usage (
  org_id         uuid not null references public.organizations (id),
  day            date not null,
  requests       integer not null default 0,
  conversations  integer not null default 0,
  tokens_in      bigint not null default 0,
  tokens_out     bigint not null default 0,
  errors         integer not null default 0,
  rate_now       integer not null default 0,
  primary key (org_id, day)
);
create index if not exists ai_usage_day_idx on public.ai_usage (day);

create table if not exists public.ai_settings (
  id                   smallint primary key default 1 check (id = 1),
  model                text not null default 'gemini-3.1-flash-lite' check (char_length(model) between 3 and 80),
  key_secret_id        uuid,
  daily_requests       integer not null default 400 check (daily_requests between 0 and 100000),
  daily_conversations  integer not null default 4000 check (daily_conversations between 0 and 1000000),
  per_clinic_share     smallint not null default 20 check (per_clinic_share between 1 and 100),
  batch_size           smallint not null default 10 check (batch_size between 1 and 50),
  batch_tokens         integer not null default 12000 check (batch_tokens between 1000 and 200000),
  rpm                  smallint not null default 8 check (rpm between 1 and 1000),
  rate_now_daily       smallint not null default 30 check (rate_now_daily between 0 and 1000),
  enabled              boolean not null default false,
  paused_until         timestamptz,
  updated_at           timestamptz not null default now()
);

-- 4. Platform (global; org_id is not a column). Synced through the `platform` stream.
create table if not exists public.price_table (
  id                  uuid primary key default gen_random_uuid(),
  country             text not null check (country ~ '^[A-Z]{2}$'),
  category            text not null check (category in ('marketing', 'utility', 'authentication', 'service')),
  usd_micro           integer not null check (usd_micro between 0 and 10000000),
  valid_from          date not null,
  note                text check (note is null or char_length(note) <= 300),
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  server_received_at  timestamptz not null default now()
);
create unique index if not exists price_table_key on public.price_table (country, category, valid_from);

-- 5. Stamps, RLS, publication.
do $do$
declare
  t text;
begin
  -- Synced to every member of the clinic.
  foreach t in array array['messaging_settings', 'message_templates', 'flows', 'flow_versions', 'flow_steps', 'rules',
                           'flow_tasks'] loop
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
  -- Synced to members whose role holds automation.view.
  foreach t in array array['flow_runs', 'flow_step_stats'] loop
    execute format('drop trigger if exists %I on public.%I', t || '_stamp', t);
    execute format('create trigger %I before insert or update on public.%I
                    for each row execute function public.stamp_server_received_at()', t || '_stamp', t);
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists %I on public.%I', t || '_select', t);
    execute format('create policy %I on public.%I for select to authenticated
                    using (org_id in (select public.my_org_ids()) and public.has_permission(org_id, ''automation.view''))',
                   t || '_select', t);
    if not exists (select 1 from pg_publication_tables
                   where pubname = 'powersync' and schemaname = 'public' and tablename = t) then
      execute format('alter publication powersync add table public.%I', t);
    end if;
  end loop;
  -- Global: prices to everyone; the preset catalogue only to platform admins (devices get its catalogue
  -- columns through the platform stream; the content is fetched online through platform-admin).
  foreach t in array array['price_table', 'presets'] loop
    execute format('drop trigger if exists %I on public.%I', t || '_stamp', t);
    execute format('create trigger %I before insert or update on public.%I
                    for each row execute function public.stamp_server_received_at()', t || '_stamp', t);
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists %I on public.%I', t || '_select', t);
    if not exists (select 1 from pg_publication_tables
                   where pubname = 'powersync' and schemaname = 'public' and tablename = t) then
      execute format('alter publication powersync add table public.%I', t);
    end if;
  end loop;
  -- Server only.
  foreach t in array array['engine_queue', 'engine_seen', 'engine_listeners', 'engine_calls', 'flow_sends',
                           'spend_days', 'rule_fires', 'conversation_ratings', 'conversation_ratings_monthly',
                           'ai_usage', 'ai_settings'] loop
    execute format('alter table public.%I enable row level security', t);
  end loop;
end
$do$;
create policy price_table_select on public.price_table for select to authenticated using (true);
create policy presets_select on public.presets for select to authenticated using (public.is_platform_admin());

-- 6. Seeds: every clinic gets its messaging settings with the decided defaults (decisions 1 and 2), and new clinics
--    get them in create_clinic (below). Prices are third-party figures (research R15), to be checked against Meta's
--    rate card before the first real clinic.
insert into public.messaging_settings (id, org_id)
select public._uuid_v5(o.id::text || 'messaging_settings'), o.id from public.organizations o
on conflict (org_id) do nothing;

insert into public.price_table (country, category, usd_micro, valid_from, note) values
  ('EG', 'marketing', 64400, date '2026-10-01', 'Unverified third-party figure (research R15); check against Meta''s rate card'),
  ('EG', 'utility', 3600, date '2026-10-01', 'Unverified third-party figure (research R15); check against Meta''s rate card'),
  ('EG', 'authentication', 3600, date '2026-10-01', 'Unverified third-party figure (research R15); check against Meta''s rate card'),
  ('SA', 'marketing', 45500, date '2026-10-01', 'Unverified third-party figure (research R15); check against Meta''s rate card'),
  ('SA', 'utility', 11500, date '2026-10-01', 'Unverified third-party figure (research R15); check against Meta''s rate card')
on conflict (country, category, valid_from) do nothing;

-- Off until trial T5 passes (specs/017 T046); the key goes to Vault from the admin console.
insert into public.ai_settings (id) values (1) on conflict (id) do nothing;

do $mig$
declare
  v_def text := pg_get_functiondef('public.create_clinic(text,jsonb,uuid,text,text)'::regprocedure);
  v_anchor text := $a$  perform public.seed_patient_flags(v_org);$a$;
begin
  if v_def like '%messaging_settings%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'create_clinic anchor not found exactly once (engine)';
  end if;
  execute replace(v_def, v_anchor, v_anchor || $a$
  insert into public.messaging_settings (id, org_id)
  values (public._uuid_v5(v_org::text || 'messaging_settings'), v_org)
  on conflict (org_id) do nothing;$a$);
end;
$mig$;

-- 7. Permissions automation.view and automation.manage (decision 8: the owner and the Synapse team both, a branch
--    manager views only), patched into the live catalogue and templates at exact anchors.
do $mig$
declare
  v_def text := pg_get_functiondef('public.permission_catalogue()'::regprocedure);
  v_anchor text := $a$('tags.manage', 'messages', array['patients.view'], true)$a$;
begin
  if v_def like '%automation.view%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'permission_catalogue anchor not found exactly once (engine)';
  end if;
  execute replace(v_def, v_anchor, v_anchor || $a$,
    ('automation.view', 'automation', array[]::text[], false),
    ('automation.manage', 'automation', array['automation.view'], true)$a$);
end;
$mig$;

do $mig$
declare
  v_def text := pg_get_functiondef('public.role_templates()'::regprocedure);
  v_anchor text := $a$"tags.manage": true}'::jsonb$a$;
begin
  if v_def like '%automation.view%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'role_templates anchor not found exactly once (engine)';
  end if;
  execute replace(v_def, v_anchor, $a$"tags.manage": true, "automation.view": true}'::jsonb$a$);
end;
$mig$;
revoke all on function public.role_templates() from public, anon, authenticated;

update public.roles r set permissions = r.permissions || '{"automation.view": true, "automation.manage": true}'::jsonb
 where r.key in ('owner', 'synapse_team') and not (r.permissions ? 'automation.manage');
update public.roles r set permissions = r.permissions || '{"automation.view": true}'::jsonb
 where r.key = 'branch_manager' and not (r.permissions ? 'automation.view');

-- 8. The audit log learns the engine's sensitive actions (an emergency stop, stopping a person's flow).
--    Read the live list and add to it (other slices extend it too); both shapes of the check are understood.
do $mig$
declare
  v_def text;
  v_vals text[];
  v_add text[];
  c record;
begin
  for c in select * from (values
      ('audit_log_action_check', 'action', array['flow_run_stopped', 'flow_emergency_stop', 'engine_paused']),
      ('audit_log_entity_check', 'entity', array['flow_runs', 'flows', 'messaging_settings'])) as x(conname, col, adds)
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
      raise exception '% has an unexpected shape (engine)', c.conname;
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
