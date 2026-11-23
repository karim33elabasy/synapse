-- Growth engine part 1 (specs/016, M1): channel connections, identities, conversations, messages, ad touches,
-- journeys (opportunities), tags, engagement settings, remote app config, and the raw-notice log.
--
-- Writers:
--   * wa_ingest (server, from the wa-webhook function): identities, conversations, messages, ad touches,
--     wa_raw_events, and contacts it creates as leads.
--   * wa-send (server): outbound messages.
--   * merge_row (devices): tags, opportunities, engagement_settings, conversations.unread_count, manual messages.
--   * tag_contact / untag_contact (devices and server): contact_tags and tag_history.
-- No member reads channel_secrets, tag_history or wa_raw_events: no select policy on them.
-- No partitioned tables (PowerSync replicates each partition separately; specs/016 research A).

-- 0. Changed tables.
alter table public.contacts drop constraint if exists contacts_lifecycle_check;
alter table public.contacts
  add constraint contacts_lifecycle_check check (lifecycle in ('lead', 'active', 'inactive', 'archived', 'merged'));
alter table public.contacts
  add column if not exists first_touch_id  uuid,
  add column if not exists temperature     text not null default 'not_yet'
    check (temperature in ('hot', 'warm', 'cold', 'not_interested', 'unreachable', 'not_yet')),
  add column if not exists temperature_at  timestamptz,
  add column if not exists do_not_message  boolean not null default false;
create index if not exists contacts_org_temperature_idx on public.contacts (org_id, temperature) where deleted_at is null;
create index if not exists contacts_org_lifecycle_idx on public.contacts (org_id, lifecycle) where deleted_at is null;

alter table public.members add column if not exists is_system boolean not null default false;

alter table public.platform_admins
  add column if not exists display_name  text,
  add column if not exists passcode_hash text,
  add column if not exists failed_tries  integer not null default 0,
  add column if not exists locked_until  timestamptz,
  add column if not exists is_owner      boolean not null default false;

-- 1. The clinic's connection to a channel (one per clinic and channel). No secret here.
create table if not exists public.channel_connections (
  id                  uuid primary key,
  org_id              uuid not null references public.organizations (id),
  channel             text not null default 'whatsapp' check (channel in ('whatsapp', 'messenger', 'instagram')),
  phone_number_id     text,
  business_id         text,
  display_phone       text,
  status              text not null default 'not_connected' check (status in ('not_connected', 'connected', 'broken')),
  broken_reason       text check (broken_reason is null or broken_reason in
                        ('token_expired', 'token_expiring', 'signature_failed', 'number_removed', 'payment_missing')),
  quality             text,
  messaging_limit     text,
  token_expires_at    timestamptz,
  checked_at          timestamptz,
  free_service_used   integer not null default 0,
  free_window_hours   integer not null default 72 check (free_window_hours between 24 and 168),
  reply_limit_minutes integer not null default 30 check (reply_limit_minutes between 5 and 1440),
  manual_daily_limit  integer not null default 50 check (manual_daily_limit between 0 and 500),
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  created_by          uuid references public.members (id),
  updated_by          uuid references public.members (id),
  device_id           uuid references public.devices (id),
  deleted_at          timestamptz,
  server_received_at  timestamptz not null default now(),
  field_times         jsonb not null default '{}'::jsonb,
  constraint channel_connections_id_org_key unique (id, org_id)
);
create unique index if not exists channel_connections_org_channel_key
  on public.channel_connections (org_id, channel) where deleted_at is null;
create unique index if not exists channel_connections_phone_key
  on public.channel_connections (phone_number_id) where phone_number_id is not null and deleted_at is null;
create index if not exists channel_connections_created_by_idx on public.channel_connections (created_by);
create index if not exists channel_connections_updated_by_idx on public.channel_connections (updated_by);
create index if not exists channel_connections_device_idx on public.channel_connections (device_id);

-- 1b. Server-only: the receiving path key and the Vault ids of the clinic's secrets.
create table if not exists public.channel_secrets (
  connection_id          uuid primary key references public.channel_connections (id),
  org_id                 uuid not null references public.organizations (id),
  clinic_key             text not null unique check (char_length(clinic_key) >= 24),
  token_secret_id        uuid,
  app_secret_id          uuid,
  verify_token_secret_id uuid,
  signature_failures     integer not null default 0,
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now()
);
create index if not exists channel_secrets_org_idx on public.channel_secrets (org_id);
alter table public.channel_secrets enable row level security;

-- 2. How a person is known on a channel.
create table if not exists public.channel_identities (
  id                  uuid primary key,
  org_id              uuid not null references public.organizations (id),
  channel             text not null check (channel in ('whatsapp', 'messenger', 'instagram')),
  address             text not null check (char_length(address) between 3 and 64),
  platform_user_id    text,
  profile_name        text check (profile_name is null or char_length(profile_name) <= 120),
  contact_id          uuid,
  wa_state            text not null default 'unknown' check (wa_state in ('unknown', 'confirmed', 'none')),
  wa_state_by         text check (wa_state_by is null or wa_state_by in ('inbound', 'delivered', 'failures', 'manual')),
  undeliverable_count integer not null default 0,
  permission          text not null default 'unknown' check (permission in ('unknown', 'given', 'withdrawn')),
  permission_at       timestamptz,
  permission_source   text check (permission_source is null or permission_source in
                        ('inbound_message', 'stop', 'profile', 'not_interested', 'meta_opt_out')),
  last_inbound_at     timestamptz,
  last_delivered_at   timestamptz,
  last_read_at        timestamptz,
  last_reply_at       timestamptz,
  sent_90             integer not null default 0,
  delivered_90        integer not null default 0,
  read_90             integer not null default 0,
  replied_90          integer not null default 0,
  median_read_secs    integer,
  median_reply_secs   integer,
  reads_known         boolean not null default false,
  engagement          text not null default 'unknown'
                      check (engagement in ('engaged', 'reads_no_reply', 'does_not_read', 'unreachable', 'said_no', 'unknown')),
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  created_by          uuid references public.members (id),
  updated_by          uuid references public.members (id),
  device_id           uuid references public.devices (id),
  deleted_at          timestamptz,
  server_received_at  timestamptz not null default now(),
  field_times         jsonb not null default '{}'::jsonb,
  constraint channel_identities_id_org_key unique (id, org_id),
  constraint channel_identities_contact_fk foreign key (contact_id, org_id) references public.contacts (id, org_id)
);
create unique index if not exists channel_identities_address_key
  on public.channel_identities (org_id, channel, address) where deleted_at is null;
create index if not exists channel_identities_contact_idx on public.channel_identities (contact_id, org_id);
create index if not exists channel_identities_platform_user_idx
  on public.channel_identities (org_id, platform_user_id) where platform_user_id is not null;
create index if not exists channel_identities_created_by_idx on public.channel_identities (created_by);
create index if not exists channel_identities_updated_by_idx on public.channel_identities (updated_by);
create index if not exists channel_identities_device_idx on public.channel_identities (device_id);

-- 3. Ad touches (insert-only): every ad that brought a person; ad_id null = direct message.
create table if not exists public.ad_touches (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  contact_id         uuid,
  identity_id        uuid,
  channel            text not null check (channel in ('whatsapp', 'messenger', 'instagram', 'form', 'other')),
  ad_id              text,
  click_id           text,
  headline           text check (headline is null or char_length(headline) <= 300),
  source_url         text check (source_url is null or char_length(source_url) <= 1000),
  source_type        text,
  touched_at         timestamptz not null,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  server_received_at timestamptz not null default now(),
  constraint ad_touches_id_org_key unique (id, org_id),
  constraint ad_touches_contact_fk foreign key (contact_id, org_id) references public.contacts (id, org_id),
  constraint ad_touches_identity_fk foreign key (identity_id, org_id) references public.channel_identities (id, org_id)
);
create index if not exists ad_touches_contact_idx on public.ad_touches (contact_id, org_id);
create index if not exists ad_touches_identity_idx on public.ad_touches (identity_id, org_id);
create index if not exists ad_touches_org_ad_idx on public.ad_touches (org_id, ad_id) where ad_id is not null;
create index if not exists ad_touches_created_by_idx on public.ad_touches (created_by);
create index if not exists ad_touches_updated_by_idx on public.ad_touches (updated_by);
create index if not exists ad_touches_device_idx on public.ad_touches (device_id);

alter table public.contacts drop constraint if exists contacts_first_touch_fk;
alter table public.contacts
  add constraint contacts_first_touch_fk foreign key (first_touch_id, org_id) references public.ad_touches (id, org_id);
create index if not exists contacts_first_touch_idx on public.contacts (first_touch_id, org_id) where first_touch_id is not null;

-- 4. Conversations: one per identity.
create table if not exists public.conversations (
  id                    uuid primary key,
  org_id                uuid not null references public.organizations (id),
  identity_id           uuid not null,
  contact_id            uuid,
  connection_id         uuid,
  last_message_at       timestamptz,
  last_message_preview  text check (last_message_preview is null or char_length(last_message_preview) <= 120),
  last_direction        text check (last_direction is null or last_direction in ('in', 'out')),
  waiting_since         timestamptz,
  window_ends_at        timestamptz,
  free_ends_at          timestamptz,
  unread_count          integer not null default 0 check (unread_count >= 0),
  first_touch_id        uuid,
  pending_phone         text,
  pending_phone_answer  text check (pending_phone_answer is null or pending_phone_answer in ('yes', 'no')),
  needs_person          boolean not null default false,
  message_count         integer not null default 0,
  rating                text check (rating is null or rating in ('hot', 'warm', 'cold')),
  rating_source         text check (rating_source is null or rating_source in ('automatic', 'ai', 'manual')),
  rating_at             timestamptz,
  is_recent             boolean not null default true,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  created_by            uuid references public.members (id),
  updated_by            uuid references public.members (id),
  device_id             uuid references public.devices (id),
  deleted_at            timestamptz,
  server_received_at    timestamptz not null default now(),
  field_times           jsonb not null default '{}'::jsonb,
  constraint conversations_id_org_key unique (id, org_id),
  constraint conversations_identity_fk foreign key (identity_id, org_id) references public.channel_identities (id, org_id),
  constraint conversations_contact_fk foreign key (contact_id, org_id) references public.contacts (id, org_id),
  constraint conversations_connection_fk foreign key (connection_id, org_id) references public.channel_connections (id, org_id),
  constraint conversations_touch_fk foreign key (first_touch_id, org_id) references public.ad_touches (id, org_id)
);
create unique index if not exists conversations_identity_key on public.conversations (identity_id) where deleted_at is null;
create index if not exists conversations_org_last_idx on public.conversations (org_id, last_message_at desc);
create index if not exists conversations_waiting_idx on public.conversations (org_id, waiting_since) where waiting_since is not null;
create index if not exists conversations_contact_idx on public.conversations (contact_id, org_id);
create index if not exists conversations_connection_idx on public.conversations (connection_id, org_id);
create index if not exists conversations_touch_idx on public.conversations (first_touch_id, org_id);
create index if not exists conversations_created_by_idx on public.conversations (created_by);
create index if not exists conversations_updated_by_idx on public.conversations (updated_by);
create index if not exists conversations_device_idx on public.conversations (device_id);

-- 5. Messages. State columns, not rows; the state only moves forward (wa_ingest and wa-send).
create table if not exists public.messages (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  conversation_id    uuid not null,
  direction          text not null check (direction in ('in', 'out')),
  kind               text not null default 'text'
                     check (kind in ('text', 'image', 'audio', 'video', 'document', 'button', 'other')),
  body               text check (body is null or char_length(body) <= 4096),
  media_id           text,
  media_mime         text,
  provider_id        text,
  sent_via           text not null default 'api' check (sent_via in ('api', 'manual')),
  state              text not null default 'queued'
                     check (state in ('received', 'queued', 'sent', 'delivered', 'read', 'failed', 'manual_pending', 'manual_sent')),
  sent_at            timestamptz,
  delivered_at       timestamptz,
  read_at            timestamptz,
  failed_at          timestamptz,
  failure_code       text,
  pricing_type       text,
  sender_member_id   uuid references public.members (id),
  occurred_at        timestamptz not null,
  is_recent          boolean not null default true,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint messages_id_org_key unique (id, org_id),
  constraint messages_conversation_fk foreign key (conversation_id, org_id) references public.conversations (id, org_id)
);
create unique index if not exists messages_provider_key on public.messages (org_id, provider_id) where provider_id is not null;
create index if not exists messages_conversation_idx on public.messages (conversation_id, occurred_at);
create index if not exists messages_conversation_fk_idx on public.messages (conversation_id, org_id);
create index if not exists messages_recent_old_idx on public.messages (occurred_at) where is_recent;
create index if not exists messages_sender_idx on public.messages (sender_member_id);
create index if not exists messages_created_by_idx on public.messages (created_by);
create index if not exists messages_updated_by_idx on public.messages (updated_by);
create index if not exists messages_device_idx on public.messages (device_id);

-- 6. Journeys (opportunities): one need of one person.
create table if not exists public.opportunities (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  contact_id         uuid not null,
  subject_kind       text not null default 'free' check (subject_kind in ('department', 'item', 'free')),
  subject_id         uuid,
  subject_text       text check (subject_text is null or char_length(subject_text) <= 120),
  stage              text not null default 'lead'
                     check (stage in ('lead', 'booked', 'attended', 'plan', 'completed', 'returned', 'lost')),
  lost_reason        text check (lost_reason is null or char_length(lost_reason) <= 200),
  touch_id           uuid,
  opened_at          timestamptz not null,
  stage_at           timestamptz not null,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint opportunities_id_org_key unique (id, org_id),
  constraint opportunities_contact_fk foreign key (contact_id, org_id) references public.contacts (id, org_id),
  constraint opportunities_touch_fk foreign key (touch_id, org_id) references public.ad_touches (id, org_id)
);
create index if not exists opportunities_contact_idx on public.opportunities (contact_id, org_id);
create index if not exists opportunities_touch_idx on public.opportunities (touch_id, org_id);
create index if not exists opportunities_org_stage_idx on public.opportunities (org_id, stage) where deleted_at is null;
create index if not exists opportunities_created_by_idx on public.opportunities (created_by);
create index if not exists opportunities_updated_by_idx on public.opportunities (updated_by);
create index if not exists opportunities_device_idx on public.opportunities (device_id);

-- 7. Tags: the catalogue, the active tags on people (deleted when removed), and the history.
create table if not exists public.tags (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  key                text not null check (key ~ '^[a-z0-9_]{2,60}$'),
  name_en            text not null check (char_length(btrim(name_en)) between 1 and 60),
  name_ar            text check (name_ar is null or char_length(btrim(name_ar)) between 1 and 60),
  description_en     text check (description_en is null or char_length(description_en) <= 300),
  description_ar     text check (description_ar is null or char_length(description_ar) <= 300),
  color_index        smallint not null default 0 check (color_index between 0 and 7),
  department_id      uuid,
  sub_specialty      text check (sub_specialty is null or char_length(sub_specialty) <= 60),
  kind               text not null default 'normal' check (kind in ('normal', 'system', 'temporary', 'stage', 'computed')),
  default_days       integer check (default_days is null or default_days between 1 and 3650),
  stage              text check (stage is null or stage in ('lead')),
  rule_key           text,
  owner              text not null default 'clinic' check (owner in ('synapse', 'clinic', 'system')),
  sort               smallint not null default 0,
  archived_at        timestamptz,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint tags_id_org_key unique (id, org_id),
  constraint tags_department_fk foreign key (department_id, org_id) references public.departments (id, org_id),
  constraint tags_temporary_days check (kind <> 'temporary' or default_days is not null),
  constraint tags_stage_shape check (kind <> 'stage' or stage is not null),
  constraint tags_computed_rule check (kind <> 'computed' or rule_key is not null)
);
create unique index if not exists tags_org_key on public.tags (org_id, key) where deleted_at is null;
create index if not exists tags_department_idx on public.tags (department_id, org_id);
create index if not exists tags_created_by_idx on public.tags (created_by);
create index if not exists tags_updated_by_idx on public.tags (updated_by);
create index if not exists tags_device_idx on public.tags (device_id);

create table if not exists public.contact_tags (
  id                 uuid primary key,  -- _uuid_v5(org || 'contact_tag|' || contact || '|' || tag)
  org_id             uuid not null references public.organizations (id),
  contact_id         uuid not null,
  tag_id             uuid not null,
  added_by_kind      text not null default 'member' check (added_by_kind in ('member', 'synapse', 'function')),
  added_by           text,
  added_at           timestamptz not null,
  expires_at         timestamptz,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  server_received_at timestamptz not null default now(),
  constraint contact_tags_one unique (org_id, contact_id, tag_id),
  constraint contact_tags_contact_fk foreign key (contact_id, org_id) references public.contacts (id, org_id),
  constraint contact_tags_tag_fk foreign key (tag_id, org_id) references public.tags (id, org_id)
);
create index if not exists contact_tags_tag_idx on public.contact_tags (org_id, tag_id, contact_id);
create index if not exists contact_tags_contact_fk_idx on public.contact_tags (contact_id, org_id);
create index if not exists contact_tags_tag_fk_idx on public.contact_tags (tag_id, org_id);
create index if not exists contact_tags_expires_idx on public.contact_tags (expires_at) where expires_at is not null;
create index if not exists contact_tags_created_by_idx on public.contact_tags (created_by);
create index if not exists contact_tags_updated_by_idx on public.contact_tags (updated_by);
create index if not exists contact_tags_device_idx on public.contact_tags (device_id);

create table if not exists public.tag_history (
  id          bigint generated always as identity primary key,
  org_id      uuid not null references public.organizations (id),
  contact_id  uuid not null,
  tag_id      uuid not null,
  action      text not null check (action in ('added', 'removed', 'ended')),
  by_kind     text not null check (by_kind in ('member', 'synapse', 'function', 'system')),
  by_ref      text,
  at          timestamptz not null default now()
);
create index if not exists tag_history_contact_idx on public.tag_history (org_id, contact_id, at);
create index if not exists tag_history_at_idx on public.tag_history (at);
alter table public.tag_history enable row level security;

create table if not exists public.tag_history_monthly (
  org_id   uuid not null references public.organizations (id),
  tag_id   uuid not null,
  month    date not null,
  added    integer not null default 0,
  removed  integer not null default 0,
  ended    integer not null default 0,
  primary key (org_id, tag_id, month)
);
alter table public.tag_history_monthly enable row level security;

-- 8. Temperature thresholds (one row per clinic; the id is _uuid_v5(org || 'engagement_settings')).
create table if not exists public.engagement_settings (
  id                     uuid primary key,
  org_id                 uuid not null unique references public.organizations (id),
  hot_reply_minutes      integer not null default 30 check (hot_reply_minutes between 1 and 1440),
  hot_within_days        integer not null default 2 check (hot_within_days between 1 and 30),
  reads_no_reply_after   integer not null default 3 check (reads_no_reply_after between 1 and 20),
  does_not_read_after    integer not null default 3 check (does_not_read_after between 1 and 20),
  cold_after_days        integer not null default 14 check (cold_after_days between 1 and 365),
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now(),
  created_by             uuid references public.members (id),
  updated_by             uuid references public.members (id),
  device_id              uuid references public.devices (id),
  deleted_at             timestamptz,
  server_received_at     timestamptz not null default now(),
  field_times            jsonb not null default '{}'::jsonb
);
create index if not exists engagement_settings_created_by_idx on public.engagement_settings (created_by);
create index if not exists engagement_settings_updated_by_idx on public.engagement_settings (updated_by);
create index if not exists engagement_settings_device_idx on public.engagement_settings (device_id);

-- 9. Remote switches and the lowest app version (org_id null = every clinic; a clinic row wins).
create table if not exists public.app_config (
  id                 uuid primary key default gen_random_uuid(),
  org_id             uuid references public.organizations (id),
  switches           jsonb not null default '{}'::jsonb check (jsonb_typeof(switches) = 'object'),
  min_version        text check (min_version is null or min_version ~ '^[0-9]+\.[0-9]+\.[0-9]+$'),
  message_en         text check (message_en is null or char_length(message_en) <= 300),
  message_ar         text check (message_ar is null or char_length(message_ar) <= 300),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  server_received_at timestamptz not null default now()
);
create unique index if not exists app_config_org_key on public.app_config (coalesce(org_id, '00000000-0000-0000-0000-000000000000'::uuid));
insert into public.app_config (org_id) values (null) on conflict do nothing;

-- 10. Raw notices from Meta, 7 days (server only).
create table if not exists public.wa_raw_events (
  id           bigint generated always as identity primary key,
  connection_id uuid,
  received_at  timestamptz not null default now(),
  body         jsonb,
  result       text not null check (result in ('stored', 'duplicate', 'dropped', 'error')),
  detail       text
);
create index if not exists wa_raw_events_received_idx on public.wa_raw_events (received_at);
alter table public.wa_raw_events enable row level security;

-- 11. Stamps, RLS, publication for the synced tables.
do $do$
declare
  t text;
begin
  foreach t in array array['channel_connections', 'channel_identities', 'ad_touches', 'conversations', 'messages',
                           'opportunities', 'tags', 'contact_tags', 'engagement_settings'] loop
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
end
$do$;

drop trigger if exists app_config_stamp on public.app_config;
create trigger app_config_stamp before insert or update on public.app_config
  for each row execute function public.stamp_server_received_at();
alter table public.app_config enable row level security;
drop policy if exists app_config_select on public.app_config;
create policy app_config_select on public.app_config for select to authenticated
  using (org_id is null or org_id in (select public.my_org_ids()));
do $do$
begin
  if not exists (select 1 from pg_publication_tables
                 where pubname = 'powersync' and schemaname = 'public' and tablename = 'app_config') then
    alter publication powersync add table public.app_config;
  end if;
end
$do$;

-- 12. Every clinic gets its engagement settings row.
insert into public.engagement_settings (id, org_id)
select public._uuid_v5(o.id::text || 'engagement_settings'), o.id from public.organizations o
on conflict (org_id) do nothing;

-- 13. The old patient flags become tags (same ids). The built-in "check phone" flag becomes a system tag.
--     Safe to run again: copy_flags_to_tags() is called once more when the screens switch (specs/016 T037).
create or replace function public.copy_flags_to_tags()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.tags (id, org_id, key, name_en, name_ar, color_index, kind, owner, sort, archived_at,
                           created_at, updated_at, created_by, updated_by, deleted_at)
  select f.id, f.org_id,
         left('flag_' || regexp_replace(lower(coalesce(f.name_i18n ->> 'en', f.name)), '[^a-z0-9]+', '_', 'g'), 50)
           || '_' || left(replace(f.id::text, '-', ''), 6),
         coalesce(nullif(f.name_i18n ->> 'en', ''), f.name),
         coalesce(nullif(f.name_i18n ->> 'ar', ''), case when f.name ~ '[؀-ۿ]' then f.name end),
         f.color_index, 'normal', 'clinic', f.sort,
         case when f.is_active then null else f.updated_at end,
         f.created_at, f.updated_at, f.created_by, f.updated_by, f.deleted_at
  from public.patient_flags f
  on conflict (id) do nothing;

  insert into public.contact_tags (id, org_id, contact_id, tag_id, added_by_kind, added_by, added_at,
                                   created_at, updated_at, created_by, updated_by)
  select public._uuid_v5(cf.org_id::text || 'contact_tag|' || cf.contact_id || '|' || cf.flag_id),
         cf.org_id, cf.contact_id, cf.flag_id, 'member', cf.created_by::text, cf.created_at,
         cf.created_at, cf.updated_at, cf.created_by, cf.updated_by
  from public.contact_flags cf
  join public.contacts c on c.id = cf.contact_id and c.org_id = cf.org_id and c.lifecycle <> 'merged'
  where cf.deleted_at is null
  on conflict (org_id, contact_id, tag_id) do nothing;
end;
$$;
revoke all on function public.copy_flags_to_tags() from public, anon, authenticated;
select public.copy_flags_to_tags();
