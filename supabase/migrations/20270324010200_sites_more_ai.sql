-- Spec 024 US7 (T047, FR-012): the AI first draft's server side. Non-destructive: one new table, new functions,
-- `site_editor_more` gains the ai_* actions (its body is replaced by a superset: nothing removed).
--
-- Table site_ai_usage (org_id + RLS; read with sites.view; written only by the functions below): one row per call to
-- Gemini made for a site (who, when, which action, outcome, tokens). The clinic's allowance counts these rows: per day
-- and per month in the clinic's time zone, default 10 / 40 (platform settings `sites.ai_daily` / `sites.ai_monthly`);
-- rows ending in error / throttled / overloaded (not the member's doing) do not count.
--
--   site_ai_begin(p_org, p_action, p_kind)  member (authenticated): sites.edit; refusals not_allowed, needs_site,
--                                           invalid_value, quota_day, quota_month, ai_off (paused / no budget today)
--                                           → {usage_id, model, site {id, subdomain, default_lang, extra_langs},
--                                              languages, data (public clinic data: _site_data), quota}
--   site_ai_quota(p_org)                    sites.view → {day_used, day_max, month_used, month_max, left}
--   site_ai_finish(p_usage, p_outcome, p_tokens_in, p_tokens_out, p_note)   service role only (the Edge Function)
--   site_editor_more(…, 'ai_begin' | 'ai_quota', …)   the same for an editor session (through the Worker)
-- The Gemini key never leaves the server: `ai_key()` (service role) is read by the Edge Function `sites-ai` only.

create table if not exists public.site_ai_usage (
  id          uuid primary key default gen_random_uuid(),
  org_id      uuid not null references public.organizations (id),
  site_id     uuid not null,
  member_id   uuid references public.members (id),
  action      text not null check (action in ('draft_page', 'rewrite_section')),
  kind        text check (kind is null or kind ~ '^[a-z_]{1,20}$'),
  at          timestamptz not null default now(),
  outcome     text not null default 'pending'
              check (outcome in ('pending', 'ok', 'refused', 'bad_json', 'throttled', 'overloaded', 'error')),
  model       text check (model is null or char_length(model) <= 80),
  tokens_in   int check (tokens_in is null or tokens_in >= 0),
  tokens_out  int check (tokens_out is null or tokens_out >= 0),
  note        jsonb not null default '{}' check (jsonb_typeof(note) = 'object' and octet_length(note::text) <= 4000),
  finished_at timestamptz,
  foreign key (site_id, org_id) references public.sites (id, org_id)
);
create index if not exists site_ai_usage_org_at_idx on public.site_ai_usage (org_id, at);
create index if not exists site_ai_usage_site_idx on public.site_ai_usage (site_id, org_id);
create index if not exists site_ai_usage_member_idx on public.site_ai_usage (member_id);
alter table public.site_ai_usage enable row level security;
revoke all on public.site_ai_usage from anon, authenticated;
grant select on public.site_ai_usage to authenticated;
do $p$
begin
  if not exists (select 1 from pg_policies where tablename = 'site_ai_usage' and policyname = 'site_ai_usage_select') then
    create policy site_ai_usage_select on public.site_ai_usage for select to authenticated
      using (public.has_permission(org_id, 'sites.view'));
  end if;
end
$p$;

create or replace function public._site_ai_quota(p_org uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with cfg as (
    select coalesce((public._site_settings() ->> 'ai_daily')::int, 10) as day_max,
           coalesce((public._site_settings() ->> 'ai_monthly')::int, 40) as month_max,
           (select coalesce(nullif(o.timezone, ''), 'Africa/Cairo') from public.organizations o where o.id = p_org) as tz
  ), used as (
    select count(*) filter (where (u.at at time zone c.tz)::date = (now() at time zone c.tz)::date) as day_used,
           count(*) filter (where date_trunc('month', u.at at time zone c.tz) = date_trunc('month', now() at time zone c.tz))
             as month_used
      from cfg c
      left join public.site_ai_usage u
        on u.org_id = p_org and u.at > now() - interval '32 days'
       and u.outcome not in ('error', 'throttled', 'overloaded')
  )
  select jsonb_build_object('day_used', u.day_used, 'day_max', c.day_max, 'month_used', u.month_used,
                            'month_max', c.month_max,
                            'left', greatest(least(c.day_max - u.day_used, c.month_max - u.month_used), 0))
    from cfg c, used u
$$;

create or replace function public.site_ai_quota(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.view', false);
begin
  return public._site_ai_quota(s.org_id);
end;
$$;

create or replace function public.site_ai_begin(p_org uuid, p_action text, p_kind text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', true);
  a public.ai_settings;
  q jsonb;
  v_id uuid;
  v_today_requests bigint;
begin
  if coalesce(p_action, '') not in ('draft_page', 'rewrite_section')
     or (p_action = 'draft_page' and coalesce(p_kind, '') not in ('home', 'page', 'landing'))
     or (p_action = 'rewrite_section' and coalesce(p_kind, '') not in ('improve', 'shorten', 'translate')) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  select * into a from public.ai_settings x where x.id = 1;
  select coalesce(sum(u.requests), 0) into v_today_requests from public.ai_usage u where u.day = current_date;
  if a.id is null or a.key_secret_id is null or (a.paused_until is not null and a.paused_until > now())
     or v_today_requests >= coalesce(a.daily_requests, 0) then
    raise exception 'ai_off' using errcode = 'P0001';
  end if;
  -- The site row is locked (above): two requests of the same clinic cannot both take the last unit.
  q := public._site_ai_quota(p_org);
  if (q ->> 'day_used')::int >= (q ->> 'day_max')::int then
    raise exception 'quota_day' using errcode = 'P0001';
  end if;
  if (q ->> 'month_used')::int >= (q ->> 'month_max')::int then
    raise exception 'quota_month' using errcode = 'P0001';
  end if;
  insert into public.site_ai_usage (org_id, site_id, member_id, action, kind, model)
  values (p_org, s.id, public.my_member_id(p_org), p_action, p_kind, a.model)
  returning id into v_id;
  return jsonb_build_object(
    'usage_id', v_id,
    'model', a.model,
    'site', jsonb_build_object('id', s.id, 'subdomain', s.subdomain, 'default_lang', s.default_lang,
                               'extra_langs', to_jsonb(s.extra_langs)),
    'languages', (select coalesce(jsonb_agg(jsonb_build_object('code', l.code, 'dir', l.dir, 'name', l.name)
                                            order by l.position), '[]'::jsonb)
                  from public.site_languages l where l.code = s.default_lang or l.code = any (s.extra_langs)),
    'data', case when p_action = 'draft_page' then public._site_data(p_org) end,
    'quota', public._site_ai_quota(p_org));
end;
$$;

create or replace function public.site_ai_finish(p_usage uuid, p_outcome text, p_tokens_in int, p_tokens_out int,
                                                 p_note jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org uuid;
begin
  if coalesce(p_outcome, '') not in ('ok', 'refused', 'bad_json', 'throttled', 'overloaded', 'error') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  update public.site_ai_usage
     set outcome = p_outcome, tokens_in = greatest(p_tokens_in, 0), tokens_out = greatest(p_tokens_out, 0),
         note = case when jsonb_typeof(p_note) = 'object' and octet_length(p_note::text) <= 4000 then p_note else '{}' end,
         finished_at = now()
   where id = p_usage and outcome = 'pending'
  returning org_id into v_org;
  if v_org is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  return public._site_ai_quota(v_org);
end;
$$;

-- Editor session door: a superset of 20270324010000's body (consent_list, consent_add stay as they were).
create or replace function public.site_editor_more(p_session text, p_host text, p_action text, p_args jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  e public.site_editor_sessions := public._site_editor_session(p_session, p_host);
  a jsonb := coalesce(p_args, '{}'::jsonb);
begin
  case p_action
    when 'consent_list' then
      return public.site_consent_list(e.org_id);
    when 'consent_add' then
      return public.site_consent_add(e.org_id, a ->> 'kind', a ->> 'subject_label', a ->> 'what', a ->> 'how');
    when 'ai_begin' then
      return public.site_ai_begin(e.org_id, a ->> 'action', a ->> 'kind');
    when 'ai_quota' then
      return public.site_ai_quota(e.org_id);
    else
      raise exception 'not_found' using errcode = 'P0001';
  end case;
end;
$$;

revoke all on function public._site_ai_quota(uuid) from public, anon, authenticated;
revoke all on function public.site_ai_begin(uuid, text, text) from public, anon;
revoke all on function public.site_ai_quota(uuid) from public, anon;
revoke all on function public.site_ai_finish(uuid, text, int, int, jsonb) from public, anon, authenticated;
grant execute on function public.site_ai_begin(uuid, text, text) to authenticated;
grant execute on function public.site_ai_quota(uuid) to authenticated;
grant execute on function public.site_ai_finish(uuid, text, int, int, jsonb) to service_role;
