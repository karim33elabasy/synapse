-- specs/028 US2 + US3 + US5: team tools of the Inbox (assign, notes, saved replies, media out), the AI agent
-- (settings, knowledge base with pgvector, job queue, tools that book through the real booking rules) and metering
-- (one row per model call, a month row per clinic, quotas set by BondX).
-- Additive only: new columns, tables and functions; replaced knowledge chunks are marked stale, never removed.
-- appointments.source gains messenger/instagram in 20270531019900_meta_platform_destructive.sql (not applied here);
-- until then an AI booking from Messenger/Instagram is stored with source 'website' and the channel in the desk task.

create extension if not exists vector with schema extensions;

-- ---------------------------------------------------------------------------------------------------------------
-- 1. Inbox columns
-- ---------------------------------------------------------------------------------------------------------------
alter table public.conversations
  add column if not exists assignee_member_id uuid,
  add column if not exists assigned_at        timestamptz,
  add column if not exists ai_state           text not null default 'auto',
  add column if not exists ai_paused_until    timestamptz,
  add column if not exists ai_handover_reason text,
  add column if not exists ai_followups       integer not null default 0,
  add column if not exists ai_last_reply_at   timestamptz;
alter table public.messages add column if not exists by_ai boolean not null default false;

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'conversations_ai_state_check') then
    alter table public.conversations add constraint conversations_ai_state_check
      check (ai_state in ('auto', 'paused', 'handover'));
    alter table public.conversations add constraint conversations_ai_reason_len
      check (ai_handover_reason is null or char_length(ai_handover_reason) <= 60);
  end if;
end $$;
create index if not exists conversations_assignee on public.conversations (org_id, assignee_member_id)
  where assignee_member_id is not null;

-- ---------------------------------------------------------------------------------------------------------------
-- 2. Notes and saved replies (synced)
-- ---------------------------------------------------------------------------------------------------------------
create table if not exists public.conversation_notes (
  id              uuid primary key default gen_random_uuid(),
  org_id          uuid not null references public.organizations (id) on delete cascade,
  conversation_id uuid not null references public.conversations (id) on delete cascade,
  member_id       uuid,
  body            text not null check (char_length(btrim(body)) between 1 and 2000),
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  deleted_at      timestamptz,
  server_received_at timestamptz not null default now()
);
create index if not exists conversation_notes_conv on public.conversation_notes (conversation_id, created_at);

create table if not exists public.quick_replies (
  id         uuid primary key default gen_random_uuid(),
  org_id     uuid not null references public.organizations (id) on delete cascade,
  shortcut   text not null check (shortcut ~ '^[^\s/]{1,30}$'),
  title      text not null check (char_length(btrim(title)) between 1 and 80),
  body       text not null check (char_length(btrim(body)) between 1 and 2000),
  sort       integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by uuid,
  deleted_at timestamptz,
  server_received_at timestamptz not null default now()
);
create unique index if not exists quick_replies_shortcut on public.quick_replies (org_id, lower(shortcut))
  where deleted_at is null;

-- ---------------------------------------------------------------------------------------------------------------
-- 3. AI agent: settings (synced), knowledge base, jobs, metering
-- ---------------------------------------------------------------------------------------------------------------
create table if not exists public.ai_agent_settings (
  id                 uuid primary key default gen_random_uuid(),
  org_id             uuid not null unique references public.organizations (id) on delete cascade,
  enabled            boolean not null default false,
  agent_name         text not null default 'Assistant' check (char_length(btrim(agent_name)) between 1 and 40),
  timezone           text check (timezone is null or char_length(timezone) <= 60),
  reply_mode         text not null default 'always' check (reply_mode in ('always', 'schedule', 'outside_hours')),
  -- {"0": [["09:00","17:00"]], ...}: weekday 0 = Sunday; the clinic's working hours.
  reply_schedule     jsonb not null default '{}'::jsonb check (jsonb_typeof(reply_schedule) = 'object'
                                                              and octet_length(reply_schedule::text) <= 2000),
  followup_enabled   boolean not null default false,
  followup_delay_min integer not null default 180 check (followup_delay_min between 15 and 1380),
  followup_max       integer not null default 1 check (followup_max between 1 and 3),
  followup_template_id uuid,
  pause_minutes      integer not null default 60 check (pause_minutes between 5 and 1440),
  auto_pause         boolean not null default true,
  ch_whatsapp        boolean not null default true,
  ch_messenger       boolean not null default true,
  ch_instagram       boolean not null default true,
  comments_reply     boolean not null default false,
  comments_dm        boolean not null default false,
  comments_hide      boolean not null default true,
  hide_categories    text[] not null default '{spam,abuse}'
                     check (hide_categories <@ array['spam', 'abuse', 'links', 'phone_numbers', 'competitors']),
  booking_mode       text not null default 'needs_confirmation'
                     check (booking_mode in ('off', 'needs_confirmation', 'auto_confirm')),
  share_prices       boolean not null default false,
  share_doctors      boolean not null default true,
  share_schedules    boolean not null default true,
  tone               text not null default 'friendly' check (tone in ('friendly', 'formal', 'brief')),
  dialect            text not null default 'auto' check (dialect in ('auto', 'egyptian', 'gulf', 'msa', 'english')),
  handover_keywords  text[] not null default '{}' check (cardinality(handover_keywords) <= 30),
  handover_after_unknown integer not null default 2 check (handover_after_unknown between 1 and 5),
  emergency_phone    text check (emergency_phone is null or emergency_phone ~ '^\+?[0-9 ]{5,20}$'),
  instructions       text check (instructions is null or char_length(instructions) <= 2000),
  greeting           text check (greeting is null or char_length(greeting) <= 300),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  updated_by         uuid,
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now()
);

create table if not exists public.ai_kb_documents (
  id          uuid primary key default gen_random_uuid(),
  org_id      uuid not null references public.organizations (id) on delete cascade,
  kind        text not null check (kind in ('note', 'faq', 'file')),
  title       text not null check (char_length(btrim(title)) between 1 and 120),
  body        text check (body is null or char_length(body) <= 20000),
  file_name   text check (file_name is null or char_length(file_name) <= 200),
  mime        text check (mime is null or char_length(mime) <= 100),
  bytes       integer,
  r2_key      text,
  status      text not null default 'pending' check (status in ('pending', 'ready', 'failed')),
  error       text check (error is null or char_length(error) <= 120),
  chunk_count integer not null default 0,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  updated_by  uuid,
  deleted_at  timestamptz,
  server_received_at timestamptz not null default now()
);
create index if not exists ai_kb_documents_org on public.ai_kb_documents (org_id) where deleted_at is null;

create table if not exists public.ai_kb_chunks (
  id          bigint generated always as identity primary key,
  org_id      uuid not null references public.organizations (id) on delete cascade,
  document_id uuid not null references public.ai_kb_documents (id) on delete cascade,
  seq         integer not null,
  content     text not null check (char_length(content) <= 2000),
  embedding   extensions.vector(768) not null,
  stale       boolean not null default false
);
create index if not exists ai_kb_chunks_org on public.ai_kb_chunks (org_id, document_id);
create index if not exists ai_kb_chunks_vec on public.ai_kb_chunks using hnsw (embedding extensions.vector_cosine_ops);

create table if not exists public.ai_agent_jobs (
  id              uuid primary key default gen_random_uuid(),
  org_id          uuid not null references public.organizations (id) on delete cascade,
  kind            text not null check (kind in ('reply', 'followup', 'comments', 'kb')),
  conversation_id uuid,
  document_id     uuid,
  state           text not null default 'queued' check (state in ('queued', 'running', 'done', 'dead')),
  run_after       timestamptz not null default now(),
  attempts        integer not null default 0,
  last_error      text,
  locked_at       timestamptz,
  created_at      timestamptz not null default now()
);
create unique index if not exists ai_agent_jobs_conv on public.ai_agent_jobs (conversation_id, kind)
  where state = 'queued' and conversation_id is not null;
create unique index if not exists ai_agent_jobs_comments on public.ai_agent_jobs (org_id)
  where state = 'queued' and kind = 'comments';
create unique index if not exists ai_agent_jobs_doc on public.ai_agent_jobs (document_id)
  where state = 'queued' and kind = 'kb';
create index if not exists ai_agent_jobs_due on public.ai_agent_jobs (run_after) where state in ('queued', 'running');

create table if not exists public.ai_agent_runs (
  id              bigint generated always as identity primary key,
  org_id          uuid not null references public.organizations (id) on delete cascade,
  at              timestamptz not null default now(),
  kind            text not null check (kind in ('message', 'followup', 'comment', 'test', 'embed', 'kb_extract')),
  channel         text,
  conversation_id uuid,
  comment_id      uuid,
  document_id     uuid,
  model           text not null,
  calls           integer not null default 1,
  tokens_in       integer not null default 0,
  tokens_out      integer not null default 0,
  tokens_cached   integer not null default 0,
  tokens_thinking integer not null default 0,
  cost_usd_micro  bigint not null default 0,
  billable        boolean not null default false,
  units           integer not null default 0,
  outcome         text not null default 'ok' check (char_length(outcome) <= 40),
  latency_ms      integer
);
create index if not exists ai_agent_runs_org on public.ai_agent_runs (org_id, at desc);
create index if not exists ai_agent_runs_conv on public.ai_agent_runs (conversation_id) where conversation_id is not null;

create table if not exists public.ai_agent_usage (
  id             uuid primary key default gen_random_uuid(),
  org_id         uuid not null references public.organizations (id) on delete cascade,
  period         date not null,
  messages       integer not null default 0,
  comments       integer not null default 0,
  tests          integer not null default 0,
  tokens_in      bigint not null default 0,
  tokens_out     bigint not null default 0,
  tokens_cached  bigint not null default 0,
  cost_usd_micro bigint not null default 0,
  warned_at      timestamptz,
  stopped_at     timestamptz,
  updated_at     timestamptz not null default now(),
  server_received_at timestamptz not null default now(),
  unique (org_id, period)
);

create table if not exists public.ai_agent_quotas (
  id         uuid primary key default gen_random_uuid(),
  org_id     uuid not null unique references public.organizations (id) on delete cascade,
  messages   integer check (messages is null or messages >= 0),
  comments   integer check (comments is null or comments >= 0),
  warn_pct   integer not null default 80 check (warn_pct between 1 and 100),
  hard_stop  boolean not null default true,
  note       text check (note is null or char_length(note) <= 300),
  set_by     uuid,
  updated_at timestamptz not null default now(),
  server_received_at timestamptz not null default now()
);

-- Stamps, RLS, publication. Server-only tables get RLS and no policy.
do $do$
declare
  t text;
begin
  foreach t in array array['conversation_notes', 'quick_replies', 'ai_agent_settings', 'ai_kb_documents',
                           'ai_agent_usage', 'ai_agent_quotas'] loop
    execute format('create or replace trigger %I before insert or update on public.%I
                    for each row execute function public.stamp_server_received_at()', t || '_stamp', t);
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from public, anon, authenticated', t);
    if exists (select 1 from pg_policies where schemaname = 'public' and tablename = t and policyname = t || '_select') then
      null;
    elsif t = 'conversation_notes' then
      execute format('create policy %I on public.%I for select to authenticated using
        (org_id in (select public.my_org_ids()) and public.has_permission(org_id, ''inbox.view''))', t || '_select', t);
    else
      execute format('create policy %I on public.%I for select to authenticated using
        (org_id in (select public.my_org_ids()))', t || '_select', t);
    end if;
    if exists (select 1 from pg_publication where pubname = 'powersync')
       and not exists (select 1 from pg_publication_tables where pubname = 'powersync' and schemaname = 'public'
                       and tablename = t) then
      execute format('alter publication powersync add table public.%I', t);
    end if;
  end loop;
  foreach t in array array['ai_kb_chunks', 'ai_agent_jobs', 'ai_agent_runs'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from public, anon, authenticated', t);
  end loop;
end $do$;
grant select on public.conversation_notes, public.quick_replies, public.ai_agent_settings, public.ai_kb_documents,
  public.ai_agent_quotas to authenticated;
-- The clinic sees its counts, never our cost.
grant select (id, org_id, period, messages, comments, tests, warned_at, stopped_at, updated_at, server_received_at)
  on public.ai_agent_usage to authenticated;

-- ---------------------------------------------------------------------------------------------------------------
-- 4. Inbox functions (the member's own session)
-- ---------------------------------------------------------------------------------------------------------------
create or replace function public._inbox_member(p_org uuid, p_permission text)
returns uuid
language plpgsql
stable
security definer
set search_path to ''
as $$
declare
  v uuid := public.my_member_id(p_org);
begin
  if p_org is null or v is null or not public.has_permission(p_org, p_permission) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  return v;
end;
$$;

create or replace function public.inbox_assign(p_conversation uuid, p_member uuid)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_org uuid := (select org_id from public.conversations where id = p_conversation);
begin
  perform public._inbox_member(v_org, 'inbox.reply');
  if p_member is not null and not exists (select 1 from public.members m where m.id = p_member and m.org_id = v_org
                                           and m.is_active and not m.is_system) then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  update public.conversations set assignee_member_id = p_member, assigned_at = case when p_member is null then null else now() end,
         updated_at = now() where id = p_conversation;
end;
$$;

create or replace function public.inbox_note_add(p_id uuid, p_conversation uuid, p_body text)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_org uuid := (select org_id from public.conversations where id = p_conversation);
  v_member uuid := public._inbox_member(v_org, 'inbox.reply');
begin
  insert into public.conversation_notes (id, org_id, conversation_id, member_id, body)
  values (coalesce(p_id, gen_random_uuid()), v_org, p_conversation, v_member, btrim(p_body))
  on conflict (id) do nothing;
end;
$$;

create or replace function public.inbox_note_delete(p_id uuid)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  n public.conversation_notes;
  v_member uuid;
begin
  select * into n from public.conversation_notes where id = p_id;
  v_member := public._inbox_member(n.org_id, 'inbox.reply');
  if n.member_id is distinct from v_member and not public.has_permission(n.org_id, 'settings.clinic') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  update public.conversation_notes set deleted_at = now(), updated_at = now() where id = p_id;
end;
$$;

create or replace function public.quick_reply_save(p_id uuid, p_org uuid, p_shortcut text, p_title text, p_body text, p_sort integer)
returns uuid
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_member uuid := public._inbox_member(p_org, 'settings.clinic');
  v_id uuid := coalesce(p_id, gen_random_uuid());
begin
  if (select count(*) from public.quick_replies q where q.org_id = p_org and q.deleted_at is null and q.id <> v_id) >= 200 then
    raise exception 'limit_reached' using errcode = 'P0001';
  end if;
  insert into public.quick_replies (id, org_id, shortcut, title, body, sort, updated_by)
  values (v_id, p_org, btrim(p_shortcut), btrim(p_title), btrim(p_body), coalesce(p_sort, 0), v_member)
  on conflict (id) do update set shortcut = excluded.shortcut, title = excluded.title, body = excluded.body,
    sort = excluded.sort, updated_by = excluded.updated_by, updated_at = now(), deleted_at = null
  where public.quick_replies.org_id = p_org;
  return v_id;
exception
  when unique_violation then raise exception 'shortcut_taken' using errcode = 'P0001';
  when check_violation then raise exception 'invalid_input' using errcode = 'P0001';
end;
$$;

create or replace function public.quick_reply_delete(p_id uuid)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_org uuid := (select org_id from public.quick_replies where id = p_id);
begin
  perform public._inbox_member(v_org, 'settings.clinic');
  update public.quick_replies set deleted_at = now(), updated_at = now() where id = p_id;
end;
$$;

-- Take over (the AI stops in this conversation until it is given back) / Give back.
create or replace function public.inbox_ai_set(p_conversation uuid, p_action text)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_org uuid := (select org_id from public.conversations where id = p_conversation);
begin
  perform public._inbox_member(v_org, 'inbox.reply');
  if p_action = 'take_over' then
    update public.conversations set ai_state = 'paused', ai_paused_until = null, ai_handover_reason = 'staff',
           updated_at = now() where id = p_conversation;
  elsif p_action = 'give_back' then
    update public.conversations set ai_state = 'auto', ai_paused_until = null, ai_handover_reason = null,
           ai_followups = 0, updated_at = now() where id = p_conversation;
  else
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
end;
$$;

-- An outbound attachment of a member (meta-send uploads it to Meta, then wa_outbound_result closes it).
create or replace function public.inbox_media_begin(p_member uuid, p_conversation uuid, p_id uuid, p_kind text,
                                                    p_mime text, p_caption text)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
declare
  cv public.conversations;
  i public.channel_identities;
  c public.contacts;
  cn public.channel_connections;
begin
  select * into cv from public.conversations where id = p_conversation;
  if cv.id is null or not exists (select 1 from public.members m where m.id = p_member and m.org_id = cv.org_id and m.is_active)
     or p_kind not in ('image', 'audio', 'video', 'document') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  select * into i from public.channel_identities where id = cv.identity_id;
  select * into c from public.contacts where id = cv.contact_id;
  select * into cn from public.channel_connections where id = cv.connection_id;
  if c.do_not_message or i.permission = 'withdrawn' then
    raise exception 'do_not_message' using errcode = 'P0001';
  end if;
  if cv.window_ends_at is null or cv.window_ends_at < now() then
    raise exception 'window_closed' using errcode = 'P0001';
  end if;
  insert into public.messages (id, org_id, conversation_id, direction, kind, body, media_mime, sent_via, state,
                               sender_member_id, occurred_at, created_by, updated_by)
  values (p_id, cv.org_id, cv.id, 'out', p_kind, nullif(left(btrim(coalesce(p_caption, '')), 1024), ''), left(p_mime, 100),
          'api', 'queued', p_member, now(), p_member, p_member)
  on conflict (id) do nothing;
  return jsonb_build_object('to', case when i.address like '+%' then regexp_replace(i.address, '\D', '', 'g') end,
    'recipient', case when i.address like '+%' then null else i.address end, 'org_id', cv.org_id,
    'connection_id', cv.connection_id, 'channel', cn.channel, 'state', (select state from public.messages where id = p_id));
end;
$$;

create or replace function public.inbox_media_sent(p_id uuid, p_media text)
returns void
language sql
security definer
set search_path to ''
as $$
  update public.messages set media_id = left(p_media, 500) where id = p_id and direction = 'out';
$$;

-- ---------------------------------------------------------------------------------------------------------------
-- 5. One person: the wrapper every new path of this spec uses around core's Person API (specs/031 person_touch).
--    p: { conversation_id, channel, phone, name }. Returns the contact id.
-- ---------------------------------------------------------------------------------------------------------------
create or replace function public.meta_person(p_org uuid, p jsonb)
returns uuid
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_phone text := public.phone_e164(left(p ->> 'phone', 40),
                    coalesce(nullif((select o.settings ->> 'country' from public.organizations o where o.id = p_org), ''), 'EG'));
  v_name text := nullif(regexp_replace(btrim(coalesce(p ->> 'name', '')), '\s+', ' ', 'g'), '');
  v_channel text := coalesce(nullif(p ->> 'channel', ''), 'whatsapp');
  cv public.conversations;
  i public.channel_identities;
  c public.contacts;
  r jsonb;
  v_match uuid;
  v_count int;
begin
  if v_name is not null and (char_length(v_name) not between 2 and 80 or v_name ~ '[<>]') then
    v_name := null;
  end if;
  if nullif(p ->> 'conversation_id', '') is null then
    r := public.person_touch(p_org, jsonb_strip_nulls(jsonb_build_object('channel', v_channel, 'phone', v_phone, 'name', v_name)));
    return (r ->> 'person_id')::uuid;
  end if;

  select * into cv from public.conversations where id = (p ->> 'conversation_id')::uuid and org_id = p_org;
  if cv.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  select * into i from public.channel_identities where id = cv.identity_id;
  -- One person for everyone (specs/031 Person API): the chat's identity, then the phone + name rule.
  r := public.person_touch(p_org, jsonb_strip_nulls(jsonb_build_object(
         'channel', i.channel, 'platform_user_id', i.address, 'identity_channel', i.channel,
         'name', coalesce(v_name, i.profile_name), 'phone', v_phone,
         'idempotency_key', 'ai:' || cv.id::text || ':' || coalesce(v_phone, '') || ':' || coalesce(v_name, ''),
         'event', jsonb_build_object('key', 'person_touched', 'data', jsonb_build_object('by', 'ai_agent')))));
  if cv.contact_id is null then
    cv.contact_id := (r ->> 'person_id')::uuid;
    update public.channel_identities set contact_id = cv.contact_id, updated_at = now() where id = i.id and contact_id is null;
    update public.conversations set contact_id = cv.contact_id, needs_person = false, updated_at = now() where id = cv.id;
  end if;
  select * into c from public.contacts where id = cv.contact_id;
  -- A lead keeps the name it gave in the chat; a patient's name is never changed from a chat.
  if v_name is not null and c.lifecycle = 'lead' then
    update public.contacts set full_name = v_name, updated_at = now() where id = c.id and full_name is distinct from v_name;
  end if;
  if v_phone is not null then
    if i.channel = 'whatsapp' and i.address not like '+%' then
      perform public._wa_link_phone(i.id, v_phone);
    else
      select count(*), min(x.id::text)::uuid into v_count, v_match from public.contacts x
       where x.org_id = p_org and x.deleted_at is null and x.merged_into_id is null and x.lifecycle not in ('merged', 'lead')
         and (x.phone_e164 = v_phone or x.phone2 = v_phone) and public.person_same_name(c.full_name, x.full_name);
      if v_count = 1 and c.lifecycle = 'lead' and v_match <> c.id then
        -- The lead of the chat is this patient (same phone, a name that can be the same): one person, one record.
        perform public._fold_contact(p_org, v_match, c.id, null, 'auto_wa', 'auto: the phone given in the chat matched a patient',
          '[]'::jsonb, now(), public._uuid_v5('merge' || least(v_match, c.id)::text || greatest(v_match, c.id)::text));
      elsif c.lifecycle = 'lead' and coalesce(c.phone_e164, '') = '' then
        update public.contacts set phone_e164 = v_phone, updated_at = now() where id = c.id;
      end if;
    end if;
  end if;
  return public._contact_root((select contact_id from public.conversations where id = cv.id));
end;
$$;

-- ---------------------------------------------------------------------------------------------------------------
-- 6. Platform settings of the agent, quotas, metering
-- ---------------------------------------------------------------------------------------------------------------
create or replace function public._ai_agent_cfg()
returns jsonb
language sql
stable
security definer
set search_path to ''
as $$
  select jsonb_build_object(
    'models', jsonb_build_object('reply', 'gemini-3.5-flash-lite', 'smart', 'gemini-3.5-flash', 'embed', 'gemini-embedding-001'),
    -- USD micro per 1,000,000 tokens. Placeholders until BondX confirms its provider prices.
    'prices', jsonb_build_object(
      'gemini-3.5-flash-lite', jsonb_build_object('in', 100000, 'cached', 25000, 'out', 400000),
      'gemini-3.5-flash', jsonb_build_object('in', 300000, 'cached', 75000, 'out', 2500000),
      'gemini-embedding-001', jsonb_build_object('in', 150000, 'cached', 150000, 'out', 0)),
    'quota', jsonb_build_object('messages', 1000, 'comments', 500, 'warn_pct', 80, 'hard_stop', true),
    'test_daily', 60, 'enabled', true)
  || coalesce((select p.value from public.platform_settings p where p.key = 'ai_agent'), '{}'::jsonb)
$$;

create or replace function public._ai_agent_period(p_org uuid)
returns date
language sql
stable
security definer
set search_path to ''
as $$
  select date_trunc('month', now() at time zone coalesce(nullif(o.timezone, ''), 'Africa/Cairo'))::date
    from public.organizations o where o.id = p_org
$$;

-- { period, messages: {used, limit, verdict}, comments: {...}, warn_pct }. verdict: ok | warn | stop.
create or replace function public.ai_agent_quota(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path to ''
as $$
declare
  d jsonb := public._ai_agent_cfg() -> 'quota';
  q public.ai_agent_quotas;
  u public.ai_agent_usage;
  v_period date := public._ai_agent_period(p_org);
  v_m int; v_c int; v_warn int; v_stop boolean;
begin
  select * into q from public.ai_agent_quotas where org_id = p_org;
  select * into u from public.ai_agent_usage where org_id = p_org and period = v_period;
  v_m := coalesce(q.messages, nullif(d ->> 'messages', '')::int);
  v_c := coalesce(q.comments, nullif(d ->> 'comments', '')::int);
  v_warn := coalesce(q.warn_pct, (d ->> 'warn_pct')::int, 80);
  v_stop := coalesce(q.hard_stop, (d ->> 'hard_stop')::boolean, true);
  return jsonb_build_object('period', v_period, 'warn_pct', v_warn, 'hard_stop', v_stop,
    'messages', jsonb_build_object('used', coalesce(u.messages, 0), 'limit', v_m, 'verdict',
      case when v_m is null then 'ok' when v_stop and coalesce(u.messages, 0) >= v_m then 'stop'
           when coalesce(u.messages, 0) * 100 >= v_m * v_warn then 'warn' else 'ok' end),
    'comments', jsonb_build_object('used', coalesce(u.comments, 0), 'limit', v_c, 'verdict',
      case when v_c is null then 'ok' when v_stop and coalesce(u.comments, 0) >= v_c then 'stop'
           when coalesce(u.comments, 0) * 100 >= v_c * v_warn then 'warn' else 'ok' end));
end;
$$;

-- One model call (or one answer made of several calls). p: { org_id, kind, channel, conversation_id, comment_id,
-- document_id, model, calls, tokens_in, tokens_out, tokens_cached, tokens_thinking, billable, units, outcome,
-- latency_ms }. Cost = (in - cached) * in + cached * cached + (out + thinking) * out, per 1M tokens.
create or replace function public.ai_agent_run_add(p jsonb)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_org uuid := (p ->> 'org_id')::uuid;
  v_model text := left(coalesce(p ->> 'model', 'unknown'), 80);
  pr jsonb := coalesce(public._ai_agent_cfg() -> 'prices' -> v_model, '{}'::jsonb);
  v_in bigint := greatest(coalesce((p ->> 'tokens_in')::bigint, 0), 0);
  v_out bigint := greatest(coalesce((p ->> 'tokens_out')::bigint, 0), 0);
  v_cached bigint := least(greatest(coalesce((p ->> 'tokens_cached')::bigint, 0), 0), v_in);
  v_think bigint := greatest(coalesce((p ->> 'tokens_thinking')::bigint, 0), 0);
  v_cost bigint;
  v_kind text := p ->> 'kind';
  v_bill boolean := coalesce((p ->> 'billable')::boolean, false);
  v_units int := case when v_bill then greatest(coalesce((p ->> 'units')::int, 1), 0) else 0 end;
  v_period date := public._ai_agent_period(v_org);
  q jsonb;
  v_verdict text;
begin
  v_cost := ceil(((v_in - v_cached) * coalesce((pr ->> 'in')::numeric, 0) + v_cached * coalesce((pr ->> 'cached')::numeric, 0)
                  + (v_out + v_think) * coalesce((pr ->> 'out')::numeric, 0)) / 1000000.0);
  insert into public.ai_agent_runs (org_id, kind, channel, conversation_id, comment_id, document_id, model, calls,
                                    tokens_in, tokens_out, tokens_cached, tokens_thinking, cost_usd_micro, billable,
                                    units, outcome, latency_ms)
  values (v_org, v_kind, p ->> 'channel', nullif(p ->> 'conversation_id', '')::uuid, nullif(p ->> 'comment_id', '')::uuid,
          nullif(p ->> 'document_id', '')::uuid, v_model, greatest(coalesce((p ->> 'calls')::int, 1), 0), v_in, v_out,
          v_cached, v_think, v_cost, v_bill, v_units, left(coalesce(p ->> 'outcome', 'ok'), 40),
          nullif(p ->> 'latency_ms', '')::int);
  insert into public.ai_agent_usage as u (org_id, period, messages, comments, tests, tokens_in, tokens_out, tokens_cached,
                                          cost_usd_micro)
  values (v_org, v_period, case when v_kind in ('message', 'followup') then v_units else 0 end,
          case when v_kind = 'comment' then v_units else 0 end, (v_kind = 'test')::int, v_in, v_out + v_think, v_cached, v_cost)
  on conflict (org_id, period) do update set
    messages = u.messages + excluded.messages, comments = u.comments + excluded.comments, tests = u.tests + excluded.tests,
    tokens_in = u.tokens_in + excluded.tokens_in, tokens_out = u.tokens_out + excluded.tokens_out,
    tokens_cached = u.tokens_cached + excluded.tokens_cached, cost_usd_micro = u.cost_usd_micro + excluded.cost_usd_micro,
    updated_at = now();
  if v_units > 0 then
    q := public.ai_agent_quota(v_org);
    v_verdict := q -> (case when v_kind = 'comment' then 'comments' else 'messages' end) ->> 'verdict';
    if v_verdict = 'stop' then
      update public.ai_agent_usage set stopped_at = now() where org_id = v_org and period = v_period and stopped_at is null;
      if found then perform public.channel_error_add(v_org, null, 'ai', 'ai_quota_stopped', null); end if;
    elsif v_verdict = 'warn' then
      update public.ai_agent_usage set warned_at = now() where org_id = v_org and period = v_period and warned_at is null;
      if found then perform public.channel_error_add(v_org, null, 'ai', 'ai_quota_warning', null); end if;
    end if;
  end if;
  return jsonb_build_object('cost_usd_micro', v_cost, 'verdict', coalesce(v_verdict, 'ok'));
end;
$$;

-- The clinic's usage screen (counts only).
create or replace function public.ai_agent_usage_now(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path to ''
as $$
begin
  perform public._inbox_member(p_org, 'inbox.view');
  return public.ai_agent_quota(p_org) || jsonb_build_object(
    'by_channel', (select coalesce(jsonb_object_agg(x.channel, x.n), '{}'::jsonb) from (
        select coalesce(r.channel, 'other') as channel, sum(r.units) as n from public.ai_agent_runs r
         where r.org_id = p_org and r.billable and r.at >= public._ai_agent_period(p_org) group by 1) x),
    'handovers', (select count(*) from public.ai_agent_runs r where r.org_id = p_org and r.outcome like 'handover%'
                   and r.at >= public._ai_agent_period(p_org)),
    'bookings', (select count(*) from public.ai_agent_runs r where r.org_id = p_org and r.outcome = 'booked'
                  and r.at >= public._ai_agent_period(p_org)),
    'history', (select coalesce(jsonb_agg(jsonb_build_object('period', u.period, 'messages', u.messages, 'comments', u.comments)
                                          order by u.period desc), '[]'::jsonb)
                  from (select * from public.ai_agent_usage where org_id = p_org order by period desc limit 6) u));
end;
$$;

-- ---------------------------------------------------------------------------------------------------------------
-- 7. Settings and knowledge base (settings.clinic)
-- ---------------------------------------------------------------------------------------------------------------
create or replace function public.ai_agent_settings_save(p_org uuid, p jsonb)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_member uuid := public._inbox_member(p_org, 'settings.clinic');
  s public.ai_agent_settings;
  n public.ai_agent_settings;
begin
  if jsonb_typeof(p) is distinct from 'object' then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  insert into public.ai_agent_settings (org_id, agent_name)
  values (p_org, left(coalesce((select o.name from public.organizations o where o.id = p_org), 'Assistant'), 40))
  on conflict (org_id) do nothing;
  select * into s from public.ai_agent_settings where org_id = p_org for update;
  -- Only the keys of the screen; ids, org and stamps can never come from the caller.
  n := jsonb_populate_record(s, p - array['id', 'org_id', 'created_at', 'updated_at', 'updated_by', 'deleted_at',
                                          'server_received_at']);
  if n.timezone is not null and not exists (select 1 from pg_catalog.pg_timezone_names z where z.name = n.timezone) then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if n.followup_template_id is not null and not exists (select 1 from public.message_templates t
       where t.id = n.followup_template_id and t.org_id = p_org and t.deleted_at is null) then
    n.followup_template_id := null;
  end if;
  n.org_id := p_org; n.id := s.id; n.updated_by := v_member; n.updated_at := now();
  update public.ai_agent_settings t set (enabled, agent_name, timezone, reply_mode, reply_schedule, followup_enabled,
      followup_delay_min, followup_max, followup_template_id, pause_minutes, auto_pause, ch_whatsapp, ch_messenger,
      ch_instagram, comments_reply, comments_dm, comments_hide, hide_categories, booking_mode, share_prices,
      share_doctors, share_schedules, tone, dialect, handover_keywords, handover_after_unknown, emergency_phone,
      instructions, greeting, updated_by, updated_at)
    = (n.enabled, n.agent_name, n.timezone, n.reply_mode, n.reply_schedule, n.followup_enabled, n.followup_delay_min,
       n.followup_max, n.followup_template_id, n.pause_minutes, n.auto_pause, n.ch_whatsapp, n.ch_messenger,
       n.ch_instagram, n.comments_reply, n.comments_dm, n.comments_hide, n.hide_categories, n.booking_mode,
       n.share_prices, n.share_doctors, n.share_schedules, n.tone, n.dialect, n.handover_keywords,
       n.handover_after_unknown, nullif(btrim(n.emergency_phone), ''), nullif(btrim(n.instructions), ''),
       nullif(btrim(n.greeting), ''), n.updated_by, n.updated_at)
   where t.org_id = p_org;
exception
  when check_violation or invalid_text_representation or not_null_violation then
    raise exception 'invalid_input' using errcode = 'P0001';
end;
$$;

create or replace function public._ai_job_wake(p_job uuid)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_url text := (select s.value #>> '{}' from public.platform_settings s where s.key = 'engine_functions_url');
  v_secret text := (select d.decrypted_secret from vault.decrypted_secrets d where d.name = 'engine_secret');
begin
  if nullif(v_url, '') is null or v_secret is null then return; end if;
  perform net.http_post(url := rtrim(v_url, '/') || '/ai-agent',
                        body := jsonb_build_object('action', case when p_job is null then 'tick' else 'run' end, 'job_id', p_job),
                        headers := jsonb_build_object('Content-Type', 'application/json', 'x-engine-secret', v_secret),
                        timeout_milliseconds := 2000);
exception when others then
  null; -- the minute tick picks the job up
end;
$$;

create or replace function public._ai_job_add(p_org uuid, p_kind text, p_conversation uuid, p_document uuid, p_delay interval)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_id uuid;
begin
  insert into public.ai_agent_jobs (org_id, kind, conversation_id, document_id, run_after)
  values (p_org, p_kind, p_conversation, p_document, now() + coalesce(p_delay, interval '0'))
  on conflict do nothing
  returning id into v_id;
  if v_id is not null then
    perform public._ai_job_wake(v_id);
  end if;
end;
$$;

-- A note or FAQ typed in the app. The text is embedded by ai-agent (job kind kb).
create or replace function public.ai_kb_save(p_id uuid, p_org uuid, p_kind text, p_title text, p_body text)
returns uuid
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_member uuid := public._inbox_member(p_org, 'settings.clinic');
  v_id uuid := coalesce(p_id, gen_random_uuid());
begin
  if p_kind not in ('note', 'faq') or char_length(btrim(coalesce(p_body, ''))) < 3 then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if (select count(*) from public.ai_kb_documents d where d.org_id = p_org and d.deleted_at is null and d.id <> v_id) >= 200 then
    raise exception 'limit_reached' using errcode = 'P0001';
  end if;
  insert into public.ai_kb_documents (id, org_id, kind, title, body, status, updated_by)
  values (v_id, p_org, p_kind, btrim(p_title), btrim(p_body), 'pending', v_member)
  on conflict (id) do update set title = excluded.title, body = excluded.body, status = 'pending', error = null,
    updated_by = excluded.updated_by, updated_at = now()
  where public.ai_kb_documents.org_id = p_org and public.ai_kb_documents.kind in ('note', 'faq');
  perform public._ai_job_add(p_org, 'kb', null, v_id, null);
  return v_id;
exception when check_violation then
  raise exception 'invalid_input' using errcode = 'P0001';
end;
$$;

create or replace function public.ai_kb_delete(p_id uuid)
returns text
language plpgsql
security definer
set search_path to ''
as $$
declare
  d public.ai_kb_documents;
begin
  select * into d from public.ai_kb_documents where id = p_id;
  perform public._inbox_member(d.org_id, 'settings.clinic');
  update public.ai_kb_chunks set stale = true where document_id = p_id and not stale;
  update public.ai_kb_documents set deleted_at = now(), updated_at = now(), chunk_count = 0 where id = p_id;
  return d.r2_key;
end;
$$;

-- A file row made by ai-agent after it checked the member (service role).
create or replace function public.ai_kb_file_add(p_org uuid, p_member uuid, p_id uuid, p_title text, p_file text,
                                                 p_mime text, p_bytes integer, p_r2 text)
returns void
language plpgsql
security definer
set search_path to ''
as $$
begin
  if (select count(*) from public.ai_kb_documents d where d.org_id = p_org and d.deleted_at is null) >= 200 then
    raise exception 'limit_reached' using errcode = 'P0001';
  end if;
  insert into public.ai_kb_documents (id, org_id, kind, title, file_name, mime, bytes, r2_key, status, updated_by)
  values (p_id, p_org, 'file', left(btrim(p_title), 120), left(p_file, 200), left(p_mime, 100), p_bytes, p_r2, 'pending', p_member);
end;
$$;

-- The chunks of a document, replacing what was there. p_chunks: [{ "content": text, "embedding": [768 numbers] }].
create or replace function public.ai_kb_chunks_put(p_document uuid, p_chunks jsonb, p_error text)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  d public.ai_kb_documents;
  v_n int := 0;
begin
  select * into d from public.ai_kb_documents where id = p_document;
  if d.id is null or d.deleted_at is not null then return; end if;
  if p_error is not null then
    update public.ai_kb_documents set status = 'failed', error = left(p_error, 120), updated_at = now() where id = p_document;
    perform public.channel_error_add(d.org_id, null, 'kb', 'kb_failed', left(d.title, 100));
    return;
  end if;
  update public.ai_kb_chunks set stale = true where document_id = p_document and not stale;
  insert into public.ai_kb_chunks (org_id, document_id, seq, content, embedding)
  select d.org_id, d.id, (x.ord)::int, left(x.e ->> 'content', 2000), (x.e ->> 'embedding')::extensions.vector(768)
    from jsonb_array_elements(coalesce(p_chunks, '[]'::jsonb)) with ordinality as x(e, ord)
   where x.ord <= 400;
  get diagnostics v_n = row_count;
  update public.ai_kb_documents set status = 'ready', error = null, chunk_count = v_n, updated_at = now() where id = p_document;
end;
$$;

create or replace function public.ai_kb_search(p_org uuid, p_embedding text, p_limit integer)
returns table (content text, title text, distance double precision)
language sql
stable
security definer
set search_path to ''
as $$
  select c.content, d.title, (c.embedding operator(extensions.<=>) p_embedding::extensions.vector(768))::double precision
    from public.ai_kb_chunks c join public.ai_kb_documents d on d.id = c.document_id and d.deleted_at is null
   where c.org_id = p_org and not c.stale
   order by c.embedding operator(extensions.<=>) p_embedding::extensions.vector(768)
   limit greatest(1, least(coalesce(p_limit, 4), 8))
$$;

-- ---------------------------------------------------------------------------------------------------------------
-- 8. Jobs
-- ---------------------------------------------------------------------------------------------------------------
-- Claims due jobs (or one by id). A conversation never has two running jobs; a job stuck for 5 minutes is freed.
create or replace function public.ai_job_claim(p_job uuid, p_limit integer)
returns setof public.ai_agent_jobs
language plpgsql
security definer
set search_path to ''
as $$
begin
  update public.ai_agent_jobs set state = 'queued', locked_at = null
   where state = 'running' and locked_at < now() - interval '5 minutes'
     and not exists (select 1 from public.ai_agent_jobs q where q.state = 'queued' and q.kind = public.ai_agent_jobs.kind
                       and (q.conversation_id = public.ai_agent_jobs.conversation_id
                            or q.document_id = public.ai_agent_jobs.document_id
                            or (q.kind = 'comments' and q.org_id = public.ai_agent_jobs.org_id)));
  return query
  with due as (
    select j.id from public.ai_agent_jobs j
     where j.state = 'queued' and j.run_after <= now() and (p_job is null or j.id = p_job)
       and not exists (select 1 from public.ai_agent_jobs r where r.state = 'running' and r.id <> j.id
                         and r.conversation_id is not null and r.conversation_id = j.conversation_id)
     order by j.run_after limit greatest(1, least(coalesce(p_limit, 5), 20)) for update skip locked)
  update public.ai_agent_jobs j set state = 'running', locked_at = now(), attempts = j.attempts + 1
    from due where j.id = due.id
  returning j.*;
end;
$$;

-- Done, or failed: p_retry asks for another try (30 s, 2 min, 10 min), then the job is dead and the clinic sees it.
create or replace function public.ai_job_done(p_job uuid, p_error text, p_retry boolean)
returns text
language plpgsql
security definer
set search_path to ''
as $$
declare
  j public.ai_agent_jobs;
begin
  select * into j from public.ai_agent_jobs where id = p_job for update;
  if j.id is null then return 'gone'; end if;
  if p_error is null then
    update public.ai_agent_jobs set state = 'done', locked_at = null, last_error = null where id = p_job;
    return 'done';
  end if;
  if coalesce(p_retry, false) and j.attempts < 4
     and not exists (select 1 from public.ai_agent_jobs q where q.state = 'queued' and q.id <> j.id and q.kind = j.kind
                       and (q.conversation_id = j.conversation_id or q.document_id = j.document_id
                            or (j.kind = 'comments' and q.org_id = j.org_id))) then
    update public.ai_agent_jobs set state = 'queued', locked_at = null, last_error = left(p_error, 200),
           run_after = now() + case j.attempts when 1 then interval '30 seconds' when 2 then interval '2 minutes'
                                               else interval '10 minutes' end
     where id = p_job;
    return 'retry';
  end if;
  update public.ai_agent_jobs set state = 'dead', locked_at = null, last_error = left(p_error, 200) where id = p_job;
  perform public.channel_error_add(j.org_id, null, case when j.kind = 'kb' then 'kb' when j.kind = 'comments' then 'comment' else 'ai' end,
                                   left(p_error, 60), null);
  if j.conversation_id is not null then
    update public.conversations set ai_state = 'handover', ai_handover_reason = 'ai_error', updated_at = now()
     where id = j.conversation_id and ai_state = 'auto';
  end if;
  return 'dead';
end;
$$;

-- An inbound message queues the reply (4 s later, so quick messages are answered together); a member's own
-- message pauses the AI in that conversation.
create or replace function public._ai_agent_on_message()
returns trigger
language plpgsql
security definer
set search_path to ''
as $$
declare
  s public.ai_agent_settings;
begin
  select * into s from public.ai_agent_settings where org_id = new.org_id;
  if s.id is null then return null; end if;
  if new.direction = 'in' then
    if s.enabled then
      perform public._ai_job_add(new.org_id, 'reply', new.conversation_id, null, interval '4 seconds');
    end if;
    update public.conversations set ai_followups = 0 where id = new.conversation_id and ai_followups <> 0;
  elsif new.direction = 'out' and not new.by_ai and new.sender_member_id is not null and s.auto_pause then
    update public.conversations
       set ai_state = 'paused', ai_paused_until = now() + make_interval(mins => s.pause_minutes), updated_at = now()
     where id = new.conversation_id
       and (ai_state in ('auto', 'handover') or (ai_state = 'paused' and ai_paused_until is not null));
  end if;
  return null;
exception when others then
  return null; -- the agent never blocks a message
end;
$$;
create or replace trigger messages_ai_agent after insert on public.messages
  for each row execute function public._ai_agent_on_message();

-- ---------------------------------------------------------------------------------------------------------------
-- 9. What the agent knows and may do
-- ---------------------------------------------------------------------------------------------------------------
create or replace function public.ai_agent_facts(p_org uuid, s public.ai_agent_settings)
returns jsonb
language sql
stable
security definer
set search_path to ''
as $$
  select jsonb_build_object(
    'clinic', o.name, 'currency', o.currency,
    'branches', (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', b.id, 'name', b.name,
                    'address', nullif(btrim(b.address), ''), 'phone', nullif(btrim(b.phone), ''))) order by b.name), '[]'::jsonb)
                   from public.branches b where b.org_id = p_org and b.is_active),
    'doctors', case when s.share_doctors then (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
                    'id', d.id, 'name', d.name, 'title', nullif(btrim(d.title), ''),
                    'specialty', (select dp.name from public.departments dp where dp.id = d.department_id),
                    'bookable', d.shown_online,
                    'hours', case when s.share_schedules then (select jsonb_agg(jsonb_build_object('day', p.weekday,
                                 'from', p.starts, 'to', p.ends, 'branch', (select b.name from public.branches b where b.id = p.branch_id))
                                 order by p.weekday, p.starts)
                               from public.doctor_periods p where p.doctor_id = d.id and p.org_id = p_org and p.deleted_at is null) end))
                    order by d.name), '[]'::jsonb)
                  from (select * from public.doctors x where x.org_id = p_org and x.is_active and x.deleted_at is null
                         order by x.name limit 40) d) end,
    'services', (select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', i.id, 'name', i.name,
                    'minutes', i.duration_min,
                    'price', case when s.share_prices and i.default_price_minor is not null
                                  then round(i.default_price_minor / 100.0, 2) end)) order by i.name), '[]'::jsonb)
                   from (select * from public.catalog_items x where x.org_id = p_org and x.is_active and x.deleted_at is null
                           and x.kind = 'service' order by x.shown_online desc, x.name limit 80) i))
    from public.organizations o where o.id = p_org
$$;

-- Everything one reply needs, in one call.
create or replace function public.ai_agent_context(p_conversation uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path to ''
as $$
declare
  cv public.conversations;
  i public.channel_identities;
  c public.contacts;
  cn public.channel_connections;
  s public.ai_agent_settings;
  o public.organizations;
  v_tz text;
  v_last_out timestamptz;
begin
  select * into cv from public.conversations where id = p_conversation and deleted_at is null;
  if cv.id is null then return null; end if;
  select * into i from public.channel_identities where id = cv.identity_id;
  select * into c from public.contacts where id = cv.contact_id;
  select * into cn from public.channel_connections where id = cv.connection_id;
  select * into s from public.ai_agent_settings where org_id = cv.org_id;
  select * into o from public.organizations where id = cv.org_id;
  v_tz := coalesce(nullif(s.timezone, ''), nullif(o.timezone, ''), 'Africa/Cairo');
  select max(m.occurred_at) into v_last_out from public.messages m
   where m.conversation_id = cv.id and m.direction = 'out' and m.state <> 'failed';
  return jsonb_build_object(
    'org_id', cv.org_id, 'conversation_id', cv.id, 'channel', i.channel, 'connection_id', cv.connection_id,
    'connected', cn.status = 'connected', 'page_id', cn.page_id,
    'settings', case when s.id is null then null else to_jsonb(s) end,
    'cfg', public._ai_agent_cfg() - 'prices',
    'quota', public.ai_agent_quota(cv.org_id),
    'tz', v_tz, 'now_local', to_char(now() at time zone v_tz, 'YYYY-MM-DD"T"HH24:MI'),
    'dow', extract(dow from now() at time zone v_tz)::int,
    'ai_state', cv.ai_state, 'ai_paused_until', cv.ai_paused_until, 'ai_followups', cv.ai_followups,
    'window_open', cv.window_ends_at is not null and cv.window_ends_at > now() + interval '1 minute',
    'blocked', coalesce(c.do_not_message, false) or i.permission = 'withdrawn',
    'contact', jsonb_build_object('id', c.id, 'name', c.full_name, 'has_phone', coalesce(c.phone_e164, '') <> '',
                                  'is_patient', c.lifecycle is distinct from 'lead'),
    'profile_name', i.profile_name,
    'pending', (select count(*) from public.messages m where m.conversation_id = cv.id and m.direction = 'in'
                 and (v_last_out is null or m.occurred_at > v_last_out)),
    'ai_replies', (select count(*) from public.messages m where m.conversation_id = cv.id and m.by_ai),
    'messages', (select coalesce(jsonb_agg(jsonb_build_object('d', x.direction, 'k', x.kind, 'b', left(x.body, 600),
                                                               'ai', x.by_ai) order by x.occurred_at), '[]'::jsonb)
                   from (select * from public.messages m where m.conversation_id = cv.id and m.state <> 'failed'
                          order by m.occurred_at desc limit 12) x),
    'upcoming', (select coalesce(jsonb_agg(jsonb_build_object('date', a.date, 'time', a.starts, 'status', a.status,
                    'doctor', (select d.name from public.doctors d where d.id = a.doctor_id)) order by a.date), '[]'::jsonb)
                   from public.appointments a where a.org_id = cv.org_id and a.contact_id = cv.contact_id
                    and a.deleted_at is null and a.date >= (now() at time zone v_tz)::date
                    and a.status in ('requested', 'booked', 'confirmed')),
    'kb_chunks', (select count(*) from public.ai_kb_chunks k where k.org_id = cv.org_id and not k.stale),
    'facts', case when s.id is null then null else public.ai_agent_facts(cv.org_id, s) end);
end;
$$;

-- The same for the test chat (no conversation).
create or replace function public.ai_agent_test_context(p_org uuid)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
declare
  s public.ai_agent_settings;
  o public.organizations;
  v_tz text;
  v_used int;
begin
  select * into s from public.ai_agent_settings where org_id = p_org;
  select * into o from public.organizations where id = p_org;
  if s.id is null then
    insert into public.ai_agent_settings (org_id, agent_name) values (p_org, left(o.name, 40))
    on conflict (org_id) do nothing;
    select * into s from public.ai_agent_settings where org_id = p_org;
  end if;
  v_tz := coalesce(nullif(s.timezone, ''), nullif(o.timezone, ''), 'Africa/Cairo');
  select count(*) into v_used from public.ai_agent_runs r where r.org_id = p_org and r.kind = 'test' and r.at > now() - interval '1 day';
  return jsonb_build_object('org_id', p_org, 'channel', 'test', 'settings', to_jsonb(s), 'cfg', public._ai_agent_cfg() - 'prices',
    'tz', v_tz, 'now_local', to_char(now() at time zone v_tz, 'YYYY-MM-DD"T"HH24:MI'),
    'dow', extract(dow from now() at time zone v_tz)::int, 'tests_today', v_used,
    'contact', jsonb_build_object('name', null, 'has_phone', false, 'is_patient', false),
    'kb_chunks', (select count(*) from public.ai_kb_chunks k where k.org_id = p_org and not k.stale),
    'facts', public.ai_agent_facts(p_org, s));
end;
$$;

-- Free places of a bookable doctor for 7 days from p_from, by the clinic's online booking rules.
create or replace function public.ai_agent_slots(p_org uuid, p_doctor uuid, p_branch uuid, p_item uuid, p_from date)
returns jsonb
language plpgsql
stable
security definer
set search_path to ''
as $$
declare
  v_tz text;
  v_now timestamp;
  v_today date;
  v_branch uuid;
  c jsonb;
  v_len integer;
  v_day date;
  v_to date;
  v_days jsonb := '[]';
  v_periods jsonb;
  v_times integer[];
  o record;
begin
  if p_doctor is null or not exists (select 1 from public.doctors d where d.id = p_doctor and d.org_id = p_org
                                       and d.is_active and d.deleted_at is null and d.shown_online) then
    return jsonb_build_object('ok', false, 'code', 'doctor_not_bookable');
  end if;
  if p_branch is null then
    select b into v_branch from public._site_doctor_branches(p_org, p_doctor) b limit 1;
  elsif exists (select 1 from public._site_doctor_branches(p_org, p_doctor) b where b = p_branch) then
    v_branch := p_branch;
  end if;
  if v_branch is null then
    return jsonb_build_object('ok', false, 'code', 'invalid_branch');
  end if;
  c := public._site_booking_cfg(p_org, p_doctor, v_branch);
  if c ->> 'mode' = 'off' then
    return jsonb_build_object('ok', false, 'code', 'booking_off');
  end if;
  v_len := case when p_item is not null and public._site_item_ok(p_org, p_doctor, p_item)
                then public._site_item_minutes(p_org, p_item, (c ->> 'slot')::int) end;
  select coalesce(nullif(o2.timezone, ''), 'Africa/Cairo') into v_tz from public.organizations o2 where o2.id = p_org;
  v_now := now() at time zone v_tz;
  v_today := v_now::date;
  v_day := greatest(coalesce(p_from, v_today), v_today);
  v_to := least(v_day + 6, v_today + (c ->> 'ahead')::int);
  while v_day <= v_to loop
    v_periods := '[]';
    v_times := '{}';
    for o in select * from public._site_day_offer(p_org, p_doctor, v_branch, v_day, v_len, c, v_now) loop
      if o.times is not null then
        v_times := v_times || o.times;
      else
        v_periods := v_periods || jsonb_build_object('period_id', o.period_id, 'from', public._site_hhmm(o.starts_min),
                                                     'to', public._site_hhmm(o.ends_min));
      end if;
    end loop;
    if jsonb_array_length(v_periods) > 0 or cardinality(v_times) > 0 then
      v_days := v_days || jsonb_strip_nulls(jsonb_build_object('date', v_day, 'weekday', extract(dow from v_day)::int,
        'periods', case when jsonb_array_length(v_periods) > 0 then v_periods end,
        -- At most 8 times a day, spread over the day: enough to offer, cheap to read.
        'times', case when cardinality(v_times) > 0 then
          (select jsonb_agg(public._site_hhmm(t) order by t) from (
             select t, row_number() over (order by t) as rn, count(*) over () as n
               from (select distinct unnest(v_times) t) u) x
            where x.n <= 8 or (x.rn - 1) % ceil(x.n / 8.0)::int = 0) end));
    end if;
    v_day := v_day + 1;
  end loop;
  return jsonb_build_object('ok', true, 'doctor_id', p_doctor, 'branch_id', v_branch, 'pick', c ->> 'pick', 'days', v_days);
end;
$$;

-- Book (or ask for) a visit for the person of a conversation. p: { doctor_id, branch_id, item_id, day, time,
-- period_id, name, phone, note }. p_mode: needs_confirmation | auto_confirm. p_dry: check only (the test chat).
-- The same rules as the website: the choice is re-checked under a lock; "requested" holds a place and makes the
-- desk task that reception confirms or declines.
create or replace function public.ai_agent_book(p_org uuid, p_conversation uuid, p jsonb, p_mode text, p_dry boolean)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_uuid text := '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$';
  v_doctor uuid; v_branch uuid; v_item uuid; v_period uuid;
  v_time integer; v_day date; v_len integer;
  v_tz text; v_now timestamp; v_today date;
  c jsonb;
  o record; v_chosen record; v_found boolean := false;
  v_contact uuid; v_patient boolean; v_phone text;
  v_request boolean; v_hold boolean; v_n bigint; v_no integer;
  v_appt uuid; v_mode text; v_status text;
  v_channel text := 'whatsapp';
  v_note text := nullif(left(btrim(coalesce(p ->> 'note', '')), 300), '');
  v_name text;
begin
  if coalesce(p ->> 'doctor_id', '') !~ v_uuid or coalesce(p ->> 'day', '') !~ '^\d{4}-\d{2}-\d{2}$'
     or (nullif(p ->> 'branch_id', '') is not null and p ->> 'branch_id' !~ v_uuid)
     or (nullif(p ->> 'item_id', '') is not null and p ->> 'item_id' !~ v_uuid)
     or (nullif(p ->> 'period_id', '') is not null and p ->> 'period_id' !~ v_uuid)
     or (nullif(p ->> 'time', '') is not null and p ->> 'time' !~ '^([01][0-9]|2[0-3]):[0-5][05]$') then
    return jsonb_build_object('ok', false, 'code', 'invalid');
  end if;
  begin
    v_day := (p ->> 'day')::date;
  exception when others then
    return jsonb_build_object('ok', false, 'code', 'invalid');
  end;
  v_doctor := (p ->> 'doctor_id')::uuid;
  v_branch := nullif(p ->> 'branch_id', '')::uuid;
  v_item := nullif(p ->> 'item_id', '')::uuid;
  v_period := nullif(p ->> 'period_id', '')::uuid;
  v_time := public._site_min(nullif(p ->> 'time', ''));
  if not exists (select 1 from public.doctors d where d.id = v_doctor and d.org_id = p_org and d.is_active
                   and d.deleted_at is null and d.shown_online) then
    return jsonb_build_object('ok', false, 'code', 'doctor_not_bookable');
  end if;
  if v_branch is null then
    select b into v_branch from public._site_doctor_branches(p_org, v_doctor) b limit 1;
  elsif not exists (select 1 from public._site_doctor_branches(p_org, v_doctor) b where b = v_branch) then
    v_branch := null;
  end if;
  if v_branch is null then
    return jsonb_build_object('ok', false, 'code', 'invalid_branch');
  end if;
  c := public._site_booking_cfg(p_org, v_doctor, v_branch);
  if c ->> 'mode' = 'off' then
    return jsonb_build_object('ok', false, 'code', 'booking_off');
  end if;
  if v_item is not null and not public._site_item_ok(p_org, v_doctor, v_item) then
    v_item := null;
  end if;
  v_len := case when v_item is not null then public._site_item_minutes(p_org, v_item, (c ->> 'slot')::int) end;
  select coalesce(nullif(o2.timezone, ''), 'Africa/Cairo') into v_tz from public.organizations o2 where o2.id = p_org;
  v_now := now() at time zone v_tz;
  v_today := v_now::date;
  if v_day < v_today or v_day > v_today + (c ->> 'ahead')::int then
    return jsonb_build_object('ok', false, 'code', 'day_not_offered');
  end if;
  if (c ->> 'pick' = 'exact_time' and v_time is null and v_period is null)
     or (c ->> 'pick' in ('day_period', 'queue_number') and v_period is null) then
    return jsonb_build_object('ok', false, 'code', 'pick_a_time');
  end if;

  perform pg_advisory_xact_lock(hashtextextended('site_book:' || p_org::text || ':' || v_doctor::text || ':'
                                                 || v_branch::text || ':' || v_day::text, 0));
  for o in select * from public._site_day_offer(p_org, v_doctor, v_branch, v_day, v_len, c, v_now) loop
    if c ->> 'pick' = 'day' then
      v_found := true;
    elsif c ->> 'pick' = 'exact_time' and o.times is not null then
      v_found := v_time is not null and v_time = any (o.times);
    else
      v_found := v_period is not null and o.period_id = v_period;
    end if;
    if v_found then
      v_chosen := o;
      exit;
    end if;
  end loop;
  if not v_found then
    return jsonb_build_object('ok', false, 'code', 'taken');
  end if;
  if v_chosen.times is null then
    v_time := null;
  end if;
  if coalesce(p_dry, false) or p_conversation is null then
    return jsonb_build_object('ok', true, 'kind', case when p_mode = 'auto_confirm' and c ->> 'mode' <> 'request'
                                                       then 'booked' else 'requested' end, 'dry', true, 'day', v_day,
                              'time', case when v_time is not null then public._site_hhmm(v_time) end);
  end if;

  -- At most 3 AI bookings a day in one conversation.
  if (select count(*) from public.ai_agent_runs r where r.conversation_id = p_conversation
       and r.outcome = 'booked' and r.at > now() - interval '1 day') >= 3 then
    return jsonb_build_object('ok', false, 'code', 'too_many');
  end if;
  select i.channel into v_channel from public.conversations cv join public.channel_identities i on i.id = cv.identity_id
   where cv.id = p_conversation and cv.org_id = p_org;
  if v_channel is null then
    return jsonb_build_object('ok', false, 'code', 'invalid');
  end if;
  v_contact := public.meta_person(p_org, jsonb_build_object('conversation_id', p_conversation, 'name', p ->> 'name',
                                                            'phone', p ->> 'phone'));
  select x.lifecycle = 'active', x.phone_e164, x.full_name into v_patient, v_phone, v_name
    from public.contacts x where x.id = v_contact;
  if coalesce(v_phone, '') = '' then
    return jsonb_build_object('ok', false, 'code', 'phone_needed');
  end if;

  v_request := p_mode is distinct from 'auto_confirm' or c ->> 'mode' = 'request'
               or (c ->> 'who' = 'existing' and not coalesce(v_patient, false))
               or (c ->> 'who' = 'new' and coalesce(v_patient, false));
  if not v_request and (c ->> 'no_show')::int > 0 then
    select count(*) into v_n from public.appointments a
     where a.org_id = p_org and a.contact_id = v_contact and a.status = 'no_show' and a.deleted_at is null
       and a.date >= v_today - 90;
    v_request := v_n >= (c ->> 'no_show')::int;
  end if;
  if exists (select 1 from public.appointments a
              where a.org_id = p_org and a.contact_id = v_contact and a.date = v_day
                and coalesce(a.covered_for_doctor_id, a.doctor_id) = v_doctor and a.deleted_at is null
                and a.status not in ('cancelled', 'no_show')) then
    return jsonb_build_object('ok', false, 'code', 'already_booked');
  end if;
  v_hold := v_request and v_chosen.pol <> 'walk_in';
  if v_hold and jsonb_typeof(c -> 'hold_max') = 'number' then
    select count(*) into v_n from public.appointments a
     where a.org_id = p_org and coalesce(a.covered_for_doctor_id, a.doctor_id) = v_doctor
       and a.branch_id = v_branch and a.date = v_day and a.status = 'requested' and a.deleted_at is null
       and (v_chosen.pol not in ('period', 'booking_order') or a.period_id = v_chosen.period_id);
    v_hold := v_n < (c ->> 'hold_max')::int;
  end if;
  if v_chosen.pol = 'walk_in' then
    v_request := true;
  end if;

  begin
    if not v_request or v_hold then
      v_appt := gen_random_uuid();
      v_status := case when v_request then 'requested' else 'booked' end;
      v_mode := case when v_time is not null then 'fixed_time'
                     when c ->> 'pick' = 'queue_number' or v_chosen.pol = 'booking_order' then 'booking_order'
                     else 'period' end;
      if v_mode = 'booking_order' then
        select coalesce(max(a.booking_no), 0) + 1 into v_no from public.appointments a
         where a.org_id = p_org and coalesce(a.covered_for_doctor_id, a.doctor_id) = v_doctor
           and a.branch_id = v_branch and a.date = v_day and a.period_id = v_chosen.period_id;
        if v_no > 999 then
          raise exception 'doctor_day_full' using errcode = 'P0001';
        end if;
      end if;
      insert into public.appointments (id, org_id, branch_id, doctor_id, contact_id, item_id, kind, source, date,
                                       starts, ends, status, booking_mode, period_id, booking_no, notes,
                                       hold_counts, hold_expires_at)
      values (v_appt, p_org, v_branch, v_doctor, v_contact, v_item, 'new',
              case when v_channel = 'whatsapp' or exists (select 1 from pg_catalog.pg_constraint k
                     where k.conname = 'appointments_source_check' and pg_catalog.pg_get_constraintdef(k.oid) like '%messenger%')
                   then v_channel else 'website' end, v_day,
              case when v_mode = 'fixed_time' then public._site_hhmm(v_time) end,
              case when v_mode = 'fixed_time' then public._site_hhmm(v_time + greatest(coalesce(v_len, 0), (c ->> 'slot')::int)) end,
              v_status, v_mode, v_chosen.period_id, case when v_mode = 'booking_order' then v_no end, v_note,
              case when v_request then c ->> 'hold_counts' end,
              case when v_request then now() + make_interval(mins => (c ->> 'hold_expire')::int) end);
    end if;
  exception when sqlstate 'P0001' then
    return jsonb_build_object('ok', false, 'code', 'taken');
  end;

  -- The desk task: reception sees every AI booking; a request is confirmed or declined there.
  insert into public.flow_tasks (id, org_id, contact_id, kind, title_en, title_ar, note, due_at, status, data)
  values (gen_random_uuid(), p_org, v_contact, 'web_request',
          case when v_status = 'booked' then 'AI agent booking' else 'AI agent request' end,
          case when v_status = 'booked' then U&'\062D\062C\0632 \0645\0646 \0627\0644\0645\0633\0627\0639\062F \0627\0644\0630\0643\064A'
               else U&'\0637\0644\0628 \062D\062C\0632 \0645\0646 \0627\0644\0645\0633\0627\0639\062F \0627\0644\0630\0643\064A' end,
          v_note, now(), 'open',
          jsonb_strip_nulls(jsonb_build_object('source', 'ai_agent', 'conversation_id', p_conversation, 'name', v_name,
                                               'phone', v_phone, 'doctor_id', v_doctor, 'branch_id', v_branch,
                                               'item_id', v_item, 'day', v_day, 'time', public._site_hhmm(v_time),
                                               'period_id', v_chosen.period_id, 'appointment_id', v_appt,
                                               'booking', coalesce(v_status, 'none'))));
  return jsonb_strip_nulls(jsonb_build_object('ok', true,
    'kind', case when v_status = 'booked' then 'booked' else 'requested' end, 'appointment_id', v_appt, 'day', v_day,
    'time', case when v_time is not null then public._site_hhmm(v_time) end,
    'period', case when v_time is null and v_chosen.pol <> 'walk_in'
                   then jsonb_build_object('from', public._site_hhmm(v_chosen.starts_min), 'to', public._site_hhmm(v_chosen.ends_min)) end,
    'number', case when v_status = 'booked' and v_mode = 'booking_order' then v_no end));
end;
$$;

-- The AI gives the conversation to a human. Urgent also makes a call task for the desk.
create or replace function public.ai_agent_handover(p_conversation uuid, p_reason text, p_urgent boolean)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  cv public.conversations;
begin
  select * into cv from public.conversations where id = p_conversation;
  if cv.id is null then return; end if;
  update public.conversations set ai_state = 'handover', ai_paused_until = null,
         ai_handover_reason = left(coalesce(nullif(p_reason, ''), 'asked'), 60),
         waiting_since = coalesce(waiting_since, now()), updated_at = now()
   where id = p_conversation;
  if coalesce(p_urgent, false) and cv.contact_id is not null
     and not exists (select 1 from public.flow_tasks t where t.contact_id = cv.contact_id and t.kind = 'call'
                       and t.status = 'open' and t.data ->> 'source' = 'ai_agent') then
    insert into public.flow_tasks (id, org_id, contact_id, kind, title_en, title_ar, due_at, status, data)
    values (gen_random_uuid(), cv.org_id, cv.contact_id, 'call', 'Urgent: call this person now (AI agent)',
            U&'\0639\0627\062C\0644: \0627\062A\0635\0644 \0628\0627\0644\0639\0645\064A\0644 \062D\0627\0644\0627 (\0627\0644\0645\0633\0627\0639\062F \0627\0644\0630\0643\064A)',
            now(), 'open', jsonb_build_object('source', 'ai_agent', 'conversation_id', p_conversation,
                                              'reason', left(coalesce(p_reason, ''), 60)));
  end if;
end;
$$;

-- The AI's own message: stored first (queued), sent by ai-agent, closed by the existing wa_outbound_result.
create or replace function public.ai_agent_reply_begin(p_conversation uuid, p_id uuid, p_text text)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
declare
  cv public.conversations;
  i public.channel_identities;
  c public.contacts;
begin
  select * into cv from public.conversations where id = p_conversation for update;
  select * into i from public.channel_identities where id = cv.identity_id;
  select * into c from public.contacts where id = cv.contact_id;
  if cv.id is null or coalesce(c.do_not_message, false) or i.permission = 'withdrawn' then
    return jsonb_build_object('ok', false, 'code', 'do_not_message');
  end if;
  if cv.window_ends_at is null or cv.window_ends_at < now() then
    return jsonb_build_object('ok', false, 'code', 'window_closed');
  end if;
  if cv.ai_state <> 'auto' then
    return jsonb_build_object('ok', false, 'code', 'paused');
  end if;
  insert into public.messages (id, org_id, conversation_id, direction, kind, body, sent_via, state, by_ai, occurred_at)
  values (p_id, cv.org_id, cv.id, 'out', 'text', left(p_text, 4096), 'api', 'queued', true, now())
  on conflict (id) do nothing;
  return jsonb_build_object('ok', true, 'to', case when i.address like '+%' then regexp_replace(i.address, '\D', '', 'g') end,
                            'recipient', case when i.address like '+%' then null else i.address end,
                            'connection_id', cv.connection_id);
end;
$$;

create or replace function public.ai_agent_reply_end(p_conversation uuid, p_followup boolean)
returns void
language sql
security definer
set search_path to ''
as $$
  update public.conversations set ai_last_reply_at = now(),
         ai_followups = case when p_followup then ai_followups + 1 else ai_followups end
   where id = p_conversation;
$$;

-- Conversations where the customer went silent after the AI's reply: one follow-up job each.
create or replace function public.ai_followup_enqueue()
returns integer
language plpgsql
security definer
set search_path to ''
as $$
declare
  r record;
  v_n int := 0;
begin
  for r in
    select cv.id, cv.org_id
      from public.conversations cv
      join public.ai_agent_settings s on s.org_id = cv.org_id and s.enabled and s.followup_enabled
      join public.organizations o on o.id = cv.org_id
      left join public.messaging_settings ms on ms.org_id = cv.org_id and ms.deleted_at is null
     where cv.ai_state = 'auto' and cv.last_direction = 'out' and cv.deleted_at is null
       and cv.ai_last_reply_at is not null and cv.ai_followups < s.followup_max
       and cv.ai_last_reply_at <= now() - make_interval(mins => s.followup_delay_min)
       and cv.ai_last_reply_at > now() - interval '23 hours'
       and cv.window_ends_at > now() + interval '5 minutes'
       and (select m.by_ai from public.messages m where m.conversation_id = cv.id and m.state <> 'failed'
             order by m.occurred_at desc limit 1)
       -- never in the clinic's quiet hours
       and not (case when coalesce(ms.quiet_from, 1320) > coalesce(ms.quiet_to, 540) then
                  (extract(hour from now() at time zone coalesce(nullif(o.timezone, ''), 'Africa/Cairo')) * 60
                   + extract(minute from now() at time zone coalesce(nullif(o.timezone, ''), 'Africa/Cairo')))
                  not between coalesce(ms.quiet_to, 540) and coalesce(ms.quiet_from, 1320)
                else
                  (extract(hour from now() at time zone coalesce(nullif(o.timezone, ''), 'Africa/Cairo')) * 60
                   + extract(minute from now() at time zone coalesce(nullif(o.timezone, ''), 'Africa/Cairo')))
                  between coalesce(ms.quiet_from, 1320) and coalesce(ms.quiet_to, 540) end)
     limit 100
  loop
    insert into public.ai_agent_jobs (org_id, kind, conversation_id) values (r.org_id, 'followup', r.id)
    on conflict do nothing;
    v_n := v_n + 1;
  end loop;
  return v_n;
end;
$$;

-- The minute tick: resume paused conversations whose time has come, queue follow-ups, wake ai-agent when there is
-- work, and once a day ask meta-connect to read every connection's health.
create or replace function public.meta_platform_tick()
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_url text := (select s.value #>> '{}' from public.platform_settings s where s.key = 'engine_functions_url');
  v_secret text := (select d.decrypted_secret from vault.decrypted_secrets d where d.name = 'engine_secret');
begin
  update public.conversations set ai_state = 'auto', ai_paused_until = null, updated_at = now()
   where ai_state = 'paused' and ai_paused_until is not null and ai_paused_until <= now();
  perform public.ai_followup_enqueue();
  if exists (select 1 from public.ai_agent_jobs j where (j.state = 'queued' and j.run_after <= now())
                                                     or (j.state = 'running' and j.locked_at < now() - interval '5 minutes'))
     or exists (select 1 from public.wa_raw_events e where e.next_try_at is not null and e.next_try_at <= now()) then
    perform public._ai_job_wake(null);
  end if;
  if nullif(v_url, '') is not null and v_secret is not null
     and extract(hour from now()) = 3 and extract(minute from now()) = 10 then
    perform net.http_post(url := rtrim(v_url, '/') || '/meta-connect', body := jsonb_build_object('action', 'health_all'),
                          headers := jsonb_build_object('Content-Type', 'application/json', 'x-engine-secret', v_secret),
                          timeout_milliseconds := 2000);
  end if;
exception when others then
  null;
end;
$$;

do $$
begin
  if exists (select 1 from cron.job where jobname = 'meta-platform-tick') then
    perform cron.unschedule('meta-platform-tick');
  end if;
  perform cron.schedule('meta-platform-tick', '* * * * *', 'select public.meta_platform_tick()');
end $$;

-- ---------------------------------------------------------------------------------------------------------------
-- 10. Admin console
-- ---------------------------------------------------------------------------------------------------------------
create or replace function public.platform_agent_get(p_period date)
returns jsonb
language plpgsql
stable
security definer
set search_path to ''
as $$
declare
  v_period date := date_trunc('month', coalesce(p_period, now()::date))::date;
begin
  perform public.admin_assert();
  return jsonb_build_object('cfg', public._ai_agent_cfg(), 'period', v_period,
    'has_key', (select public.ai_key() is not null),
    'clinics', (select coalesce(jsonb_agg(jsonb_build_object('org_id', o.id, 'name', o.name,
        'enabled', coalesce(s.enabled, false), 'messages', coalesce(u.messages, 0), 'comments', coalesce(u.comments, 0),
        'tests', coalesce(u.tests, 0), 'tokens_in', coalesce(u.tokens_in, 0), 'tokens_out', coalesce(u.tokens_out, 0),
        'tokens_cached', coalesce(u.tokens_cached, 0), 'cost_usd_micro', coalesce(u.cost_usd_micro, 0),
        'quota_messages', q.messages, 'quota_comments', q.comments, 'warned_at', u.warned_at, 'stopped_at', u.stopped_at)
        order by coalesce(u.cost_usd_micro, 0) desc, o.name), '[]'::jsonb)
      from public.organizations o
      left join public.ai_agent_settings s on s.org_id = o.id
      left join public.ai_agent_usage u on u.org_id = o.id and u.period = v_period
      left join public.ai_agent_quotas q on q.org_id = o.id
     where s.id is not null or u.id is not null or q.id is not null));
end;
$$;

create or replace function public.platform_agent_set(p_value jsonb)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
begin
  perform public.admin_assert();
  if jsonb_typeof(p_value) is distinct from 'object' or octet_length(p_value::text) > 4000
     or (p_value ? 'models' and jsonb_typeof(p_value -> 'models') <> 'object')
     or (p_value ? 'prices' and jsonb_typeof(p_value -> 'prices') <> 'object')
     or (p_value ? 'quota' and jsonb_typeof(p_value -> 'quota') <> 'object') then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  insert into public.platform_settings (key, value)
  values ('ai_agent', p_value - array(select k from jsonb_object_keys(p_value) k
                                       where k not in ('models', 'prices', 'quota', 'test_daily', 'enabled')))
  on conflict (key) do update set value = excluded.value, updated_at = now();
  perform public.admin_log('ai_agent_set', null, '{}'::jsonb);
  return public._ai_agent_cfg();
end;
$$;

create or replace function public.platform_agent_quota_set(p_org uuid, p jsonb)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_admin uuid := public.admin_assert();
begin
  insert into public.ai_agent_quotas (org_id, messages, comments, warn_pct, hard_stop, note, set_by)
  values (p_org, nullif(p ->> 'messages', '')::int, nullif(p ->> 'comments', '')::int, coalesce((p ->> 'warn_pct')::int, 80),
          coalesce((p ->> 'hard_stop')::boolean, true), nullif(left(p ->> 'note', 300), ''), v_admin)
  on conflict (org_id) do update set messages = excluded.messages, comments = excluded.comments,
    warn_pct = excluded.warn_pct, hard_stop = excluded.hard_stop, note = excluded.note, set_by = excluded.set_by,
    updated_at = now();
  -- A raised quota lifts the stop of this period.
  update public.ai_agent_usage set stopped_at = null, warned_at = null
   where org_id = p_org and period = public._ai_agent_period(p_org);
  perform public.channel_error_clear(p_org, null, 'ai', 'ai_quota_stopped');
  perform public.channel_error_clear(p_org, null, 'ai', 'ai_quota_warning');
  perform public.admin_log('ai_agent_quota_set', p_org, p);
  return public.ai_agent_quota(p_org);
end;
$$;

create or replace function public.platform_agent_clinic(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path to ''
as $$
begin
  perform public.admin_assert();
  return jsonb_build_object('quota', public.ai_agent_quota(p_org),
    'row', (select to_jsonb(q) from public.ai_agent_quotas q where q.org_id = p_org),
    'settings', (select jsonb_build_object('enabled', s.enabled, 'booking_mode', s.booking_mode, 'reply_mode', s.reply_mode,
                   'comments_reply', s.comments_reply) from public.ai_agent_settings s where s.org_id = p_org),
    'kb', (select jsonb_build_object('documents', count(*), 'chunks', coalesce(sum(d.chunk_count), 0))
             from public.ai_kb_documents d where d.org_id = p_org and d.deleted_at is null),
    'months', (select coalesce(jsonb_agg(to_jsonb(u) - 'id' - 'org_id' order by u.period desc), '[]'::jsonb)
                 from (select * from public.ai_agent_usage where org_id = p_org order by period desc limit 12) u),
    'by_kind', (select coalesce(jsonb_agg(to_jsonb(x)), '[]'::jsonb) from (
        select r.kind, coalesce(r.channel, '') as channel, r.model, count(*) as runs, sum(r.units) as units,
               sum(r.tokens_in) as tokens_in, sum(r.tokens_out) as tokens_out, sum(r.tokens_cached) as tokens_cached,
               sum(r.cost_usd_micro) as cost_usd_micro
          from public.ai_agent_runs r where r.org_id = p_org and r.at >= public._ai_agent_period(p_org)
         group by 1, 2, 3 order by sum(r.cost_usd_micro) desc) x),
    'connections', (select coalesce(jsonb_agg(jsonb_build_object('channel', c.channel, 'status', c.status,
                      'provider', c.provider, 'name', coalesce(c.asset_name, c.display_phone), 'broken_reason', c.broken_reason,
                      'webhook_last_at', c.webhook_last_at, 'last_error', c.last_error)), '[]'::jsonb)
                      from public.channel_connections c where c.org_id = p_org and c.deleted_at is null),
    'errors', (select coalesce(jsonb_agg(jsonb_build_object('kind', e.kind, 'code', e.code, 'count', e.count,
                 'last_at', e.last_at, 'detail', e.detail) order by e.last_at desc), '[]'::jsonb)
                 from (select * from public.channel_errors where org_id = p_org and resolved_at is null
                        order by last_at desc limit 30) e));
end;
$$;

-- ---------------------------------------------------------------------------------------------------------------
-- 11. Grants
-- ---------------------------------------------------------------------------------------------------------------
do $$
declare
  f text;
begin
  foreach f in array array[
    '_inbox_member(uuid, text)', 'inbox_media_begin(uuid, uuid, uuid, text, text, text)', 'inbox_media_sent(uuid, text)',
    'meta_person(uuid, jsonb)', '_ai_agent_cfg()', '_ai_agent_period(uuid)', 'ai_agent_quota(uuid)',
    'ai_agent_run_add(jsonb)', '_ai_job_wake(uuid)', '_ai_job_add(uuid, text, uuid, uuid, interval)',
    'ai_kb_file_add(uuid, uuid, uuid, text, text, text, integer, text)', 'ai_kb_chunks_put(uuid, jsonb, text)',
    'ai_kb_search(uuid, text, integer)', 'ai_job_claim(uuid, integer)', 'ai_job_done(uuid, text, boolean)',
    '_ai_agent_on_message()', 'ai_agent_facts(uuid, public.ai_agent_settings)', 'ai_agent_context(uuid)',
    'ai_agent_test_context(uuid)', 'ai_agent_slots(uuid, uuid, uuid, uuid, date)',
    'ai_agent_book(uuid, uuid, jsonb, text, boolean)', 'ai_agent_handover(uuid, text, boolean)',
    'ai_agent_reply_begin(uuid, uuid, text)', 'ai_agent_reply_end(uuid, boolean)', 'ai_followup_enqueue()',
    'meta_platform_tick()'] loop
    execute format('revoke all on function public.%s from public, anon, authenticated', f);
    execute format('grant execute on function public.%s to service_role', f);
  end loop;
  foreach f in array array[
    'inbox_assign(uuid, uuid)', 'inbox_note_add(uuid, uuid, text)', 'inbox_note_delete(uuid)',
    'quick_reply_save(uuid, uuid, text, text, text, integer)', 'quick_reply_delete(uuid)', 'inbox_ai_set(uuid, text)',
    'ai_agent_usage_now(uuid)', 'ai_agent_settings_save(uuid, jsonb)', 'ai_kb_save(uuid, uuid, text, text, text)',
    'ai_kb_delete(uuid)', 'platform_agent_get(date)', 'platform_agent_set(jsonb)',
    'platform_agent_quota_set(uuid, jsonb)', 'platform_agent_clinic(uuid)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated, service_role', f);
  end loop;
end $$;
