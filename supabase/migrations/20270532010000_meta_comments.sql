-- specs/028 US4: Facebook and Instagram comments. Stored once, replied (publicly / privately) at most once, hidden
-- by rules or by the AI, moderated by hand. Additive only.

create table if not exists public.social_comments (
  id              uuid primary key default gen_random_uuid(),
  org_id          uuid not null references public.organizations (id) on delete cascade,
  connection_id   uuid,
  platform        text not null check (platform in ('facebook', 'instagram')),
  comment_id      text not null check (char_length(comment_id) <= 80),
  post_id         text check (post_id is null or char_length(post_id) <= 80),
  parent_id       text check (parent_id is null or char_length(parent_id) <= 80),
  ad_id           text check (ad_id is null or char_length(ad_id) <= 40),
  from_id         text check (from_id is null or char_length(from_id) <= 64),
  from_name       text check (from_name is null or char_length(from_name) <= 120),
  body            text not null default '' check (char_length(body) <= 4000),
  commented_at    timestamptz not null default now(),
  category        text check (category is null or category in ('question', 'price', 'booking', 'praise', 'complaint',
                                                                'spam', 'abuse', 'other')),
  state           text not null default 'new' check (state in ('new', 'queued', 'replied', 'hidden', 'deleted', 'ignored')),
  reply_text      text check (reply_text is null or char_length(reply_text) <= 2000),
  reply_id        text,
  replied_by      text check (replied_by is null or replied_by in ('ai', 'member')),
  replied_member_id uuid,
  replied_at      timestamptz,
  dm_text         text check (dm_text is null or char_length(dm_text) <= 2000),
  dm_at           timestamptz,
  dm_by           text check (dm_by is null or dm_by in ('ai', 'member')),
  hidden          boolean not null default false,
  claim_kind      text,
  claimed_at      timestamptz,
  error           text check (error is null or char_length(error) <= 120),
  contact_id      uuid,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),
  deleted_at      timestamptz,
  server_received_at timestamptz not null default now(),
  unique (org_id, comment_id)
);
create index if not exists social_comments_org on public.social_comments (org_id, commented_at desc);
create index if not exists social_comments_new on public.social_comments (org_id) where state = 'new' and category is null;

create table if not exists public.comment_rules (
  id          uuid primary key default gen_random_uuid(),
  org_id      uuid not null references public.organizations (id) on delete cascade,
  scope       text not null default 'all' check (scope in ('all', 'post', 'ad')),
  target_id   text check (target_id is null or target_id ~ '^[0-9_]{3,80}$'),
  match       text not null check (match in ('any', 'question', 'price', 'booking', 'praise', 'complaint', 'spam',
                                             'abuse', 'words')),
  words       text[] not null default '{}' check (cardinality(words) <= 30),
  action      text not null check (action in ('reply', 'reply_dm', 'dm', 'hide', 'delete', 'queue')),
  reply_text  text check (reply_text is null or char_length(reply_text) <= 1000),
  dm_text     text check (dm_text is null or char_length(dm_text) <= 1000),
  sort        integer not null default 0,
  enabled     boolean not null default true,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  updated_by  uuid,
  deleted_at  timestamptz,
  server_received_at timestamptz not null default now()
);
create index if not exists comment_rules_org on public.comment_rules (org_id) where deleted_at is null;

do $do$
declare
  t text;
begin
  foreach t in array array['social_comments', 'comment_rules'] loop
    execute format('create or replace trigger %I before insert or update on public.%I
                    for each row execute function public.stamp_server_received_at()', t || '_stamp', t);
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from public, anon, authenticated', t);
    if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = t and policyname = t || '_select') then
      execute format('create policy %I on public.%I for select to authenticated using
        (org_id in (select public.my_org_ids()) and public.has_permission(org_id, ''inbox.view''))', t || '_select', t);
    end if;
    if exists (select 1 from pg_publication where pubname = 'powersync')
       and not exists (select 1 from pg_publication_tables where pubname = 'powersync' and schemaname = 'public'
                       and tablename = t) then
      execute format('alter publication powersync add table public.%I', t);
    end if;
  end loop;
end $do$;
grant select on public.social_comments, public.comment_rules to authenticated;

-- Comments of one webhook entry (meta-webhook, service role). p_comments: [{platform, comment_id, post_id, parent_id,
-- from_id, from_name, text, verb, created_at, ad_id}]. Our own comments are ignored; "remove" marks the row deleted.
create or replace function public.meta_comment_ingest(p_connection uuid, p_comments jsonb)
returns integer
language plpgsql
security definer
set search_path to ''
as $$
declare
  cn public.channel_connections;
  e jsonb;
  v_n int := 0;
  v_id uuid;
  s public.ai_agent_settings;
begin
  select * into cn from public.channel_connections where id = p_connection and deleted_at is null;
  if cn.id is null or jsonb_typeof(p_comments) <> 'array' then return 0; end if;
  for e in select x from jsonb_array_elements(p_comments) x limit 100 loop
    continue when coalesce(e ->> 'comment_id', '') !~ '^[0-9_]{3,80}$';
    continue when (e ->> 'from_id') is not null and (e ->> 'from_id') in (coalesce(cn.page_id, '-'), coalesce(cn.ig_user_id, '-'));
    if e ->> 'verb' = 'remove' then
      update public.social_comments set state = 'deleted', deleted_at = coalesce(deleted_at, now()), updated_at = now()
       where org_id = cn.org_id and comment_id = e ->> 'comment_id';
      continue;
    end if;
    if e ->> 'verb' = 'edited' then
      update public.social_comments set body = left(coalesce(e ->> 'text', ''), 4000), updated_at = now()
       where org_id = cn.org_id and comment_id = e ->> 'comment_id';
      continue;
    end if;
    v_id := null;
    insert into public.social_comments (org_id, connection_id, platform, comment_id, post_id, parent_id, ad_id, from_id,
                                        from_name, body, commented_at)
    values (cn.org_id, cn.id, case when e ->> 'platform' = 'instagram' then 'instagram' else 'facebook' end,
            e ->> 'comment_id', left(e ->> 'post_id', 80), left(e ->> 'parent_id', 80),
            case when coalesce(e ->> 'ad_id', '') ~ '^[0-9]{1,40}$' then e ->> 'ad_id' end,
            left(e ->> 'from_id', 64), left(e ->> 'from_name', 120), left(coalesce(e ->> 'text', ''), 4000),
            least(coalesce(nullif(e ->> 'created_at', '')::timestamptz, now()), now()))
    on conflict (org_id, comment_id) do nothing
    returning id into v_id;
    if v_id is not null then v_n := v_n + 1; end if;
  end loop;
  if v_n > 0 then
    select * into s from public.ai_agent_settings where org_id = cn.org_id;
    if s.enabled and (s.comments_reply or s.comments_dm or s.comments_hide
                      or exists (select 1 from public.comment_rules r where r.org_id = cn.org_id and r.enabled
                                   and r.deleted_at is null)) then
      perform public._ai_job_add(cn.org_id, 'comments', null, null, interval '20 seconds');
    end if;
  end if;
  return v_n;
end;
$$;

-- New comments of a clinic for the AI (up to 8, last 7 days), with the clinic's rules.
create or replace function public.comments_pending(p_org uuid, p_limit integer)
returns jsonb
language sql
stable
security definer
set search_path to ''
as $$
  select jsonb_build_object(
    'comments', (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'platform', c.platform, 'post_id', c.post_id,
                    'ad_id', c.ad_id, 'from_name', c.from_name, 'text', left(c.body, 600), 'connection_id', c.connection_id,
                    'comment_id', c.comment_id, 'is_reply', c.parent_id is not null) order by c.commented_at), '[]'::jsonb)
                  from (select * from public.social_comments x where x.org_id = p_org and x.state = 'new'
                          and x.category is null and x.deleted_at is null and x.commented_at > now() - interval '7 days'
                        order by x.commented_at limit greatest(1, least(coalesce(p_limit, 8), 20))) c),
    'rules', (select coalesce(jsonb_agg(to_jsonb(r) - 'org_id' - 'created_at' - 'updated_at' - 'updated_by'
                                        - 'deleted_at' - 'server_received_at' order by r.sort, r.created_at), '[]'::jsonb)
                from public.comment_rules r where r.org_id = p_org and r.enabled and r.deleted_at is null))
$$;

-- Claims one action on a comment before it is sent to Meta. A public reply and a private reply happen once each:
-- a second actor (AI or member) is refused. p_kind: reply | dm | hide | unhide | delete. Returns null when refused,
-- else what meta needs: { comment_id, platform, connection_id, from_id }.
create or replace function public.comment_claim(p_comment uuid, p_kind text)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
declare
  c public.social_comments;
begin
  select * into c from public.social_comments where id = p_comment for update;
  if c.id is null or c.deleted_at is not null or p_kind not in ('reply', 'dm', 'hide', 'unhide', 'delete') then
    return null;
  end if;
  if c.claimed_at is not null and c.claimed_at > now() - interval '2 minutes' then
    return null; -- another actor is sending right now
  end if;
  if (p_kind = 'reply' and c.replied_at is not null) or (p_kind = 'dm' and c.dm_at is not null)
     or (p_kind = 'dm' and c.commented_at < now() - interval '7 days') then
    return null;
  end if;
  update public.social_comments set claim_kind = p_kind, claimed_at = now() where id = c.id;
  return jsonb_build_object('comment_id', c.comment_id, 'platform', c.platform, 'connection_id', c.connection_id,
                            'from_id', c.from_id, 'from_name', c.from_name, 'org_id', c.org_id);
end;
$$;

-- The result of a claimed action. p: { kind, ok, by (ai|member), member_id, text, reply_id, error, category }.
create or replace function public.comment_done(p_comment uuid, p jsonb)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  c public.social_comments;
  v_ok boolean := coalesce((p ->> 'ok')::boolean, false);
  v_kind text := p ->> 'kind';
  r jsonb;
begin
  select * into c from public.social_comments where id = p_comment for update;
  if c.id is null then return; end if;
  if not v_ok then
    update public.social_comments set claim_kind = null, claimed_at = null, error = left(p ->> 'error', 120),
           state = case when state = 'new' then 'queued' else state end, updated_at = now() where id = c.id;
    perform public.channel_error_add(c.org_id, c.connection_id, 'comment', 'comment_failed', left(p ->> 'error', 120));
    return;
  end if;
  update public.social_comments set
    claim_kind = null, claimed_at = null, error = null, updated_at = now(),
    category = coalesce(nullif(p ->> 'category', ''), category),
    reply_text = case when v_kind = 'reply' then left(p ->> 'text', 2000) else reply_text end,
    reply_id = case when v_kind = 'reply' then left(p ->> 'reply_id', 80) else reply_id end,
    replied_by = case when v_kind = 'reply' then p ->> 'by' else replied_by end,
    replied_member_id = case when v_kind = 'reply' then nullif(p ->> 'member_id', '')::uuid else replied_member_id end,
    replied_at = case when v_kind = 'reply' then now() else replied_at end,
    dm_text = case when v_kind = 'dm' then left(p ->> 'text', 2000) else dm_text end,
    dm_at = case when v_kind = 'dm' then now() else dm_at end,
    dm_by = case when v_kind = 'dm' then p ->> 'by' else dm_by end,
    hidden = case when v_kind = 'hide' then true when v_kind = 'unhide' then false else hidden end,
    state = case when v_kind = 'delete' then 'deleted' when v_kind = 'hide' then 'hidden'
                 when v_kind = 'unhide' then case when replied_at is not null then 'replied' else 'queued' end
                 when v_kind in ('reply', 'dm') then 'replied' else state end,
    deleted_at = case when v_kind = 'delete' then now() else deleted_at end
  where id = c.id;
  -- A lead from a comment: the person who asked (price / booking / question) or got a private reply.
  if c.contact_id is null and (v_kind = 'dm' or coalesce(p ->> 'category', c.category) in ('price', 'booking', 'question')) then
    r := public.person_touch(c.org_id, jsonb_strip_nulls(jsonb_build_object(
      'channel', 'comment', 'name', c.from_name,
      'platform_user_id', case when c.platform = 'instagram' then c.from_id end,
      'identity_channel', case when c.platform = 'instagram' then 'instagram' end,
      'source', jsonb_strip_nulls(jsonb_build_object('ad_id', c.ad_id, 'type', case when c.ad_id is not null then 'ad' else 'post' end)),
      'idempotency_key', 'comment:' || c.comment_id,
      'event', jsonb_build_object('key', 'comment_received', 'data', jsonb_build_object('platform', c.platform, 'text', left(c.body, 300))))));
    update public.social_comments set contact_id = (r ->> 'person_id')::uuid where id = c.id;
  end if;
  if v_kind in ('reply', 'dm') then
    perform public.channel_error_clear(c.org_id, c.connection_id, 'comment', 'comment_failed');
  end if;
end;
$$;

-- The AI's verdict on a comment it did not act on (category only; complaints and "queue" stay for a person).
create or replace function public.comment_classified(p_comment uuid, p_category text, p_queue boolean)
returns void
language sql
security definer
set search_path to ''
as $$
  update public.social_comments set category = case when p_category in ('question', 'price', 'booking', 'praise', 'complaint',
           'spam', 'abuse', 'other') then p_category else 'other' end,
         state = case when state = 'new' then case when p_queue then 'queued' else 'ignored' end else state end,
         updated_at = now()
   where id = p_comment;
$$;

-- Settings › Comments: rules (settings.clinic).
create or replace function public.comment_rule_save(p_id uuid, p_org uuid, p jsonb)
returns uuid
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_member uuid := public._inbox_member(p_org, 'settings.clinic');
  v_id uuid := coalesce(p_id, gen_random_uuid());
begin
  if (select count(*) from public.comment_rules r where r.org_id = p_org and r.deleted_at is null and r.id <> v_id) >= 50 then
    raise exception 'limit_reached' using errcode = 'P0001';
  end if;
  insert into public.comment_rules (id, org_id, scope, target_id, match, words, action, reply_text, dm_text, sort, enabled, updated_by)
  values (v_id, p_org, coalesce(p ->> 'scope', 'all'), nullif(p ->> 'target_id', ''), p ->> 'match',
          coalesce((select array_agg(left(btrim(w), 60)) from jsonb_array_elements_text(coalesce(p -> 'words', '[]'::jsonb)) w
                     where btrim(w) <> ''), '{}'),
          p ->> 'action', nullif(btrim(coalesce(p ->> 'reply_text', '')), ''), nullif(btrim(coalesce(p ->> 'dm_text', '')), ''),
          coalesce((p ->> 'sort')::int, 0), coalesce((p ->> 'enabled')::boolean, true), v_member)
  on conflict (id) do update set scope = excluded.scope, target_id = excluded.target_id, match = excluded.match,
    words = excluded.words, action = excluded.action, reply_text = excluded.reply_text, dm_text = excluded.dm_text,
    sort = excluded.sort, enabled = excluded.enabled, updated_by = excluded.updated_by, updated_at = now(), deleted_at = null
  where public.comment_rules.org_id = p_org;
  return v_id;
exception when check_violation or not_null_violation or invalid_text_representation then
  raise exception 'invalid_input' using errcode = 'P0001';
end;
$$;

create or replace function public.comment_rule_delete(p_id uuid)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_org uuid := (select org_id from public.comment_rules where id = p_id);
begin
  perform public._inbox_member(v_org, 'settings.clinic');
  update public.comment_rules set deleted_at = now(), updated_at = now() where id = p_id;
end;
$$;

do $$
declare
  f text;
begin
  foreach f in array array['meta_comment_ingest(uuid, jsonb)', 'comments_pending(uuid, integer)',
                           'comment_claim(uuid, text)', 'comment_done(uuid, jsonb)', 'comment_classified(uuid, text, boolean)'] loop
    execute format('revoke all on function public.%s from public, anon, authenticated', f);
    execute format('grant execute on function public.%s to service_role', f);
  end loop;
  foreach f in array array['comment_rule_save(uuid, uuid, jsonb)', 'comment_rule_delete(uuid)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated, service_role', f);
  end loop;
end $$;
