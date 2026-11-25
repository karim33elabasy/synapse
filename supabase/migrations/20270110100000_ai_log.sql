-- AI call log and the clinic's own AI rating switch (owner's decision 2026-11-25, specs/017 decision 13, research
-- R31; docs/SUPABASE.md Slice 017 "AI call log").
--
-- A. The Gemini log: one generic table for every call Synapse makes to Gemini ("joker" table; rating is the first
--    purpose). The owner wants everything kept for evaluation, nothing removed:
--      public.ai_calls        purpose ('conversation_rating', later others), subject_kind + subject_ids (the
--                             conversations of a rating batch, GIN-indexed) and org_ids (the clinics, GIN-indexed),
--                             model, item_count, source (the ORIGINAL data in full: for rating the claimed
--                             conversations with their real messages — id, direction, kind, text, time — the names
--                             that were removed and the clinic's service list), request (exactly the body sent to
--                             Gemini: system instruction, user text, generation config; the key travels in a header and
--                             is never in it), response (Gemini's full raw answer, or the error body), http_status,
--                             outcome (ok | refused | bad_json | throttled | overloaded | error), latency_ms, tokens
--                             in / out / thinking, meta (purpose-specific: for rating the label → conversation map, the
--                             parsed results, Rate now).
--                             Retention: kept at least one year (retention_until = created_at + 1 year). Nothing deletes
--                             rows automatically; a later admin "data center" (separate spec) lists rows past
--                             retention for a manual hard delete, soft delete (deleted_at) or archive to Cloudflare R2
--                             (archived_at, archive_ref). Server only: RLS on, no policy, revoked from anon and
--                             authenticated; read through the platform functions below.
--      public.ai_call_reviews a reviewer's hand grade of one conversation of a call (grade, service, note, the
--                             platform admin, when); one per call and conversation, changed by writing it again.
--    ai_settings.log_calls (default true) switches the writing off. ai_call_log (service role) writes one row and
--    never raises (ai-rate calls it after every Gemini call, errors included, and ignores any failure).
--    Platform admins only (_platform_need, through platform-admin): ai_calls_list, ai_call_get, ai_review_set,
--    ai_agreement (AI grade against the reviewer's grade per model, overall and per grade, with counts; also the
--    service). platform_ai_set learns log_calls.
--    ai_claim_batch's messages now carry their id and time (positions 4 and 5; ai-rate's cleaning reads only the
--    first three), so the log keeps the exact source messages.
-- B. The clinic's own switch, under the platform: rating runs for a clinic only when ai_settings.enabled, the
--    platform's "ai" switch (app_config global and clinic rows, _engine_switch_on) and the clinic's
--    engagement_settings.ai_rating (Settings › Temperature, tags.manage, merge_row, last writer wins by field time)
--    are all on (_ai_rating_on). ai_mark reads the clinic's switch (off: nothing waits for the AI); _engine_ai_due,
--    ai_claim_batch and engine_rate_now read _ai_rating_on. engagement_settings.ai_platform_on is a read-only mirror
--    of the platform side the devices cannot read (ai_settings.enabled with a key), kept by a trigger, so the app can
--    show the clinic's switch off and disabled when Synapse has the feature off. Turning the clinic's switch off
--    takes its conversations out of the queue; on again re-runs the selection over the last 30 days.
--    The audit row of the clinic's switch needs audit_log's checks extended (a constraint rebuild): that part is in
--    20270110100100_ai_log_audit.sql, applied after review.
-- Live functions are patched at exact anchors read from their live definitions (marker "(ai_log)"); an anchor not
-- found exactly once raises. Nothing is dropped, deleted or truncated here.

-- 1. Settings.
alter table public.ai_settings add column if not exists log_calls boolean not null default true;
alter table public.engagement_settings add column if not exists ai_rating boolean not null default true;
alter table public.engagement_settings add column if not exists ai_platform_on boolean not null default false;

-- 2. The log.
create table if not exists public.ai_calls (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  purpose text not null check (purpose ~ '^[a-z][a-z0-9_]{2,39}$'),
  subject_kind text check (subject_kind is null or subject_kind ~ '^[a-z][a-z0-9_]{2,39}$'),
  subject_ids uuid[] not null default '{}',
  org_ids uuid[] not null default '{}',
  model text not null check (char_length(model) between 1 and 80),
  item_count int not null default 0 check (item_count >= 0),
  source jsonb not null default '{}'::jsonb,
  request jsonb not null default '{}'::jsonb,
  response jsonb,
  http_status int,
  outcome text not null check (outcome in ('ok', 'refused', 'bad_json', 'throttled', 'overloaded', 'error')),
  latency_ms int check (latency_ms is null or latency_ms >= 0),
  tokens_in int,
  tokens_out int,
  tokens_thinking int,
  meta jsonb not null default '{}'::jsonb,
  retention_until timestamptz not null default (now() + interval '1 year'),
  deleted_at timestamptz,
  archived_at timestamptz,
  archive_ref text check (archive_ref is null or char_length(archive_ref) <= 500)
);
create index if not exists ai_calls_created_idx on public.ai_calls (created_at desc);
create index if not exists ai_calls_purpose_idx on public.ai_calls (purpose, created_at desc);
create index if not exists ai_calls_subjects_idx on public.ai_calls using gin (subject_ids);
create index if not exists ai_calls_orgs_idx on public.ai_calls using gin (org_ids);
create index if not exists ai_calls_retention_idx on public.ai_calls (retention_until) where deleted_at is null;
alter table public.ai_calls enable row level security;
revoke all on table public.ai_calls from anon, authenticated;

create table if not exists public.ai_call_reviews (
  id uuid primary key default gen_random_uuid(),
  call_id uuid not null references public.ai_calls (id),
  subject_id uuid not null,
  label text not null check (char_length(label) between 1 and 20),
  grade text not null check (grade in ('hot', 'warm', 'cold')),
  service text check (service is null or char_length(service) between 1 and 40),
  note text check (note is null or char_length(note) <= 500),
  reviewer_id uuid,
  reviewed_at timestamptz not null default now(),
  unique (call_id, subject_id)
);
create index if not exists ai_call_reviews_subject_idx on public.ai_call_reviews (subject_id);
alter table public.ai_call_reviews enable row level security;
revoke all on table public.ai_call_reviews from anon, authenticated;

-- One call, written by ai-rate (service role). Answers the row's id, or null when logging is off or the row is not
-- valid; never raises, so a log problem never touches the rating.
create or replace function public.ai_call_log(p_call jsonb)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v jsonb := coalesce(p_call, '{}'::jsonb);
  v_id uuid;
begin
  if not coalesce((select a.log_calls from public.ai_settings a where a.id = 1), true) then
    return null;
  end if;
  insert into public.ai_calls (purpose, subject_kind, subject_ids, org_ids, model, item_count, source, request, response,
                               http_status, outcome, latency_ms, tokens_in, tokens_out, tokens_thinking, meta)
  values (v ->> 'purpose', nullif(v ->> 'subject_kind', ''),
          coalesce((select array_agg(distinct x::uuid) from jsonb_array_elements_text(
                      case when jsonb_typeof(v -> 'subject_ids') = 'array' then v -> 'subject_ids' else '[]' end) x), '{}'),
          coalesce((select array_agg(distinct x::uuid) from jsonb_array_elements_text(
                      case when jsonb_typeof(v -> 'org_ids') = 'array' then v -> 'org_ids' else '[]' end) x), '{}'),
          left(coalesce(v ->> 'model', ''), 80), greatest(coalesce((v ->> 'item_count')::int, 0), 0),
          coalesce(v -> 'source', '{}'::jsonb), coalesce(v -> 'request', '{}'::jsonb), v -> 'response',
          (v ->> 'http_status')::int, v ->> 'outcome', greatest((v ->> 'latency_ms')::int, 0),
          (v ->> 'tokens_in')::int, (v ->> 'tokens_out')::int, (v ->> 'tokens_thinking')::int,
          coalesce(v -> 'meta', '{}'::jsonb))
  returning id into v_id;
  return v_id;
exception when others then
  if not exists (select 1 from public.platform_audit a where a.action = 'ai_log_failed' and a.at > now() - interval '1 hour') then
    insert into public.platform_audit (admin_id, action, org_id, detail)
    values (null, 'ai_log_failed', null, jsonb_build_object('sqlstate', sqlstate, 'message', left(sqlerrm, 300)));
  end if;
  return null;
end;
$$;
revoke all on function public.ai_call_log(jsonb) from public, anon, authenticated;

-- The AI's result for one label of a call (rating: meta.results, the parsed answer).
create or replace function public._ai_call_result(p_meta jsonb, p_label text)
returns jsonb
language sql
immutable
security definer
set search_path = ''
as $$
  select x from jsonb_array_elements(case when jsonb_typeof(p_meta -> 'results') = 'array' then p_meta -> 'results'
                                          else '[]'::jsonb end) x
   where x ->> 'id' = p_label
   limit 1
$$;
revoke all on function public._ai_call_result(jsonb, text) from public, anon, authenticated;

-- The list for the admin console's AI log, newest first: filters clinic, purpose, outcome, model, UTC days from/to,
-- reviewed (true: every conversation of the call has a hand grade; false: at least one has none); p_before pages.
create or replace function public.ai_calls_list(p_org uuid default null, p_outcome text default null,
                                                p_from date default null, p_to date default null,
                                                p_reviewed boolean default null, p_purpose text default null,
                                                p_model text default null, p_before timestamptz default null,
                                                p_limit int default 50)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public._platform_need(null, false);
  return coalesce((select jsonb_agg(q.j order by q.created_at desc) from (
    select c.created_at, jsonb_build_object(
             'id', c.id, 'created_at', c.created_at, 'purpose', c.purpose, 'model', c.model, 'outcome', c.outcome,
             'http_status', c.http_status, 'latency_ms', c.latency_ms, 'tokens_in', c.tokens_in,
             'tokens_out', c.tokens_out, 'tokens_thinking', c.tokens_thinking, 'item_count', c.item_count,
             'org_ids', to_jsonb(c.org_ids), 'rate_now', coalesce((c.meta ->> 'rate_now')::boolean, false),
             'clinics', (select coalesce(jsonb_agg(o.name order by o.name), '[]'::jsonb) from public.organizations o
                          where o.id = any (c.org_ids)),
             'subjects', cardinality(c.subject_ids),
             'reviewed', (select count(*) from public.ai_call_reviews r where r.call_id = c.id),
             'retention_until', c.retention_until, 'archived_at', c.archived_at) as j
      from public.ai_calls c
     where c.deleted_at is null
       and (p_org is null or c.org_ids @> array[p_org])
       and (p_outcome is null or c.outcome = p_outcome)
       and (p_purpose is null or c.purpose = p_purpose)
       and (p_model is null or c.model = p_model)
       and (p_from is null or c.created_at >= p_from::timestamp at time zone 'UTC')
       and (p_to is null or c.created_at < (p_to + 1)::timestamp at time zone 'UTC')
       and (p_before is null or c.created_at < p_before)
       and (p_reviewed is null
            or p_reviewed = ((select count(*) from public.ai_call_reviews r where r.call_id = c.id)
                             >= greatest(cardinality(c.subject_ids), 1)))
     order by c.created_at desc
     limit least(greatest(coalesce(p_limit, 50), 1), 200)) q), '[]'::jsonb);
end;
$$;
revoke all on function public.ai_calls_list(uuid, text, date, date, boolean, text, text, timestamptz, int) from public, anon;
grant execute on function public.ai_calls_list(uuid, text, date, date, boolean, text, text, timestamptz, int) to authenticated;

-- One call in full, with each conversation side by side: what it was (source), what left (the cleaned line sent),
-- what the AI said, and the reviewer's grade.
create or replace function public.ai_call_get(p_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  c public.ai_calls;
begin
  perform public._platform_need(null, false);
  select * into c from public.ai_calls where id = p_id and deleted_at is null;
  if c.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  return to_jsonb(c) || jsonb_build_object(
    'clinics', (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'name', o.name) order by o.name), '[]'::jsonb)
                  from public.organizations o where o.id = any (c.org_ids)),
    'items', (select coalesce(jsonb_agg(jsonb_build_object(
                'label', i ->> 'label',
                'conversation_id', i ->> 'conversation_id',
                'org_id', i ->> 'org_id',
                'source', (select x from jsonb_array_elements(case when jsonb_typeof(c.source -> 'items') = 'array'
                                                                  then c.source -> 'items' else '[]'::jsonb end) x
                            where x ->> 'label' = i ->> 'label' limit 1),
                'sent', (select x from jsonb_array_elements(case when jsonb_typeof(c.meta -> 'sent') = 'array'
                                                                then c.meta -> 'sent' else '[]'::jsonb end) x
                          where x ->> 'id' = i ->> 'label' limit 1),
                'ai', public._ai_call_result(c.meta, i ->> 'label'),
                'review', (select to_jsonb(r) - 'call_id' from public.ai_call_reviews r
                            where r.call_id = c.id and r.subject_id::text = i ->> 'conversation_id'))
                order by t.n), '[]'::jsonb)
                from jsonb_array_elements(case when jsonb_typeof(c.meta -> 'items') = 'array' then c.meta -> 'items'
                                               else '[]'::jsonb end) with ordinality as t(i, n)));
end;
$$;
revoke all on function public.ai_call_get(uuid) from public, anon;
grant execute on function public.ai_call_get(uuid) to authenticated;

-- A reviewer's hand grade of one conversation of a call (written again to change it). p_service: a service key of
-- the call's list (s1…), general_checkup or unclear, or null.
create or replace function public.ai_review_set(p_call uuid, p_conversation uuid, p_grade text,
                                                p_service text default null, p_note text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := public._platform_need(null, false);
  c public.ai_calls;
  v_label text;
  r public.ai_call_reviews;
begin
  select * into c from public.ai_calls where id = p_call and deleted_at is null;
  if c.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  select i ->> 'label' into v_label
    from jsonb_array_elements(case when jsonb_typeof(c.meta -> 'items') = 'array' then c.meta -> 'items'
                                   else '[]'::jsonb end) i
   where i ->> 'conversation_id' = p_conversation::text
   limit 1;
  if v_label is null or p_grade is null or p_grade not in ('hot', 'warm', 'cold')
     or (p_service is not null and p_service not in ('general_checkup', 'unclear')
         and not exists (select 1 from jsonb_array_elements(case when jsonb_typeof(c.source -> 'services') = 'array'
                                                                 then c.source -> 'services' else '[]'::jsonb end) s
                          where s ->> 'key' = p_service)) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  insert into public.ai_call_reviews (call_id, subject_id, label, grade, service, note, reviewer_id, reviewed_at)
  values (c.id, p_conversation, v_label, p_grade, p_service, nullif(btrim(left(coalesce(p_note, ''), 500)), ''),
          v_actor, now())
  on conflict (call_id, subject_id) do update set grade = excluded.grade, service = excluded.service,
    note = excluded.note, reviewer_id = excluded.reviewer_id, reviewed_at = excluded.reviewed_at
  returning * into r;
  return to_jsonb(r);
end;
$$;
revoke all on function public.ai_review_set(uuid, uuid, text, text, text) from public, anon;
grant execute on function public.ai_review_set(uuid, uuid, text, text, text) to authenticated;

-- Agreement between the AI's grade and the reviewer's, per model and for all models ("all"): reviewed, with an AI
-- result, agreeing, percent; per reviewer grade the same; and the service (when the reviewer picked one).
create or replace function public.ai_agreement(p_from date default null, p_to date default null, p_org uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public._platform_need(null, false);
  return coalesce((
    with r as (
      select c.model, v.grade as human, v.service as human_service,
             public._ai_call_result(c.meta, v.label) ->> 'grade' as ai,
             public._ai_call_result(c.meta, v.label) ->> 'service' as ai_service
        from public.ai_call_reviews v join public.ai_calls c on c.id = v.call_id
       where c.deleted_at is null
         and (p_org is null or c.org_ids @> array[p_org])
         and (p_from is null or c.created_at >= p_from::timestamp at time zone 'UTC')
         and (p_to is null or c.created_at < (p_to + 1)::timestamp at time zone 'UTC')),
    g as (
      select coalesce(r.model, 'all') as model,
             count(*) as reviewed,
             count(*) filter (where r.ai is not null) as n,
             count(*) filter (where r.ai = r.human) as agree,
             count(*) filter (where r.ai is not null and r.human_service is not null) as service_n,
             count(*) filter (where r.human_service is not null and r.ai_service = r.human_service) as service_agree,
             jsonb_build_object(
               'hot', jsonb_build_object('n', count(*) filter (where r.human = 'hot' and r.ai is not null),
                                         'agree', count(*) filter (where r.human = 'hot' and r.ai = 'hot')),
               'warm', jsonb_build_object('n', count(*) filter (where r.human = 'warm' and r.ai is not null),
                                          'agree', count(*) filter (where r.human = 'warm' and r.ai = 'warm')),
               'cold', jsonb_build_object('n', count(*) filter (where r.human = 'cold' and r.ai is not null),
                                          'agree', count(*) filter (where r.human = 'cold' and r.ai = 'cold'))) as by_grade
        from r
       group by grouping sets ((r.model), ()))
    select jsonb_agg(jsonb_build_object('model', g.model, 'reviewed', g.reviewed, 'n', g.n, 'agree', g.agree,
                                        'pct', round(100.0 * g.agree / nullif(g.n, 0), 1),
                                        'service_n', g.service_n, 'service_agree', g.service_agree,
                                        'service_pct', round(100.0 * g.service_agree / nullif(g.service_n, 0), 1),
                                        'by_grade', g.by_grade)
                     order by g.model = 'all', g.model)
      from g), '[]'::jsonb);
end;
$$;
revoke all on function public.ai_agreement(date, date, uuid) from public, anon;
grant execute on function public.ai_agreement(date, date, uuid) to authenticated;

-- platform_ai_set learns the log switch (everything else as 20261220100600).
create or replace function public.platform_ai_set(p_settings jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := public._platform_need(null, false);
  v jsonb := coalesce(p_settings, '{}'::jsonb);
begin
  if jsonb_typeof(v) <> 'object' then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  begin
    update public.ai_settings set
      model = coalesce(nullif(btrim(v ->> 'model'), ''), model),
      daily_requests = coalesce((v ->> 'daily_requests')::int, daily_requests),
      daily_conversations = coalesce((v ->> 'daily_conversations')::int, daily_conversations),
      per_clinic_share = coalesce((v ->> 'per_clinic_share')::smallint, per_clinic_share),
      batch_size = coalesce((v ->> 'batch_size')::smallint, batch_size),
      batch_tokens = coalesce((v ->> 'batch_tokens')::int, batch_tokens),
      rpm = coalesce((v ->> 'rpm')::smallint, rpm),
      rate_now_daily = coalesce((v ->> 'rate_now_daily')::smallint, rate_now_daily),
      enabled = coalesce((v ->> 'enabled')::boolean, enabled),
      log_calls = coalesce((v ->> 'log_calls')::boolean, log_calls),
      paused_until = case when (v ->> 'clear_pause')::boolean then null else paused_until end,
      updated_at = now()
     where id = 1;
  exception when check_violation or invalid_text_representation or numeric_value_out_of_range then
    raise exception 'invalid_value' using errcode = 'P0001';
  end;
  insert into public.platform_audit (admin_id, action, org_id, detail)
  values (v_actor, 'ai_settings_set', null, v - 'key');
end;
$$;
revoke all on function public.platform_ai_set(jsonb) from public, anon;
grant execute on function public.platform_ai_set(jsonb) to authenticated;

-- 3. The clinic's switch under the platform. Server only.
create or replace function public._ai_clinic_on(p_org uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select es.ai_rating from public.engagement_settings es
                    where es.org_id = p_org and es.deleted_at is null
                    order by es.updated_at desc limit 1), true)
$$;
revoke all on function public._ai_clinic_on(uuid) from public, anon, authenticated;

create or replace function public._ai_rating_on(p_org uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public._engine_switch_on(p_org, 'ai') and public._ai_clinic_on(p_org)
$$;
revoke all on function public._ai_rating_on(uuid) from public, anon, authenticated;

-- The platform side the devices read: ai_settings.enabled with a key, mirrored on every clinic's row.
create or replace function public._ai_platform_mirror()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v boolean := new.enabled and new.key_secret_id is not null;
begin
  update public.engagement_settings es set ai_platform_on = v, updated_at = now()
   where es.ai_platform_on is distinct from v;
  return null;
end;
$$;
revoke all on function public._ai_platform_mirror() from public, anon, authenticated;
create or replace trigger ai_settings_platform_mirror after insert or update of enabled, key_secret_id on public.ai_settings
  for each row execute function public._ai_platform_mirror();

create or replace function public._ai_platform_on_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.ai_platform_on := coalesce((select a.enabled and a.key_secret_id is not null from public.ai_settings a
                                   where a.id = 1), false);
  return new;
end;
$$;
revoke all on function public._ai_platform_on_insert() from public, anon, authenticated;
create or replace trigger engagement_settings_ai_platform before insert on public.engagement_settings
  for each row execute function public._ai_platform_on_insert();

-- The clinic turns its switch: off takes its conversations out of the queue; on runs the selection again over the
-- last 30 days (bounded). Never blocks the settings change.
create or replace function public._ai_clinic_switch_changed()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  r record;
begin
  if tg_op = 'UPDATE' and new.ai_rating is not distinct from old.ai_rating then
    return null;
  end if;
  if tg_op = 'INSERT' and new.ai_rating then
    return null;
  end if;
  if not new.ai_rating then
    update public.conversations set needs_rating = false, rating_priority = 1, rating_claim_at = null, updated_at = now()
     where org_id = new.org_id and needs_rating and deleted_at is null;
  else
    for r in select cv.id from public.conversations cv
              where cv.org_id = new.org_id and cv.deleted_at is null and cv.is_recent
                and cv.last_message_at > now() - interval '30 days'
              order by cv.last_message_at desc
              limit 2000
    loop
      perform public._ai_mark_safe(r.id);
    end loop;
  end if;
  return null;
exception when others then
  return null;
end;
$$;
revoke all on function public._ai_clinic_switch_changed() from public, anon, authenticated;
create or replace trigger engagement_settings_ai_rating after insert or update of ai_rating on public.engagement_settings
  for each row execute function public._ai_clinic_switch_changed();

-- Every clinic's row learns the platform side now.
update public.engagement_settings es
   set ai_platform_on = coalesce((select a.enabled and a.key_secret_id is not null from public.ai_settings a where a.id = 1), false),
       updated_at = now()
 where es.ai_platform_on is distinct from coalesce((select a.enabled and a.key_secret_id is not null
                                                     from public.ai_settings a where a.id = 1), false);

-- 4. Anchor patches of live functions.
do $mig$
declare
  f record;
  v_def text;
  v_new text;
  pairs text[];
begin
  for f in
    select * from (values
      ('public.ai_mark(uuid)', array[
        array[$a$  v_needs := not public._ai_excluded(cv.id) and (cv.rated_upto_at is null or v_new > 5);$a$,
              $a$  -- (ai_log) the clinic's own switch (engagement_settings.ai_rating): off, nothing waits for the AI.
  v_needs := not public._ai_excluded(cv.id) and (cv.rated_upto_at is null or v_new > 5)
             and public._ai_clinic_on(cv.org_id);$a$]]),
      ('public._engine_ai_due()', array[
        array[$a$          and public._engine_switch_on(cv.org_id, 'ai')$a$,
              $a$          and public._ai_rating_on(cv.org_id) /* (ai_log) platform switch and the clinic's own */$a$]]),
      ('public.ai_claim_batch(uuid,boolean)', array[
        array[$a$       and public._engine_switch_on(cv2.org_id, 'ai')$a$,
              $a$       and public._ai_rating_on(cv2.org_id) /* (ai_log) platform switch and the clinic's own */$a$],
        array[$a$  elsif not public._engine_switch_on(v_org, 'ai') then$a$,
              $a$  elsif not public._ai_rating_on(v_org) then$a$],
        array[$a$jsonb_agg(jsonb_build_array(m.direction, coalesce(m.body, ''), m.kind) order by m.occurred_at)$a$,
              $a$jsonb_agg(jsonb_build_array(m.direction, coalesce(m.body, ''), m.kind, m.id, m.occurred_at) order by m.occurred_at)$a$]]),
      ('public.engine_rate_now(uuid,uuid)', array[
        array[$a$or not public._engine_switch_on(v_org, 'ai')$a$,
              $a$or not public._ai_rating_on(v_org) /* (ai_log) */$a$]]),
      ('public.merge_row(text,uuid,text,jsonb,timestamp with time zone)', array[
        array[$a$      'does_not_read_after', 'cold_after_days', 'intent_weight', 'hot_min', 'warm_min', 'updated_at', 'device_id']$a$,
              $a$      'does_not_read_after', 'cold_after_days', 'intent_weight', 'hot_min', 'warm_min',
      'ai_rating' /* (ai_log) the clinic's AI rating switch */, 'updated_at', 'device_id']$a$]])
    ) as t(fn, pairs)
  loop
    v_def := pg_get_functiondef(f.fn::regprocedure);
    if v_def like '%(ai_log)%' then
      continue;
    end if;
    v_new := v_def;
    pairs := f.pairs;
    for i in 1 .. array_length(pairs, 1) loop
      if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
        raise exception '% anchor % not found exactly once (ai_log)', f.fn, i;
      end if;
      v_new := replace(v_new, pairs[i][1], pairs[i][2]);
    end loop;
    execute v_new;
  end loop;
end;
$mig$;
