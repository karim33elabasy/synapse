-- Infra round (2026-12-10): R2 cleanup after a clinic is deleted, and custom domains for clinic sites.
-- Additive only (new tables, triggers, functions; site_resolve gains the `cd` key).
--
-- 1. platform_r2_cleanups: what a deleted clinic (or a removed custom domain) left in R2 / KV / Cloudflare. Rows are
--    written by triggers inside the deleting transaction itself (sites, organizations, site_domains), so a clinic can
--    never vanish without a cleanup row. The Worker reads the plan through sites-public (its shared secret), deletes and
--    reports back; platform-admin pokes it right after a deletion and an hourly Worker cron retries what is left.
--    No column is named org_id on purpose: admin_delete_clinic deletes every row of every table with an org_id.
-- 2. site_domains: one custom domain per site (plus an optional www <-> apex partner), created at Cloudflare for SaaS by
--    the Edge Function site-domain; the Worker serves a host only while its row is `active` (Cloudflare verified it).

-- ------------------------------------------------------------------------------------------------ 1. R2 cleanup
create table if not exists public.platform_r2_cleanups (
  clinic_id uuid primary key,
  clinic_name text,
  labels text[] not null default '{}',
  hosts text[] not null default '{}',
  cf_ids text[] not null default '{}',
  created_at timestamptz not null default now(),
  attempts int not null default 0,
  last_try_at timestamptz,
  last_error text,
  done_at timestamptz,
  result jsonb
);
alter table public.platform_r2_cleanups enable row level security;
revoke all on public.platform_r2_cleanups from anon, authenticated;
grant all on public.platform_r2_cleanups to service_role;
comment on table public.platform_r2_cleanups is
  'Infra round: R2 objects / KV keys / Cloudflare custom hostnames a deleted clinic or a removed domain left; the Worker purges them (sites-public purge_plan / purge_done).';

create or replace function public._r2_cleanup_note(p_clinic uuid, p_name text, p_label text, p_host text, p_cf text)
returns void language plpgsql security definer set search_path to '' as $$
begin
  if p_clinic is null then
    return;
  end if;
  insert into public.platform_r2_cleanups as c (clinic_id, clinic_name, labels, hosts, cf_ids)
  values (p_clinic, p_name,
          case when p_label is null then '{}' else array[p_label] end,
          case when p_host is null then '{}' else array[lower(p_host)] end,
          case when p_cf is null then '{}' else array[p_cf] end)
  on conflict (clinic_id) do update set
    clinic_name = coalesce(excluded.clinic_name, c.clinic_name),
    labels = (select coalesce(array_agg(distinct x), '{}') from unnest(c.labels || excluded.labels) x),
    hosts = (select coalesce(array_agg(distinct x), '{}') from unnest(c.hosts || excluded.hosts) x),
    cf_ids = (select coalesce(array_agg(distinct x), '{}') from unnest(c.cf_ids || excluded.cf_ids) x),
    done_at = null, attempts = 0, last_try_at = null, last_error = null;
end;
$$;
revoke all on function public._r2_cleanup_note(uuid, text, text, text, text) from public, anon, authenticated;

create or replace function public._r2_note_site() returns trigger language plpgsql security definer set search_path to '' as $$
begin
  perform public._r2_cleanup_note(old.org_id, null, old.subdomain, null, null);
  return old;
end;
$$;
create or replace function public._r2_note_org() returns trigger language plpgsql security definer set search_path to '' as $$
begin
  perform public._r2_cleanup_note(old.id, old.name, null, null, null);
  return old;
end;
$$;
do $$ begin
  if not exists (select 1 from pg_trigger where tgname = 'r2_note_site' and tgrelid = 'public.sites'::regclass) then
    create trigger r2_note_site after delete on public.sites for each row execute function public._r2_note_site();
  end if;
end $$;
do $$ begin
  if not exists (select 1 from pg_trigger where tgname = 'r2_note_org' and tgrelid = 'public.organizations'::regclass) then
    create trigger r2_note_org after delete on public.organizations for each row execute function public._r2_note_org();
  end if;
end $$;

/** The Worker's plan for one clinic: what may go now. Labels and hosts still in use by any site / domain row are kept
 * (a freed subdomain claimed again by another clinic is never touched); the clinic's file prefix only once the clinic is
 * gone. Null when there is nothing pending. */
create or replace function public.r2_cleanup_plan(p_clinic uuid)
returns jsonb language plpgsql stable security definer set search_path to '' as $$
declare
  c public.platform_r2_cleanups;
begin
  select * into c from public.platform_r2_cleanups x where x.clinic_id = p_clinic and x.done_at is null;
  if c.clinic_id is null then
    return null;
  end if;
  return jsonb_build_object(
    'clinic_id', c.clinic_id,
    'clinic', not exists (select 1 from public.organizations o where o.id = c.clinic_id),
    'labels', coalesce((select jsonb_agg(l) from unnest(c.labels) l
                         where l ~ '^[a-z0-9][a-z0-9-]{1,38}[a-z0-9]$'
                           and not exists (select 1 from public.sites s where s.subdomain = l)), '[]'::jsonb),
    'hosts', coalesce((select jsonb_agg(h) from unnest(c.hosts) h
                        where not exists (select 1 from public.site_domains d where d.host = h or d.alt_host = h)), '[]'::jsonb),
    'cf_ids', to_jsonb(c.cf_ids));
end;
$$;

create or replace function public.r2_cleanup_pending(p_limit int default 10)
returns jsonb language sql stable security definer set search_path to '' as $$
  select coalesce(jsonb_agg(x.clinic_id), '[]'::jsonb) from (
    select c.clinic_id from public.platform_r2_cleanups c
     where c.done_at is null and c.attempts < 30
       and (c.last_try_at is null or c.last_try_at < now() - least(interval '1 minute' * power(2, c.attempts), interval '6 hours'))
     order by c.created_at limit greatest(1, least(coalesce(p_limit, 10), 50))) x
$$;

create or replace function public.r2_cleanup_done(p_clinic uuid, p_result jsonb, p_error text)
returns void language sql security definer set search_path to '' as $$
  update public.platform_r2_cleanups c
     set attempts = c.attempts + 1, last_try_at = now(), last_error = left(p_error, 300),
         result = coalesce(p_result, c.result),
         done_at = case when p_error is null then now() else null end
   where c.clinic_id = p_clinic
$$;

/** Orphan check: which of these org ids still exist and which labels are still used by a site row. */
create or replace function public.r2_known(p_orgs uuid[], p_labels text[])
returns jsonb language sql stable security definer set search_path to '' as $$
  select jsonb_build_object(
    'orgs', coalesce((select jsonb_agg(o.id) from public.organizations o where o.id = any(coalesce(p_orgs, '{}'))), '[]'::jsonb),
    'labels', coalesce((select jsonb_agg(distinct s.subdomain) from public.sites s where s.subdomain = any(coalesce(p_labels, '{}'))), '[]'::jsonb),
    'pending', coalesce((select jsonb_agg(c.clinic_id) from public.platform_r2_cleanups c where c.done_at is null), '[]'::jsonb))
$$;

revoke all on function public.r2_cleanup_plan(uuid) from public, anon, authenticated;
revoke all on function public.r2_cleanup_pending(int) from public, anon, authenticated;
revoke all on function public.r2_cleanup_done(uuid, jsonb, text) from public, anon, authenticated;
revoke all on function public.r2_known(uuid[], text[]) from public, anon, authenticated;
grant execute on function public.r2_cleanup_plan(uuid), public.r2_cleanup_pending(int), public.r2_cleanup_done(uuid, jsonb, text),
  public.r2_known(uuid[], text[]) to service_role;

-- ------------------------------------------------------------------------------------------------ 2. custom domains
create table if not exists public.site_domains (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id) on delete cascade,
  site_id uuid not null references public.sites(id) on delete cascade,
  host text not null check (host = lower(host) and char_length(host) between 4 and 253),
  -- Cloudflare for SaaS custom hostname id and what it reported last.
  cf_id text,
  status text not null default 'pending' check (status in ('pending', 'active', 'failed', 'unavailable')),
  ssl_status text,
  ownership_status text,
  -- The DNS records the owner adds at their registrar: [{type, name, value, why}].
  records jsonb not null default '[]'::jsonb,
  -- Optional partner (www.<d> <-> <d>) that only redirects to `host`.
  alt_host text check (alt_host is null or (alt_host = lower(alt_host) and char_length(alt_host) between 4 and 253)),
  alt_cf_id text,
  alt_status text check (alt_status is null or alt_status in ('pending', 'active', 'failed')),
  -- The bondxtech subdomain answers 301 to the domain once it is active (owner toggle).
  redirect_subdomain boolean not null default true,
  last_error text,
  created_by uuid,
  created_at timestamptz not null default now(),
  checked_at timestamptz,
  activated_at timestamptz
);
create unique index if not exists site_domains_host on public.site_domains (host);
create unique index if not exists site_domains_alt_host on public.site_domains (alt_host) where alt_host is not null;
create unique index if not exists site_domains_site on public.site_domains (site_id);
alter table public.site_domains enable row level security;
do $$ begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'site_domains' and policyname = 'site_domains_read') then
    create policy site_domains_read on public.site_domains for select to authenticated
      using (public.has_permission(org_id, 'sites.view'));
  end if;
end $$;
revoke insert, update, delete on public.site_domains from anon, authenticated;
grant all on public.site_domains to service_role;
comment on table public.site_domains is
  'Infra round: a clinic site''s custom domain (Cloudflare for SaaS custom hostname); written by the Edge Function site-domain only.';

-- Attempts per clinic (rate limits of the Edge Function: adds per day, checks per hour).
create table if not exists public.site_domain_events (
  id bigint generated always as identity primary key,
  org_id uuid not null references public.organizations(id) on delete cascade,
  action text not null,
  host text,
  at timestamptz not null default now()
);
create index if not exists site_domain_events_org on public.site_domain_events (org_id, action, at desc);
alter table public.site_domain_events enable row level security;
revoke all on public.site_domain_events from anon, authenticated;
grant all on public.site_domain_events to service_role;

create or replace function public._r2_note_domain() returns trigger language plpgsql security definer set search_path to '' as $$
begin
  perform public._r2_cleanup_note(old.org_id, null, null, old.host, old.cf_id);
  if old.alt_host is not null then
    perform public._r2_cleanup_note(old.org_id, null, null, old.alt_host, old.alt_cf_id);
  end if;
  return old;
end;
$$;
do $$ begin
  if not exists (select 1 from pg_trigger where tgname = 'r2_note_domain' and tgrelid = 'public.site_domains'::regclass) then
    create trigger r2_note_domain after delete on public.site_domains for each row execute function public._r2_note_domain();
  end if;
end $$;

/** The editor session's door for the domain function (session checked like every editor action; then sites.publish). */
create or replace function public.site_domain_door(p_session text, p_host text)
returns jsonb language plpgsql security definer set search_path to '' as $$
declare
  e public.site_editor_sessions := public._site_editor_session(p_session, p_host);
  s public.sites;
begin
  if not public.has_permission(e.org_id, 'sites.publish') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  select * into s from public.sites x where x.id = e.site_id and x.deleted_at is null;
  return jsonb_build_object('org_id', e.org_id, 'site_id', s.id, 'subdomain', s.subdomain, 'user_id', e.user_id);
end;
$$;
revoke all on function public.site_domain_door(text, text) from public;
grant execute on function public.site_domain_door(text, text) to anon, authenticated;

/** The member's door (app, JWT): sites.publish on the clinic. */
create or replace function public.site_domain_member(p_org uuid)
returns jsonb language plpgsql security definer set search_path to '' as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.publish', false);
begin
  return jsonb_build_object('org_id', p_org, 'site_id', s.id, 'subdomain', s.subdomain, 'user_id', (select auth.uid()));
end;
$$;
revoke all on function public.site_domain_member(uuid) from public, anon;
grant execute on function public.site_domain_member(uuid) to authenticated;

/** Worker (sites-public `domain`): a custom host → the site to serve, only once Cloudflare verified it. */
create or replace function public.site_domain_resolve(p_host text)
returns jsonb language sql stable security definer set search_path to '' as $$
  select case
    when d.host = lower(p_host) and d.status = 'active' then jsonb_build_object('label', s.subdomain, 'host', d.host)
    when d.alt_host = lower(p_host) and d.status = 'active' and d.alt_status = 'active' then jsonb_build_object('label', s.subdomain, 'host', d.host, 'to', d.host)
  end
  from public.site_domains d join public.sites s on s.id = d.site_id and s.deleted_at is null
  where d.host = lower(p_host) or d.alt_host = lower(p_host)
  limit 1
$$;
revoke all on function public.site_domain_resolve(text) from public, anon, authenticated;
grant execute on function public.site_domain_resolve(text) to service_role;

/** Publish (member JWT): the site's public origin host when a custom domain is active (canonical, sitemap, OG). */
create or replace function public.site_canonical_host(p_org uuid)
returns text language plpgsql stable security definer set search_path to '' as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.view', false);
begin
  return (select d.host from public.site_domains d where d.site_id = s.id and d.status = 'active');
end;
$$;
revoke all on function public.site_canonical_host(uuid) from public, anon;
grant execute on function public.site_canonical_host(uuid) to authenticated;

-- site_resolve: + `cd`, the active custom domain the subdomain moves to (owner toggle `redirect_subdomain`).
create or replace function public.site_resolve(p_host text)
 returns jsonb
 language plpgsql
 stable security definer
 set search_path to ''
as $function$
declare
  v_label text := public._site_host_label(p_host);
  s public.sites;
  v_ab jsonb;
  v_vcap int;
  v_views bigint;
  v_over boolean := false;
  v_left bigint;
  v_cd text;
begin
  if v_label is null then
    return null;
  end if;
  select * into s from public.sites x where x.subdomain = v_label and x.deleted_at is null;
  if s.id is null then
    return null;
  end if;
  -- T070 F2: the month's views against the view cap (the site stays up; the form and booking close).
  v_vcap := public._site_view_cap(s.id);
  if v_vcap is not null then
    v_views := public._site_month_views(s.id);
    v_over := v_views >= v_vcap;
    v_left := greatest(v_vcap - v_views, 0);
    v_left := case when v_left >= 10000 then v_left / 1000 * 1000
                   when v_left >= 1000 then v_left / 100 * 100
                   else v_left / 10 * 10 end;
  end if;
  if s.state = 'live' and s.live_version is not null then
    -- Variant pairs whose two pages are both in the live version (A slug → B slug).
    select jsonb_object_agg(a.slug, b.slug) into v_ab
      from public.site_pages b join public.site_pages a on a.id = b.variant_of
      join public.site_versions v on v.site_id = s.id and v.number = s.live_version
     where b.site_id = s.id and b.deleted_at is null and a.deleted_at is null
       and exists (select 1 from jsonb_array_elements(v.pages) e where e ->> 'slug' = a.slug)
       and exists (select 1 from jsonb_array_elements(v.pages) e where e ->> 'slug' = b.slug);
  end if;
  -- Infra round: the custom domain the subdomain answers 301 to (active, owner toggle on).
  select d.host into v_cd from public.site_domains d where d.site_id = s.id and d.status = 'active' and d.redirect_subdomain;
  return jsonb_build_object('slug', s.subdomain, 'state', s.state, 'live_version', s.live_version,
                            'form', case when s.form_state = 'open' and s.state = 'live' and not v_over then 'open' else 'closed' end,
                            'vl', v_left, 'vo', v_over,
                            'langs', to_jsonb(array[s.default_lang] || s.extra_langs),
                            'px', case when s.state = 'live' then public._site_pixel(s.id) end,
                            'ab', coalesce(v_ab, '{}'::jsonb))
         || case when v_cd is not null then jsonb_build_object('cd', v_cd) else '{}'::jsonb end;
end;
$function$;

-- Platform console: every custom domain with its clinic.
create or replace function public.platform_site_domains()
returns jsonb language plpgsql stable security definer set search_path to '' as $$
begin
  perform public.admin_assert();
  return coalesce((select jsonb_agg(jsonb_build_object(
      'id', d.id, 'org_id', d.org_id, 'clinic', o.name, 'subdomain', s.subdomain, 'host', d.host, 'alt_host', d.alt_host,
      'status', d.status, 'ssl_status', d.ssl_status, 'alt_status', d.alt_status, 'redirect_subdomain', d.redirect_subdomain,
      'last_error', d.last_error, 'created_at', d.created_at, 'checked_at', d.checked_at, 'activated_at', d.activated_at)
      order by d.created_at desc)
    from public.site_domains d join public.organizations o on o.id = d.org_id join public.sites s on s.id = d.site_id), '[]'::jsonb);
end;
$$;
revoke all on function public.platform_site_domains() from public, anon;
grant execute on function public.platform_site_domains() to authenticated;

create or replace function public.platform_r2_cleanups_list()
returns jsonb language plpgsql stable security definer set search_path to '' as $$
begin
  perform public.admin_assert();
  return coalesce((select jsonb_agg(to_jsonb(c) order by c.created_at desc)
    from (select * from public.platform_r2_cleanups order by created_at desc limit 200) c), '[]'::jsonb);
end;
$$;
revoke all on function public.platform_r2_cleanups_list() from public, anon;
grant execute on function public.platform_r2_cleanups_list() to authenticated;
