-- Platform AI control (owner request 2026-12): one place in the admin console to write the rules, set the parameters and
-- give knowledge files to (1) "Bo", the website assistant (site-chat) and (2) the clinics' AI agent (ai-agent).
-- Additive only. New tables have RLS on and NO client policy: only the Edge Functions (service role) reach them.
--   * site_chat_settings gets persona / rules / greeting / toggles / model / temperature / length / history / per-minute cap.
--   * site_chat_files: knowledge files for Bo (the text; the original sits in Cloudflare R2 under
--     platform/site-chat-knowledge/, never in Supabase Storage).
--   * ai_agent_platform: platform guidance and default parameters of the clinics' agent; ai_agent_clinic_override: per-clinic
--     switch / model / parameters set by the platform.
--   * platform_ai_versions: every change of either side, with who and when, restorable.
--   * ai_agent_gate: honours the per-clinic switch and an optional daily reply cap.

-- 1. Bo settings --------------------------------------------------------------------------------------------------
alter table public.site_chat_settings
  add column if not exists persona text not null default
    'Personality: you are friendly, upbeat and a little playful, like a helpful colleague at the clinic''s front desk who genuinely enjoys the question. Greet people warmly, use their name once they give it, react to what they said before answering, and a light, kind joke is welcome now and then. Never sarcastic, never pushy, never robotic or corporate.'
    check (char_length(persona) <= 3000),
  add column if not exists always_rules text not null default '' check (char_length(always_rules) <= 2000),
  add column if not exists never_rules text not null default '' check (char_length(never_rules) <= 2000),
  add column if not exists greeting text not null default '' check (char_length(greeting) <= 300),
  add column if not exists reply_in_visitor_language boolean not null default true,
  add column if not exists offer_demo boolean not null default true,
  add column if not exists collect_leads boolean not null default true,
  add column if not exists allow_emoji boolean not null default true,
  add column if not exists model text check (model is null or model ~ '^[a-z0-9][a-z0-9.\-]{2,79}$'),
  add column if not exists temperature numeric(3, 2) not null default 0.4 check (temperature between 0 and 1.2),
  add column if not exists max_tokens integer not null default 800 check (max_tokens between 100 and 2000),
  add column if not exists history_limit integer not null default 12 check (history_limit between 2 and 20),
  add column if not exists per_minute_cap integer not null default 8 check (per_minute_cap between 1 and 60),
  add column if not exists version integer not null default 1;

-- 2. Version history of both panels -----------------------------------------------------------------------------------
create table if not exists public.platform_ai_versions (
  id         uuid primary key default gen_random_uuid(),
  scope      text not null check (scope in ('bo', 'agent')),
  version    integer not null,
  snapshot   jsonb not null,
  note       text check (note is null or char_length(note) <= 200),
  changed_by uuid,
  changed_at timestamptz not null default now(),
  unique (scope, version)
);

-- 3. Bo knowledge files -----------------------------------------------------------------------------------------------
create table if not exists public.site_chat_files (
  id         uuid primary key default gen_random_uuid(),
  name       text not null check (char_length(btrim(name)) between 1 and 200),
  kind       text not null default 'file' check (kind in ('file', 'url')),
  mime       text check (mime is null or char_length(mime) <= 100),
  bytes      integer not null default 0 check (bytes >= 0),
  r2_key     text check (r2_key is null or r2_key like 'platform/site-chat-knowledge/%'),
  source_url text check (source_url is null or char_length(source_url) <= 500),
  content    text not null default '' check (char_length(content) <= 300000),
  chars      integer not null default 0,
  enabled    boolean not null default true,
  status     text not null default 'ready' check (status in ('ready', 'failed')),
  error      text check (error is null or char_length(error) <= 120),
  created_by uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 4. Clinic agent: platform guidance + defaults, per-clinic override ---------------------------------------------------
create table if not exists public.ai_agent_platform (
  id          smallint primary key default 1 check (id = 1),
  guidance    text not null default '' check (char_length(guidance) <= 3000),
  temperature numeric(3, 2) not null default 0.3 check (temperature between 0 and 1.2),
  max_tokens  integer not null default 400 check (max_tokens between 100 and 1500),
  defaults    jsonb not null default '{}'::jsonb check (jsonb_typeof(defaults) = 'object' and octet_length(defaults::text) <= 1000),
  version     integer not null default 1,
  updated_by  uuid,
  updated_at  timestamptz not null default now()
);
insert into public.ai_agent_platform (id) values (1) on conflict do nothing;

create table if not exists public.ai_agent_clinic_override (
  org_id           uuid primary key references public.organizations (id) on delete cascade,
  force_off        boolean not null default false,
  force_off_reason text check (force_off_reason is null or char_length(force_off_reason) <= 200),
  model            text check (model is null or model ~ '^[a-z0-9][a-z0-9.\-]{2,79}$'),
  temperature      numeric(3, 2) check (temperature is null or temperature between 0 and 1.2),
  max_tokens       integer check (max_tokens is null or max_tokens between 100 and 1500),
  updated_by       uuid,
  updated_at       timestamptz not null default now()
);

alter table public.platform_ai_versions enable row level security;
alter table public.site_chat_files enable row level security;
alter table public.ai_agent_platform enable row level security;
alter table public.ai_agent_clinic_override enable row level security;
revoke all on table public.platform_ai_versions, public.site_chat_files, public.ai_agent_platform,
  public.ai_agent_clinic_override from anon, authenticated;

-- 5. Bo: save / restore with a version row and an audit row, in one transaction ---------------------------------------------
create or replace function public._bo_snapshot()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'enabled', s.enabled, 'system_knowledge', s.system_knowledge, 'daily_message_cap', s.daily_message_cap,
    'per_session_cap', s.per_session_cap, 'notify_email', s.notify_email, 'persona', s.persona,
    'always_rules', s.always_rules, 'never_rules', s.never_rules, 'greeting', s.greeting,
    'reply_in_visitor_language', s.reply_in_visitor_language, 'offer_demo', s.offer_demo,
    'collect_leads', s.collect_leads, 'allow_emoji', s.allow_emoji, 'model', s.model, 'temperature', s.temperature,
    'max_tokens', s.max_tokens, 'history_limit', s.history_limit, 'per_minute_cap', s.per_minute_cap)
  from public.site_chat_settings s where s.id = 1
$$;

create or replace function public.site_chat_settings_apply(p_admin uuid, p jsonb, p_note text)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_ver integer;
begin
  if jsonb_typeof(p) is distinct from 'object' then raise exception 'invalid_input' using errcode = 'P0001'; end if;
  update public.site_chat_settings s set
    enabled = coalesce((p ->> 'enabled')::boolean, s.enabled),
    system_knowledge = coalesce(p ->> 'system_knowledge', s.system_knowledge),
    daily_message_cap = coalesce((p ->> 'daily_message_cap')::int, s.daily_message_cap),
    per_session_cap = coalesce((p ->> 'per_session_cap')::int, s.per_session_cap),
    notify_email = case when p ? 'notify_email' then nullif(btrim(p ->> 'notify_email'), '') else s.notify_email end,
    persona = coalesce(p ->> 'persona', s.persona),
    always_rules = coalesce(p ->> 'always_rules', s.always_rules),
    never_rules = coalesce(p ->> 'never_rules', s.never_rules),
    greeting = coalesce(p ->> 'greeting', s.greeting),
    reply_in_visitor_language = coalesce((p ->> 'reply_in_visitor_language')::boolean, s.reply_in_visitor_language),
    offer_demo = coalesce((p ->> 'offer_demo')::boolean, s.offer_demo),
    collect_leads = coalesce((p ->> 'collect_leads')::boolean, s.collect_leads),
    allow_emoji = coalesce((p ->> 'allow_emoji')::boolean, s.allow_emoji),
    model = case when p ? 'model' then nullif(btrim(p ->> 'model'), '') else s.model end,
    temperature = coalesce((p ->> 'temperature')::numeric, s.temperature),
    max_tokens = coalesce((p ->> 'max_tokens')::int, s.max_tokens),
    history_limit = coalesce((p ->> 'history_limit')::int, s.history_limit),
    per_minute_cap = coalesce((p ->> 'per_minute_cap')::int, s.per_minute_cap),
    version = s.version + 1, updated_at = now()
   where s.id = 1
  returning s.version into v_ver;
  if v_ver is null then raise exception 'not_found' using errcode = 'P0001'; end if;
  insert into public.platform_ai_versions (scope, version, snapshot, note, changed_by)
  values ('bo', v_ver, public._bo_snapshot(), left(p_note, 200), p_admin);
  delete from public.platform_ai_versions where scope = 'bo' and version <= v_ver - 100;
  insert into public.platform_audit (admin_id, action, detail)
  values (p_admin, 'bo_settings_set', jsonb_build_object('version', v_ver, 'note', left(p_note, 200)));
  return v_ver;
end;
$$;

create or replace function public.site_chat_settings_restore(p_admin uuid, p_version integer)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_snap jsonb;
begin
  select v.snapshot into v_snap from public.platform_ai_versions v where v.scope = 'bo' and v.version = p_version;
  if v_snap is null then raise exception 'not_found' using errcode = 'P0001'; end if;
  return public.site_chat_settings_apply(p_admin, v_snap, 'restored from version ' || p_version);
end;
$$;

-- Baseline version of what exists now.
insert into public.platform_ai_versions (scope, version, snapshot, note)
select 'bo', s.version, public._bo_snapshot(), 'before the control panel' from public.site_chat_settings s where s.id = 1
on conflict do nothing;

-- 6. Clinic agent: platform settings (guidance, defaults, kill switch, quota defaults) ----------------------------------------
create or replace function public._agent_snapshot()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('guidance', a.guidance, 'temperature', a.temperature, 'max_tokens', a.max_tokens,
    'defaults', a.defaults, 'enabled', coalesce((c.value ->> 'enabled')::boolean, true),
    'models', coalesce(c.value -> 'models', '{}'::jsonb), 'quota', coalesce(c.value -> 'quota', '{}'::jsonb),
    'test_daily', c.value -> 'test_daily')
  from public.ai_agent_platform a
  left join public.platform_settings c on c.key = 'ai_agent'
  where a.id = 1
$$;

create or replace function public.platform_ai_agent_apply(p_admin uuid, p jsonb, p_note text)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_ver integer;
  v_def jsonb;
  v_cur jsonb;
  v_models jsonb;
  v_quota jsonb;
  k text;
  e record;
begin
  if jsonb_typeof(p) is distinct from 'object' or octet_length(p::text) > 8000 then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  v_def := p -> 'defaults';
  if v_def is not null and (jsonb_typeof(v_def) <> 'object'
     or exists (select 1 from jsonb_object_keys(v_def) x
                 where x not in ('reply_mode', 'handover_after_unknown', 'auto_pause', 'pause_minutes', 'tone', 'dialect'))
     or (v_def ? 'reply_mode' and v_def ->> 'reply_mode' not in ('always', 'schedule', 'outside_hours'))
     or (v_def ? 'handover_after_unknown' and (jsonb_typeof(v_def -> 'handover_after_unknown') <> 'number'
          or (v_def ->> 'handover_after_unknown')::numeric not between 1 and 5))
     or (v_def ? 'auto_pause' and jsonb_typeof(v_def -> 'auto_pause') <> 'boolean')
     or (v_def ? 'pause_minutes' and (jsonb_typeof(v_def -> 'pause_minutes') <> 'number'
          or (v_def ->> 'pause_minutes')::numeric not between 5 and 1440))
     or (v_def ? 'tone' and v_def ->> 'tone' not in ('friendly', 'formal', 'brief'))
     or (v_def ? 'dialect' and v_def ->> 'dialect' not in ('auto', 'egyptian', 'gulf', 'msa', 'english'))) then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  v_models := p -> 'models';
  if v_models is not null then
    if jsonb_typeof(v_models) <> 'object' then raise exception 'invalid_input' using errcode = 'P0001'; end if;
    for e in select * from jsonb_each(v_models) loop
      if e.key not in ('reply', 'smart') or jsonb_typeof(e.value) <> 'string' or e.value #>> '{}' !~ '^[a-z0-9][a-z0-9.\-]{2,79}$' then
        raise exception 'invalid_input' using errcode = 'P0001';
      end if;
    end loop;
  end if;
  v_quota := p -> 'quota';
  if v_quota is not null then
    if jsonb_typeof(v_quota) <> 'object' then raise exception 'invalid_input' using errcode = 'P0001'; end if;
    for e in select * from jsonb_each(v_quota) loop
      if e.key not in ('messages', 'comments', 'warn_pct', 'hard_stop', 'usd_month', 'daily_messages') then
        raise exception 'invalid_input' using errcode = 'P0001';
      end if;
      if e.key = 'hard_stop' then
        if jsonb_typeof(e.value) <> 'boolean' then raise exception 'invalid_input' using errcode = 'P0001'; end if;
      elsif e.value <> 'null'::jsonb and (jsonb_typeof(e.value) <> 'number' or (e.value #>> '{}')::numeric < 0
            or (e.key = 'warn_pct' and (e.value #>> '{}')::numeric not between 1 and 100)) then
        raise exception 'invalid_input' using errcode = 'P0001';
      end if;
    end loop;
  end if;
  if p ? 'test_daily' and (jsonb_typeof(p -> 'test_daily') <> 'number' or (p ->> 'test_daily')::numeric not between 0 and 1000) then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if p ? 'enabled' and jsonb_typeof(p -> 'enabled') <> 'boolean' then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;

  update public.ai_agent_platform a set
    guidance = coalesce(p ->> 'guidance', a.guidance),
    temperature = coalesce((p ->> 'temperature')::numeric, a.temperature),
    max_tokens = coalesce((p ->> 'max_tokens')::int, a.max_tokens),
    defaults = coalesce(v_def, a.defaults),
    version = a.version + 1, updated_by = p_admin, updated_at = now()
   where a.id = 1
  returning a.version into v_ver;

  -- kill switch, models, quota defaults and the test cap live in platform_settings 'ai_agent' (read by _ai_agent_cfg()).
  select coalesce((select c.value from public.platform_settings c where c.key = 'ai_agent'), '{}'::jsonb) into v_cur;
  if p ? 'enabled' then v_cur := v_cur || jsonb_build_object('enabled', p -> 'enabled'); end if;
  if p ? 'test_daily' then v_cur := v_cur || jsonb_build_object('test_daily', p -> 'test_daily'); end if;
  if v_models is not null then
    v_cur := v_cur || jsonb_build_object('models', coalesce(v_cur -> 'models', '{}'::jsonb) || v_models);
  end if;
  if v_quota is not null then
    v_cur := v_cur || jsonb_build_object('quota', coalesce(v_cur -> 'quota', '{}'::jsonb) || v_quota);
  end if;
  insert into public.platform_settings (key, value) values ('ai_agent', v_cur)
  on conflict (key) do update set value = excluded.value, updated_at = now();

  insert into public.platform_ai_versions (scope, version, snapshot, note, changed_by)
  values ('agent', v_ver, public._agent_snapshot(), left(p_note, 200), p_admin);
  delete from public.platform_ai_versions where scope = 'agent' and version <= v_ver - 100;
  insert into public.platform_audit (admin_id, action, detail)
  values (p_admin, 'agent_platform_set', jsonb_build_object('version', v_ver, 'note', left(p_note, 200),
          'enabled', p -> 'enabled'));
  return v_ver;
end;
$$;

create or replace function public.platform_ai_agent_restore(p_admin uuid, p_version integer)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_snap jsonb;
begin
  select v.snapshot into v_snap from public.platform_ai_versions v where v.scope = 'agent' and v.version = p_version;
  if v_snap is null then raise exception 'not_found' using errcode = 'P0001'; end if;
  -- an unset test cap is stored as null: leave it out of the payload (the other nulls mean "use the default").
  if v_snap -> 'test_daily' is null or v_snap -> 'test_daily' = 'null'::jsonb then v_snap := v_snap - 'test_daily'; end if;
  return public.platform_ai_agent_apply(p_admin, v_snap, 'restored from version ' || p_version);
end;
$$;

insert into public.platform_ai_versions (scope, version, snapshot, note)
select 'agent', a.version, public._agent_snapshot(), 'before the control panel' from public.ai_agent_platform a where a.id = 1
on conflict do nothing;

-- 7. Per-clinic override (switch, model, parameters, quota) -----------------------------------------------------------------
create or replace function public.platform_ai_clinic_apply(p_admin uuid, p_org uuid, p jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  if jsonb_typeof(p) is distinct from 'object' or not exists (select 1 from public.organizations o where o.id = p_org) then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  insert into public.ai_agent_clinic_override as o (org_id, force_off, force_off_reason, model, temperature, max_tokens, updated_by)
  values (p_org, coalesce((p ->> 'force_off')::boolean, false), nullif(left(p ->> 'force_off_reason', 200), ''),
          nullif(btrim(p ->> 'model'), ''), (p ->> 'temperature')::numeric, (p ->> 'max_tokens')::int, p_admin)
  on conflict (org_id) do update set
    force_off = case when p ? 'force_off' then (p ->> 'force_off')::boolean else o.force_off end,
    force_off_reason = case when p ? 'force_off_reason' then nullif(left(p ->> 'force_off_reason', 200), '') else o.force_off_reason end,
    model = case when p ? 'model' then nullif(btrim(p ->> 'model'), '') else o.model end,
    temperature = case when p ? 'temperature' then (p ->> 'temperature')::numeric else o.temperature end,
    max_tokens = case when p ? 'max_tokens' then (p ->> 'max_tokens')::int else o.max_tokens end,
    updated_by = p_admin, updated_at = now();
  if p ? 'quota_messages' or p ? 'quota_comments' then
    insert into public.ai_agent_quotas as q (org_id, messages, comments, set_by)
    values (p_org, nullif(p ->> 'quota_messages', '')::int, nullif(p ->> 'quota_comments', '')::int, p_admin)
    on conflict (org_id) do update set
      messages = case when p ? 'quota_messages' then nullif(p ->> 'quota_messages', '')::int else q.messages end,
      comments = case when p ? 'quota_comments' then nullif(p ->> 'quota_comments', '')::int else q.comments end,
      set_by = p_admin, updated_at = now();
    update public.ai_agent_usage set stopped_at = null, warned_at = null
     where org_id = p_org and period = public._ai_agent_period(p_org);
  end if;
  insert into public.platform_audit (admin_id, action, org_id, detail)
  values (p_admin, 'agent_clinic_set', p_org, p - 'force_off_reason');
  return (select to_jsonb(x) from public.ai_agent_clinic_override x where x.org_id = p_org);
end;
$$;

-- What ai-agent needs per reply: platform guidance and parameters, with the clinic's override on top.
create or replace function public.ai_agent_platform_for(p_org uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('guidance', a.guidance,
    'temperature', coalesce(o.temperature, a.temperature), 'max_tokens', coalesce(o.max_tokens, a.max_tokens),
    'model', o.model, 'force_off', coalesce(o.force_off, false))
  from public.ai_agent_platform a left join public.ai_agent_clinic_override o on o.org_id = p_org
  where a.id = 1
$$;

-- Clinics with their agent state for the console list.
create or replace function public.platform_ai_clinics(p_period date)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(to_jsonb(x) order by x.cost_usd_micro desc, x.name), '[]'::jsonb) from (
    select o.id as org_id, o.name, coalesce(s.enabled, false) as agent_on, coalesce(v.force_off, false) as force_off,
           v.force_off_reason, v.model, v.temperature, v.max_tokens,
           coalesce(u.messages, 0) as messages, coalesce(u.comments, 0) as comments,
           coalesce(u.cost_usd_micro, 0) as cost_usd_micro,
           q.messages as quota_messages, q.comments as quota_comments, u.stopped_at,
           (select r.at from public.ai_agent_runs r where r.org_id = o.id and r.outcome in ('error', 'busy')
             order by r.at desc limit 1) as last_error_at,
           (select r.outcome from public.ai_agent_runs r where r.org_id = o.id and r.outcome in ('error', 'busy')
             order by r.at desc limit 1) as last_error
      from public.organizations o
      left join public.ai_agent_settings s on s.org_id = o.id
      left join public.ai_agent_clinic_override v on v.org_id = o.id
      left join public.ai_agent_usage u on u.org_id = o.id and u.period = date_trunc('month', coalesce(p_period, now()::date))::date
      left join public.ai_agent_quotas q on q.org_id = o.id
     where s.id is not null or v.org_id is not null or u.id is not null or q.id is not null
     limit 500) x
$$;

-- 8. Gate: per-clinic switch and an optional daily reply cap --------------------------------------------------------------------
create or replace function public.ai_agent_gate(p_org uuid, p_kind text)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  cfg jsonb := public._ai_agent_cfg();
  q jsonb;
  v_cap bigint;
  v_cost bigint;
  v_daily numeric := nullif(cfg -> 'quota' ->> 'daily_messages', '')::numeric;
begin
  if coalesce((cfg ->> 'enabled')::boolean, true) is false then
    return 'off';
  end if;
  if exists (select 1 from public.ai_agent_clinic_override o where o.org_id = p_org and o.force_off) then
    return 'off';
  end if;
  select coalesce(x.usd_cap_micro, nullif(cfg -> 'quota' ->> 'usd_month', '')::numeric * 1000000)::bigint into v_cap
    from (select 1) o left join public.ai_agent_quotas x on x.org_id = p_org;
  v_cap := coalesce(v_cap, 25000000);
  select coalesce(u.cost_usd_micro, 0) into v_cost from public.ai_agent_usage u
   where u.org_id = p_org and u.period = public._ai_agent_period(p_org);
  if coalesce(v_cost, 0) >= v_cap then
    return 'usd_cap';
  end if;
  q := public.ai_agent_quota(p_org);
  if p_kind in ('message', 'followup') and q -> 'messages' ->> 'verdict' = 'stop' then
    return 'quota';
  end if;
  if p_kind in ('message', 'followup') and v_daily is not null and v_daily > 0
     and (select count(*) from public.ai_agent_runs r
           where r.org_id = p_org and r.kind in ('message', 'followup') and r.billable
             and r.at > now() - interval '1 day') >= v_daily then
    return 'daily_cap';
  end if;
  if p_kind = 'comments' and q -> 'comments' ->> 'verdict' = 'stop' then
    return 'quota';
  end if;
  if p_kind = 'comments' and (select coalesce(sum(r.calls), 0) from public.ai_agent_runs r
                                where r.org_id = p_org and r.kind = 'comment' and r.at > now() - interval '1 day') >= 300 then
    return 'daily_cap';
  end if;
  if p_kind = 'kb_extract' and (select count(*) from public.ai_agent_runs r
                                  where r.org_id = p_org and r.kind = 'kb_extract' and r.at > now() - interval '1 day') >= 20 then
    return 'daily_cap';
  end if;
  return 'ok';
end;
$$;

-- 9. New clinics start from the platform defaults (hand-over, working-hours behaviour, tone) -----------------------------------
create or replace function public._ai_agent_apply_defaults()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  d jsonb := coalesce((select a.defaults from public.ai_agent_platform a where a.id = 1), '{}'::jsonb);
begin
  if d ? 'reply_mode' then new.reply_mode := d ->> 'reply_mode'; end if;
  if d ? 'handover_after_unknown' then new.handover_after_unknown := (d ->> 'handover_after_unknown')::int; end if;
  if d ? 'auto_pause' then new.auto_pause := (d ->> 'auto_pause')::boolean; end if;
  if d ? 'pause_minutes' then new.pause_minutes := (d ->> 'pause_minutes')::int; end if;
  if d ? 'tone' then new.tone := d ->> 'tone'; end if;
  if d ? 'dialect' then new.dialect := d ->> 'dialect'; end if;
  return new;
end;
$$;
drop trigger if exists ai_agent_settings_defaults on public.ai_agent_settings;
create trigger ai_agent_settings_defaults before insert on public.ai_agent_settings
  for each row execute function public._ai_agent_apply_defaults();

-- 10. Grants: service role only -----------------------------------------------------------------------------------------------
do $$
declare
  f text;
begin
  foreach f in array array[
    'public._bo_snapshot()', 'public.site_chat_settings_apply(uuid, jsonb, text)',
    'public.site_chat_settings_restore(uuid, integer)', 'public._agent_snapshot()',
    'public.platform_ai_agent_apply(uuid, jsonb, text)', 'public.platform_ai_agent_restore(uuid, integer)',
    'public.platform_ai_clinic_apply(uuid, uuid, jsonb)', 'public.ai_agent_platform_for(uuid)',
    'public.platform_ai_clinics(date)', 'public._ai_agent_apply_defaults()'] loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
    execute format('grant execute on function %s to service_role', f);
  end loop;
end $$;
