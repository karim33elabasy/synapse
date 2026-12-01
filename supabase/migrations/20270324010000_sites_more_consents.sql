-- Spec 024 T040 (phase 2): testimonials and before / after sections, and the recorded consent they need (SEC-022).
-- Non-destructive: new functions; `_site_section_types` gains two types; `site_publish_commit` gains one check by an
-- exact anchor (nothing removed; the anchor must be found once; running the file again changes nothing).
--
--   site_consent_add(p_org, p_kind, p_label, p_what, p_how)  sites.edit  → the row {id, kind, subject_label, scope,
--                                                            recorded_at, recorded_by, withdrawn_at}
--                                                            who = initials / first name only (no digits, no "@"),
--                                                            what (≤ 200), how ∈ paper / whatsapp / verbal / form;
--                                                            refusals: not_allowed, needs_site, invalid_value
--   site_consent_list(p_org)                                 sites.view  → {consents: [...]} newest first
--   site_consent_withdraw(p_org, p_id)                       sites.edit  → {id, withdrawn_at} (a withdrawn consent
--                                                            blocks the next publish of the pair that uses it)
--   site_consent_check(p_org)                                sites.view  → {gaps: [{page, section, type, item, code}]}
--                                                            for the current drafts (the Worker asks before publishing)
--   _site_consent_gaps(p_site, p_pages)                      the rule (same as sites/src/schema.ts consentGaps):
--                                                            a testimonial without consented = true, a before / after
--                                                            pair without a recorded, not withdrawn consent of kind
--                                                            before_after of this site → consent_missing / consent_unknown
--   site_publish_commit                                      refuses `consent_missing` when any gap remains (backstop)
--   site_editor_more(p_session, p_host, p_action, p_args)    editor-session door for the new actions (consent_list,
--                                                            consent_add; ai_* in 20270324010200), same checks as
--                                                            site_editor_call (Worker secret, session, host, member)
-- Audit: settings_changed with detail.what = consent_recorded / consent_withdrawn (no person's label in the audit).

create or replace function public._site_section_types()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array['hero', 'text', 'services', 'doctors', 'hours', 'offer', 'faq', 'form', 'whatsapp', 'contact',
               'footer', 'gallery', 'booking', 'testimonials', 'before_after']
$$;

create or replace function public._site_consent_row(c public.site_consents)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('id', c.id, 'kind', c.kind, 'subject_label', c.subject_label, 'scope', c.scope,
                            'recorded_at', c.recorded_at, 'withdrawn_at', c.withdrawn_at,
                            'recorded_by', (select m.display_name from public.members m where m.id = c.recorded_by))
$$;

create or replace function public.site_consent_add(p_org uuid, p_kind text, p_label text, p_what text, p_how text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', false);
  v_label text := regexp_replace(btrim(coalesce(p_label, '')), '\s+', ' ', 'g');
  v_what text := regexp_replace(btrim(coalesce(p_what, '')), '\s+', ' ', 'g');
  c public.site_consents;
begin
  if coalesce(p_kind, '') not in ('testimonial', 'before_after', 'photo')
     or char_length(v_label) not between 1 and 40 or v_label ~ '[0-9@٠-٩۰-۹<>]'
     or char_length(v_what) not between 1 and 200 or v_what ~ '[<>]'
     or coalesce(p_how, '') not in ('paper', 'whatsapp', 'verbal', 'form') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  if (select count(*) from public.site_consents x where x.site_id = s.id) >= 500 then
    raise exception 'too_many' using errcode = 'P0001';
  end if;
  insert into public.site_consents (org_id, site_id, kind, subject_label, scope, recorded_by)
  values (p_org, s.id, p_kind, v_label, jsonb_build_object('what', v_what, 'how', p_how), public.my_member_id(p_org))
  returning * into c;
  perform public._site_editor_audit(p_org, s.id, 'consent_recorded', jsonb_build_object('consent', c.id, 'kind', p_kind));
  return public._site_consent_row(c);
end;
$$;

create or replace function public.site_consent_list(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.view', false);
begin
  return jsonb_build_object('consents', coalesce((
    select jsonb_agg(public._site_consent_row(c) order by c.recorded_at desc)
      from (select * from public.site_consents x where x.site_id = s.id order by x.recorded_at desc limit 500) c), '[]'::jsonb));
end;
$$;

create or replace function public.site_consent_withdraw(p_org uuid, p_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', false);
  v_at timestamptz;
begin
  update public.site_consents set withdrawn_at = coalesce(withdrawn_at, now())
   where id = p_id and site_id = s.id and org_id = p_org
  returning withdrawn_at into v_at;
  if v_at is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  perform public._site_editor_audit(p_org, s.id, 'consent_withdrawn', jsonb_build_object('consent', p_id));
  return jsonb_build_object('id', p_id, 'withdrawn_at', v_at);
end;
$$;

-- The rule (sites/src/schema.ts consentGaps): which items of testimonials / before_after may not be published.
create or replace function public._site_consent_gaps(p_site uuid, p_pages jsonb)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with secs as (
    select coalesce(pg ->> 'slug', '') as page, sec ->> 'id' as section, sec ->> 'type' as type, sec -> 'content' as content
      from jsonb_array_elements(case when jsonb_typeof(p_pages) = 'array' then p_pages else '[]' end) pg,
           jsonb_array_elements(case when jsonb_typeof(pg #> '{draft,sections}') = 'array' then pg #> '{draft,sections}' else '[]' end) sec
     where sec ->> 'type' in ('testimonials', 'before_after')
  ), items as (
    select s.page, s.section, s.type, it.value as item, it.ordinality as n
      from secs s,
           jsonb_array_elements(case
             when s.type = 'testimonials' and jsonb_typeof(s.content -> 'items') = 'array' then s.content -> 'items'
             when s.type = 'before_after' and jsonb_typeof(s.content -> 'pairs') = 'array' then s.content -> 'pairs'
             else '[]' end) with ordinality it
  ), gaps as (
    select i.page, i.section, i.type, i.n,
           case
             when i.type = 'testimonials' then
               case when i.item -> 'consented' = 'true'::jsonb then null else 'consent_missing' end
             when coalesce(i.item ->> 'consent', '') = '' then 'consent_missing'
             when (i.item ->> 'consent') !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
                  or not exists (select 1 from public.site_consents c
                                  where c.id = (i.item ->> 'consent')::uuid and c.site_id = p_site
                                    and c.kind = 'before_after' and c.withdrawn_at is null) then 'consent_unknown'
           end as code
      from items i
  )
  select coalesce(jsonb_agg(jsonb_build_object('page', g.page, 'section', g.section, 'type', g.type, 'item', g.n,
                                               'code', g.code) order by g.page, g.section, g.n), '[]'::jsonb)
    from gaps g where g.code is not null
$$;

create or replace function public.site_consent_check(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.view', false);
begin
  return jsonb_build_object('gaps', public._site_consent_gaps(s.id, public._site_pages_snapshot(s.id)));
end;
$$;

-- Backstop in the publish itself (a member could call site_publish_commit without the Worker).
create or replace function pg_temp.consent_patch(p_fn regprocedure, p_old text, p_new text)
returns void
language plpgsql
as $f$
declare
  v_def text := pg_get_functiondef(p_fn);
  v_n int;
begin
  if position(p_new in v_def) > 0 then
    return;
  end if;
  v_n := (length(v_def) - length(replace(v_def, p_old, ''))) / length(p_old);
  if v_n <> 1 then
    raise exception '% anchor found % times, expected 1 (consents)', p_fn, v_n;
  end if;
  execute replace(v_def, p_old, p_new);
end;
$f$;

select pg_temp.consent_patch('public.site_publish_commit(uuid,integer,jsonb,jsonb,jsonb,bigint,text)'::regprocedure,
$a$  select coalesce(max(v.number), 0) into v_max from public.site_versions v where v.site_id = s.id;$a$,
$a$  if jsonb_array_length(public._site_consent_gaps(s.id, p_pages)) > 0 then
    raise exception 'consent_missing' using errcode = 'P0001';
  end if;
  select coalesce(max(v.number), 0) into v_max from public.site_versions v where v.site_id = s.id;$a$);

-- Editor session door for the new actions --------------------------------------------------------------------------
-- The same checks as site_editor_call (Worker secret, live session, host = the session's site, active member); the
-- member's identity is set for this transaction only, so the member functions check their own permission.
create or replace function public._site_editor_session(p_session text, p_host text)
returns public.site_editor_sessions
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_label text := public._site_host_label(p_host);
  e public.site_editor_sessions;
  s public.sites;
begin
  if not public._site_worker_ok() or coalesce(p_session, '') !~ '^[0-9a-f]{64}$' or v_label is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  select * into e from public.site_editor_sessions x
   where x.token_sha = encode(sha256(convert_to(p_session, 'UTF8')), 'hex');
  if e.id is null or e.ended_at is not null or e.expires_at <= now() then
    raise exception 'unauthorized' using errcode = 'P0001';
  end if;
  select * into s from public.sites x where x.id = e.site_id and x.deleted_at is null;
  if s.id is null or s.subdomain <> v_label then
    raise exception 'unauthorized' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.members m where m.id = e.member_id and m.user_id = e.user_id and m.is_active) then
    raise exception 'unauthorized' using errcode = 'P0001';
  end if;
  perform public._site_editor_as(e.user_id);
  if not public.has_permission(e.org_id, 'sites.edit') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  return e;
end;
$$;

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
    else
      raise exception 'not_found' using errcode = 'P0001';
  end case;
end;
$$;

revoke all on function public._site_consent_row(public.site_consents) from public, anon, authenticated;
revoke all on function public._site_consent_gaps(uuid, jsonb) from public, anon, authenticated;
revoke all on function public._site_editor_session(text, text) from public, anon, authenticated;
revoke all on function public.site_consent_add(uuid, text, text, text, text) from public, anon;
revoke all on function public.site_consent_list(uuid) from public, anon;
revoke all on function public.site_consent_withdraw(uuid, uuid) from public, anon;
revoke all on function public.site_consent_check(uuid) from public, anon;
grant execute on function public.site_consent_add(uuid, text, text, text, text) to authenticated;
grant execute on function public.site_consent_list(uuid) to authenticated;
grant execute on function public.site_consent_withdraw(uuid, uuid) to authenticated;
grant execute on function public.site_consent_check(uuid) to authenticated;
-- The Worker calls it as anon with its secret in the header (checked inside), like site_editor_call.
revoke all on function public.site_editor_more(text, text, text, jsonb) from public, authenticated;
grant execute on function public.site_editor_more(text, text, text, jsonb) to anon;
