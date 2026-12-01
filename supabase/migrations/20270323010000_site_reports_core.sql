-- specs/024 US6 (T041–T044): landing pages measured to the cash drawer, the data side.
--   * A / B: a landing page may have one variant B (a page row with `variant_of` = page A). The Worker splits visitors
--     50/50 by a first-party cookie and serves B's file at A's address; B's visits, requests and bookings carry B's
--     slug, so every count per variant comes from the rows that already exist. Picking a winner archives the loser
--     (`archived_at` + `deleted_at`; the row stays).
--   * QR / short links per paper campaign: `site_qr_codes` (neutral 6-letter code, name, target page) and
--     `site_qr_daily` (scans per day). `/q/<code>` redirects with utm_source=qr&utm_campaign=<code>.
--   * Meta Pixel per site: `sites.settings.meta_pixel` (digits only), effective only while the clinic's ads connection
--     is live and connected (never in sample mode); pages whose slug holds a health word never load it.
--   * `site_resolve` also answers `px` (the effective pixel, for the per-site CSP) and `ab` (variant map of the live
--     version); `site_form_submit` keeps the browser's `event_id` in the submission's source (Conversions API dedup,
--     sent by 20270323010300 once applied).
-- Non-destructive: no DELETE / DROP / TRUNCATE.

-- ------------------------------------------------------------------------------------------------ tables
alter table public.site_pages add column if not exists variant_of uuid references public.site_pages (id);
alter table public.site_pages add column if not exists archived_at timestamptz;
create index if not exists site_pages_variant_idx on public.site_pages (variant_of) where variant_of is not null;

create table if not exists public.site_qr_codes (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  site_id uuid not null references public.sites (id),
  code text not null unique check (code ~ '^[a-z0-9]{6}$'),
  name text not null check (char_length(btrim(name)) between 1 and 60),
  page_slug text not null check (page_slug = '' or page_slug ~ '^[a-z0-9-]{1,40}$'),
  retired_at timestamptz,
  created_at timestamptz not null default now(),
  created_by uuid,
  updated_at timestamptz not null default now()
);
create index if not exists site_qr_codes_org_idx on public.site_qr_codes (org_id);
create index if not exists site_qr_codes_site_idx on public.site_qr_codes (site_id, org_id);
alter table public.site_qr_codes enable row level security;
create policy site_qr_codes_select on public.site_qr_codes for select to authenticated
  using (public.has_permission(org_id, 'sites.view'));
revoke all on public.site_qr_codes from anon, authenticated;
grant select on public.site_qr_codes to authenticated;

create table if not exists public.site_qr_daily (
  qr_id uuid not null references public.site_qr_codes (id),
  day date not null,
  org_id uuid not null references public.organizations (id),
  scans integer not null default 0 check (scans >= 0),
  primary key (qr_id, day)
);
create index if not exists site_qr_daily_org_idx on public.site_qr_daily (org_id);
alter table public.site_qr_daily enable row level security;
create policy site_qr_daily_select on public.site_qr_daily for select to authenticated
  using (public.has_permission(org_id, 'sites.view'));
revoke all on public.site_qr_daily from anon, authenticated;
grant select on public.site_qr_daily to authenticated;

-- ------------------------------------------------------------------------------------------------ health words
-- The same list as supabase/functions/_shared/health_terms.ts (FR-044, SC-011): a slug, utm value or event holding one
-- of these never carries tracking. Latin words match as whole words, Arabic ones anywhere.
create or replace function public._site_health_word(p_text text)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v text := lower(coalesce(p_text, ''));
  w text;
begin
  if v = '' then
    return null;
  end if;
  foreach w in array array[
    'dental', 'dentist', 'dentistry', 'teeth', 'tooth', 'whitening', 'implant', 'implants', 'braces', 'orthodontic',
    'orthodontics', 'veneers', 'botox', 'filler', 'fillers', 'laser', 'derma', 'dermatology', 'skin', 'acne', 'hair',
    'transplant', 'weight', 'obesity', 'slimming', 'diet', 'liposuction', 'lipo', 'surgery', 'surgical', 'cosmetic',
    'plastic', 'ivf', 'fertility', 'pregnancy', 'pregnant', 'ultrasound', 'diabetes', 'cancer', 'tumor', 'heart',
    'cardio', 'cardiology', 'kidney', 'liver', 'eye', 'eyes', 'lasik', 'cataract', 'hearing', 'therapy', 'physio',
    'physiotherapy', 'psychiatry', 'psychology', 'depression', 'anxiety', 'mental', 'addiction', 'rehab', 'hiv',
    'hepatitis', 'vaccine', 'pediatric', 'pediatrics', 'gynecology', 'gyn', 'urology', 'erectile', 'orthopedic', 'spine',
    'pain', 'migraine', 'allergy', 'asthma', 'nutrition', 'treatment', 'diagnosis', 'disease', 'doctor', 'dr', 'asnan',
    'tabyeed', 'takweem']
  loop
    if v ~ ('(^|[^a-z])' || w || '($|[^a-z])') then
      return w;
    end if;
  end loop;
  foreach w in array array[
    'أسنان', 'اسنان', 'تبييض', 'تقويم', 'زراعة', 'جلدية', 'ليزر', 'تخسيس', 'سمنة', 'رجيم', 'بوتوكس', 'فيلر', 'جراحة',
    'عملية', 'تجميل', 'حمل', 'ولادة', 'نساء', 'أطفال', 'اطفال', 'عيون', 'قلب', 'سكر', 'كلى', 'كبد', 'علاج', 'تشخيص',
    'مرض', 'دكتور', 'طبيب', 'نفسي', 'إدمان', 'ادمان']
  loop
    if position(w in v) > 0 then
      return w;
    end if;
  end loop;
  return null;
end;
$$;

-- ------------------------------------------------------------------------------------------------ pixel
-- The pixel that pages may load: a valid id in the site settings, and the clinic's ads connection live and connected
-- (sample mode, a broken or missing connection: none). Test mode keeps the pixel: browser events are real visits; the
-- server events of test mode go with Meta's test code (018).
create or replace function public._site_pixel(p_site uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select s.settings ->> 'meta_pixel'
    from public.sites s
   where s.id = p_site and s.deleted_at is null
     and coalesce(s.settings ->> 'meta_pixel', '') ~ '^[0-9]{5,20}$'
     and exists (select 1 from public.ad_settings a
                  where a.org_id = s.org_id and a.deleted_at is null and a.mode = 'live' and a.state = 'connected')
$$;

/** `sites.view`: the pixel setting, whether it is in force and why not, the event name and the pages that never load it. */
create or replace function public.site_tracking_get(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.view', false);
  a public.ad_settings;
  v_px text := case when coalesce(s.settings ->> 'meta_pixel', '') ~ '^[0-9]{5,20}$' then s.settings ->> 'meta_pixel' end;
begin
  select * into a from public.ad_settings x where x.org_id = p_org and x.deleted_at is null;
  return jsonb_build_object(
    'pixel_id', v_px,
    'event', coalesce(nullif(public._site_settings() ->> 'meta_event', ''), 'Contact'),
    'on', public._site_pixel(s.id) is not null,
    'off_reason', case when v_px is null then 'no_pixel'
                       when a.id is null or a.state = 'not_connected' then 'ads_not_connected'
                       when a.mode = 'sample' then 'ads_sample'
                       when a.mode <> 'live' then 'ads_off'
                       when a.state <> 'connected' then 'ads_broken' end,
    'test_mode', coalesce(a.test_mode, false),
    'risky_pages', coalesce((select jsonb_agg(jsonb_build_object('slug', p.slug, 'word', public._site_health_word(p.slug))
                                              order by p.position, p.slug)
                               from public.site_pages p
                              where p.site_id = s.id and p.deleted_at is null
                                and public._site_health_word(p.slug) is not null), '[]'::jsonb));
end;
$$;

/** `sites.publish`: the clinic's Meta Pixel id (digits, 5–20) or null to remove it; audited (SEC-028). */
create or replace function public.site_pixel_set(p_org uuid, p_pixel text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.publish', true);
  v text := nullif(btrim(coalesce(p_pixel, '')), '');
  v_before text := s.settings ->> 'meta_pixel';
begin
  if v is not null and v !~ '^[0-9]{5,20}$' then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  if v is distinct from v_before then
    update public.sites
       set settings = case when v is null then settings - 'meta_pixel' else settings || jsonb_build_object('meta_pixel', v) end,
           updated_at = now()
     where id = s.id;
    perform public._site_audit(p_org, s.id, 'settings_changed',
      jsonb_build_object('what', 'pixel_set', 'before', v_before, 'after', v));
  end if;
  return public.site_tracking_get(p_org);
end;
$$;

/**
 * For the Worker's preview / publish (member JWT, `sites.view`): the effective pixel and event and the variant map
 * (B slug → A slug) of the drafts, which the renderer needs (canonical and noindex of a B page).
 */
create or replace function public.site_publish_extras(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.view', false);
begin
  return jsonb_build_object(
    'pixel', public._site_pixel(s.id),
    'event', coalesce(nullif(public._site_settings() ->> 'meta_event', ''), 'Contact'),
    'variants', coalesce((select jsonb_object_agg(b.slug, a.slug)
                            from public.site_pages b join public.site_pages a on a.id = b.variant_of
                           where b.site_id = s.id and b.deleted_at is null and a.deleted_at is null), '{}'::jsonb));
end;
$$;

-- ------------------------------------------------------------------------------------------------ variants (A / B)
/** `sites.publish`: makes variant B of landing page A (a copy, slug `<a>-b`, or `v-b` for a landing at the root). */
create or replace function public.site_variant_create(p_org uuid, p_page uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.publish', true);
  a public.site_pages;
  v_slug text;
  v_id uuid := gen_random_uuid();
begin
  select * into a from public.site_pages x where x.id = p_page and x.site_id = s.id and x.deleted_at is null for update;
  if a.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if a.kind <> 'landing' or a.variant_of is not null then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.site_pages x where x.variant_of = a.id and x.deleted_at is null) then
    raise exception 'variant_exists' using errcode = 'P0001';
  end if;
  v_slug := public._site_slug_check(s.id, case when a.slug = '' then 'v-b' else left(a.slug, 38) || '-b' end, null);
  insert into public.site_pages (id, org_id, site_id, kind, slug, title, position, draft, draft_at, rev, variant_of)
  values (v_id, s.org_id, s.id, 'landing', v_slug, a.title, a.position, a.draft, now(), 1, a.id);
  update public.sites set draft_rev = draft_rev + 1, updated_at = now() where id = s.id;
  perform public._site_audit(p_org, s.id, 'settings_changed',
    jsonb_build_object('what', 'variant_created', 'page', a.slug, 'variant', v_slug));
  return jsonb_build_object('id', v_id, 'slug', v_slug, 'variant_of', a.id);
end;
$$;

/**
 * `sites.publish`: the owner picks the winner of page A's test. `b` moves B's draft and title onto A (A keeps its
 * address and WhatsApp code); the loser's content stays on the B row, which is archived (`archived_at`, `deleted_at`),
 * never removed. The split stops within a minute; publishing puts the winner's content live.
 */
create or replace function public.site_variant_pick(p_org uuid, p_page uuid, p_winner text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.publish', true);
  a public.site_pages;
  b public.site_pages;
begin
  if p_winner is null or p_winner not in ('a', 'b') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  select * into a from public.site_pages x where x.id = p_page and x.site_id = s.id and x.deleted_at is null for update;
  select * into b from public.site_pages x where x.variant_of = a.id and x.deleted_at is null for update;
  if a.id is null or b.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if p_winner = 'b' then
    update public.site_pages set draft = b.draft, title = b.title, rev = rev + 1, draft_at = now() where id = a.id;
    update public.site_pages set draft = a.draft, title = a.title where id = b.id;
  end if;
  update public.site_pages set archived_at = now(), deleted_at = now(), rev = rev + 1 where id = b.id;
  update public.sites set draft_rev = draft_rev + 1, updated_at = now() where id = s.id;
  perform public._site_audit(p_org, s.id, 'settings_changed',
    jsonb_build_object('what', 'variant_picked', 'page', a.slug, 'variant', b.slug, 'winner', p_winner));
  return jsonb_build_object('page_id', a.id, 'winner', p_winner, 'archived_id', b.id);
end;
$$;

-- ------------------------------------------------------------------------------------------------ QR codes
/** `sites.view`: the site's QR / short codes with their scans (total and the last 30 days). */
create or replace function public.site_qr_list(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.view', false);
  v_root text := public._site_settings() ->> 'root_domain';
begin
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'id', q.id, 'code', q.code, 'name', q.name, 'page_slug', q.page_slug, 'retired', q.retired_at is not null,
             'created_at', q.created_at,
             'url', 'https://' || s.subdomain || '.' || v_root || '/q/' || q.code,
             'svg_url', 'https://' || s.subdomain || '.' || v_root || '/q/' || q.code || '.svg',
             'scans', coalesce((select sum(d.scans) from public.site_qr_daily d where d.qr_id = q.id), 0),
             'scans_30d', coalesce((select sum(d.scans) from public.site_qr_daily d
                                     where d.qr_id = q.id and d.day > current_date - 30), 0))
             order by q.retired_at is not null, q.created_at desc)
      from public.site_qr_codes q where q.site_id = s.id), '[]'::jsonb);
end;
$$;

/** `sites.edit`: a new code for a page of the site (at most 200 active per site); audited. */
create or replace function public.site_qr_create(p_org uuid, p_name text, p_page_slug text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', true);
  v_name text := regexp_replace(btrim(coalesce(p_name, '')), '\s+', ' ', 'g');
  v_slug text := coalesce(p_page_slug, '');
  v_code text;
  v_id uuid := gen_random_uuid();
  v_abc text := 'abcdefghjkmnpqrstuvwxyz23456789';
  i int;
begin
  if char_length(v_name) not between 1 and 60 or v_name ~ '[<>]' then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.site_pages p where p.site_id = s.id and p.deleted_at is null and p.slug = v_slug
                    and p.variant_of is null) then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if (select count(*) from public.site_qr_codes q where q.site_id = s.id and q.retired_at is null) >= 200 then
    raise exception 'too_many' using errcode = 'P0001';
  end if;
  for attempt in 1 .. 8 loop
    v_code := '';
    for i in 1 .. 6 loop
      v_code := v_code || substr(v_abc, 1 + (get_byte(extensions.gen_random_bytes(1), 0) % char_length(v_abc)), 1);
    end loop;
    exit when not exists (select 1 from public.site_qr_codes q where q.code = v_code);
    v_code := null;
  end loop;
  if v_code is null then
    raise exception 'server_busy' using errcode = 'P0001';
  end if;
  insert into public.site_qr_codes (id, org_id, site_id, code, name, page_slug, created_by)
  values (v_id, s.org_id, s.id, v_code, v_name, v_slug, (select auth.uid()));
  perform public._site_audit(p_org, s.id, 'settings_changed',
    jsonb_build_object('what', 'qr_created', 'code', v_code, 'page', v_slug));
  return jsonb_build_object('id', v_id, 'code', v_code, 'name', v_name, 'page_slug', v_slug);
end;
$$;

/** `sites.edit`: rename a code (the code itself never changes: it is printed). */
create or replace function public.site_qr_rename(p_org uuid, p_id uuid, p_name text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', false);
  v_name text := regexp_replace(btrim(coalesce(p_name, '')), '\s+', ' ', 'g');
begin
  if char_length(v_name) not between 1 and 60 or v_name ~ '[<>]' then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  update public.site_qr_codes set name = v_name, updated_at = now() where id = p_id and site_id = s.id;
  if not found then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  return jsonb_build_object('id', p_id, 'name', v_name);
end;
$$;

/** `sites.edit`: retire a code (a scan then opens the home page, uncounted) or bring it back; audited. */
create or replace function public.site_qr_retire(p_org uuid, p_id uuid, p_retired boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_for_member(p_org, 'sites.edit', false);
  v_code text;
begin
  if p_retired is null then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  update public.site_qr_codes
     set retired_at = case when p_retired then coalesce(retired_at, now()) end, updated_at = now()
   where id = p_id and site_id = s.id
  returning code into v_code;
  if v_code is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  perform public._site_audit(p_org, s.id, 'settings_changed',
    jsonb_build_object('what', case when p_retired then 'qr_retired' else 'qr_restored' end, 'code', v_code));
  return jsonb_build_object('id', p_id, 'retired', p_retired);
end;
$$;

/**
 * Worker (service role, through sites-public): `/q/<code>` on a live site → `{path, campaign}` and one scan counted
 * (unless `p_count` is false: crawlers). A retired code → the home page, no campaign, not counted. Unknown → null.
 */
create or replace function public.site_qr_hit(p_host text, p_code text, p_count boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.sites := public._site_live(p_host);
  q public.site_qr_codes;
  v_tz text;
  v_slug text;
begin
  if s.id is null or coalesce(p_code, '') !~ '^[a-z0-9]{6}$' then
    return null;
  end if;
  select * into q from public.site_qr_codes x where x.code = p_code and x.site_id = s.id;
  if q.id is null then
    return null;
  end if;
  if q.retired_at is not null then
    return jsonb_build_object('path', '/', 'campaign', null);
  end if;
  v_slug := case when exists (select 1 from public.site_versions v, jsonb_array_elements(v.pages) e
                               where v.site_id = s.id and v.number = s.live_version and e ->> 'slug' = q.page_slug)
                 then q.page_slug else '' end;
  if coalesce(p_count, true) then
    select coalesce(nullif(o.timezone, ''), 'Africa/Cairo') into v_tz from public.organizations o where o.id = s.org_id;
    insert into public.site_qr_daily (qr_id, day, org_id, scans)
    values (q.id, (now() at time zone v_tz)::date, s.org_id, 1)
    on conflict (qr_id, day) do update set scans = public.site_qr_daily.scans + 1;
  end if;
  return jsonb_build_object('path', case when v_slug = '' then '/' else '/' || v_slug || '/' end, 'campaign', q.code);
end;
$$;

-- ------------------------------------------------------------------------------------------------ site_resolve (+ px, ab)
create or replace function public.site_resolve(p_host text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_label text := public._site_host_label(p_host);
  s public.sites;
  v_ab jsonb;
begin
  if v_label is null then
    return null;
  end if;
  select * into s from public.sites x where x.subdomain = v_label and x.deleted_at is null;
  if s.id is null then
    return null;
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
  return jsonb_build_object('slug', s.subdomain, 'state', s.state, 'live_version', s.live_version,
                            'form', case when s.form_state = 'open' and s.state = 'live' then 'open' else 'closed' end,
                            'langs', to_jsonb(array[s.default_lang] || s.extra_langs),
                            'px', case when s.state = 'live' then public._site_pixel(s.id) end,
                            'ab', coalesce(v_ab, '{}'::jsonb));
end;
$$;

-- ------------------------------------------------------------------------------------------------ site_form_submit (+ event_id)
-- As 20270305100300 / 100600 with one change: the browser's `event_id` (a UUID shared with the pixel's `Contact`
-- event) is kept in `source.event_id`, so the server event can carry the same id (Meta counts it once).
create or replace function public.site_form_submit(p_host text, p_payload jsonb, p_ip_hash text, p_ua text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  cfg jsonb := public._site_settings();
  s public.sites;
  v public.site_versions;
  v_tz text;
  v_today date;
  v_page text;
  v_name text;
  v_phone text;
  v_doctor uuid;
  v_item uuid;
  v_day date;
  v_note text;
  v_consent text;
  v_source jsonb;
  v_ad text;
  v_click text;
  v_ref text;
  v_minute timestamptz := date_trunc('minute', now());
  v_n bigint;
  v_cap int;
  v_used bigint;
  v_contact uuid;
  v_new boolean := false;
  v_touch uuid := gen_random_uuid();
  v_sub uuid := gen_random_uuid();
  v_url text;
  v_answers jsonb;
begin
  select * into s from public.sites x
   where x.subdomain = public._site_host_label(p_host) and x.deleted_at is null;
  if s.id is null or s.state = 'draft' or s.live_version is null then
    return jsonb_build_object('ok', false, 'code', 'not_found');
  end if;
  if jsonb_typeof(p_payload) is distinct from 'object' or octet_length(p_payload::text) > 4096
     or coalesce(p_ip_hash, '') !~ '^[0-9a-f]{16,64}$' then
    return public._site_refuse(s, null, 'invalid');
  end if;
  v_page := p_payload ->> 'page';
  if v_page is not null and v_page !~ '^(|[a-z0-9-]{1,40})$' then
    v_page := null;
  end if;
  if s.state <> 'live' or s.form_state <> 'open' then
    return public._site_refuse(s, v_page, 'closed');
  end if;
  select coalesce(nullif(o.timezone, ''), 'Africa/Cairo') into v_tz from public.organizations o where o.id = s.org_id;
  v_today := (now() at time zone v_tz)::date;

  select * into v from public.site_versions x where x.site_id = s.id and x.number = s.live_version;
  if v_page is null or not exists (select 1 from jsonb_array_elements(v.pages) e where e ->> 'slug' = v_page) then
    return public._site_refuse(s, null, 'invalid');
  end if;
  if jsonb_typeof(p_payload -> 'name') is distinct from 'string' or jsonb_typeof(p_payload -> 'phone') is distinct from 'string'
     or (p_payload ? 'note' and jsonb_typeof(p_payload -> 'note') not in ('string', 'null'))
     or (p_payload ? 'day' and jsonb_typeof(p_payload -> 'day') not in ('string', 'null'))
     or jsonb_typeof(p_payload -> 'consent') is distinct from 'string' then
    return public._site_refuse(s, v_page, 'invalid');
  end if;
  v_name := regexp_replace(btrim(p_payload ->> 'name'), '\s+', ' ', 'g');
  v_phone := case when char_length(p_payload ->> 'phone') <= 30 then public._grow_phone(p_payload ->> 'phone') end;
  v_note := nullif(btrim(coalesce(p_payload ->> 'note', '')), '');
  v_consent := p_payload ->> 'consent';
  if char_length(v_name) not between 2 and 80 or v_name ~ '[<>]' or v_phone is null
     or char_length(v_note) > 500 or v_consent !~ '^[A-Za-z0-9._-]{1,40}$' then
    return public._site_refuse(s, v_page, 'invalid');
  end if;
  if nullif(p_payload ->> 'day', '') is not null then
    if p_payload ->> 'day' !~ '^\d{4}-\d{2}-\d{2}$' then
      return public._site_refuse(s, v_page, 'invalid');
    end if;
    begin
      v_day := (p_payload ->> 'day')::date;
    exception when others then
      return public._site_refuse(s, v_page, 'invalid');
    end;
    if v_day not between v_today and v_today + 60 then
      return public._site_refuse(s, v_page, 'invalid');
    end if;
  end if;
  if coalesce(p_payload ->> 'doctor_id', '') ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    select d.id into v_doctor from public.doctors d
     where d.id = (p_payload ->> 'doctor_id')::uuid and d.org_id = s.org_id and d.is_active and d.deleted_at is null
       and d.shown_online;
  end if;
  if coalesce(p_payload ->> 'item_id', '') ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    select c.id into v_item from public.catalog_items c
     where c.id = (p_payload ->> 'item_id')::uuid and c.org_id = s.org_id and c.is_active and c.deleted_at is null
       and c.shown_online;
  end if;
  v_ad := case when coalesce(p_payload ->> 'ad_id', '') ~ '^[0-9]{1,30}$' then p_payload ->> 'ad_id' end;
  v_click := left(nullif(coalesce(p_payload ->> 'fbclid', p_payload ->> 'gclid'), ''), 300);
  v_ref := case when lower(coalesce(p_payload ->> 'ref_host', '')) ~ '^[a-z0-9.-]{1,100}$' then lower(p_payload ->> 'ref_host') end;
  v_source := jsonb_strip_nulls(jsonb_build_object(
    'utm_source', left(nullif(p_payload ->> 'utm_source', ''), 100),
    'utm_medium', left(nullif(p_payload ->> 'utm_medium', ''), 100),
    'utm_campaign', left(nullif(p_payload ->> 'utm_campaign', ''), 100),
    'utm_content', left(nullif(p_payload ->> 'utm_content', ''), 100),
    'fbclid', left(nullif(p_payload ->> 'fbclid', ''), 300),
    'gclid', left(nullif(p_payload ->> 'gclid', ''), 300),
    'ad_id', v_ad, 'ref_host', v_ref,
    'event_id', case when coalesce(p_payload ->> 'event_id', '')
                          ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
                     then p_payload ->> 'event_id' end));

  insert into public.site_ip_hits (site_id, org_id, ip_hash, minute, n)
  values (s.id, s.org_id, p_ip_hash, v_minute, 1)
  on conflict (site_id, ip_hash, minute) do update set n = public.site_ip_hits.n + 1;
  select coalesce(sum(h.n), 0) into v_n from public.site_ip_hits h where h.ip_hash = p_ip_hash and h.minute = v_minute;
  if v_n > coalesce((cfg ->> 'rate_ip_per_min')::int, 5) then
    return public._site_refuse(s, v_page, 'limited');
  end if;
  select coalesce(sum(h.n), 0) into v_n from public.site_ip_hits h
   where h.ip_hash = p_ip_hash and h.minute > now() - interval '1 day';
  if v_n > coalesce((cfg ->> 'rate_ip_per_day')::int, 30) then
    return public._site_refuse(s, v_page, 'limited');
  end if;
  select count(*) into v_n from public.site_submissions x
   where x.site_id = s.id and x.answers ->> 'phone' = v_phone and x.created_at > now() - interval '1 day';
  if v_n >= coalesce((cfg ->> 'rate_phone_per_day')::int, 3) then
    return public._site_refuse(s, v_page, 'limited');
  end if;
  select count(*) into v_n from public.site_submissions x
   where x.site_id = s.id and x.created_at > now() - interval '1 hour';
  if v_n >= coalesce((cfg ->> 'rate_site_per_hour')::int, 120) then
    return public._site_refuse(s, v_page, 'limited');
  end if;

  select * into s from public.sites x where x.id = s.id for update;
  if s.form_state <> 'open' then
    return public._site_refuse(s, v_page, 'closed');
  end if;
  v_cap := coalesce(s.submission_cap, (cfg ->> 'submission_cap')::int);
  if v_cap is not null then
    select count(*) into v_used from public.site_submissions x
     where x.site_id = s.id
       and x.created_at >= (date_trunc('month', now() at time zone v_tz) at time zone v_tz);
    if v_used >= v_cap then
      update public.sites set form_state = 'closed_cap', updated_at = now() where id = s.id;
      insert into public.site_audit (org_id, site_id, action, detail)
      values (s.org_id, s.id, 'form_closed_cap', jsonb_build_object('cap', v_cap, 'used', v_used));
      return public._site_refuse(s, v_page, 'closed');
    end if;
  end if;

  select c.id into v_contact from public.contacts c
   where c.org_id = s.org_id and c.phone_e164 = v_phone and c.deleted_at is null and c.merged_into_id is null
   order by (c.lifecycle = 'lead'), c.created_at
   limit 1;
  if v_contact is null then
    v_contact := public._grow_new_lead(s.org_id, v_name, v_phone, 'form');
    v_new := true;
  end if;

  v_url := 'https://' || s.subdomain || '.' || (cfg ->> 'root_domain') || '/' || case when v_page = '' then '' else v_page || '/' end;
  insert into public.ad_touches (id, org_id, contact_id, channel, ad_id, click_id, headline, source_url, source_type,
                                 touched_at)
  values (v_touch, s.org_id, v_contact, 'form', v_ad, v_click,
          left(coalesce(v_source ->> 'utm_campaign', 'page:' || case when v_page = '' then 'home' else v_page end), 300),
          v_url, case when v_ad is not null then 'ad' else 'page' end, now());
  update public.contacts set first_touch_id = v_touch where id = v_contact and first_touch_id is null;
  update public.opportunities set touch_id = v_touch
   where contact_id = v_contact and org_id = s.org_id and touch_id is null and stage = 'lead';

  v_answers := jsonb_strip_nulls(jsonb_build_object('name', v_name, 'phone', v_phone, 'doctor_id', v_doctor,
                                                    'item_id', v_item, 'day', v_day, 'note', v_note));
  insert into public.site_submissions (id, org_id, site_id, page_slug, version, answers, consent_version, source,
                                       contact_id, touch_id, is_new_lead, ip_hash)
  values (v_sub, s.org_id, s.id, v_page, s.live_version, v_answers, v_consent, v_source, v_contact, v_touch, v_new,
          p_ip_hash);

  insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, data, source)
  values (gen_random_uuid(), s.org_id, v_contact, 'form_filled', now(),
          jsonb_strip_nulls(jsonb_build_object('site_id', s.id, 'page', v_page, 'submission_id', v_sub,
                                               'touch_id', v_touch, 'doctor_id', v_doctor, 'item_id', v_item,
                                               'day', v_day, 'ad_id', v_ad,
                                               'utm_campaign', v_source ->> 'utm_campaign')), 'system');

  insert into public.flow_tasks (id, org_id, contact_id, kind, title_en, title_ar, note, due_at, status, data)
  values (gen_random_uuid(), s.org_id, v_contact, 'web_request', 'Website request', 'طلب من الموقع', v_note, now(),
          'open', jsonb_strip_nulls(jsonb_build_object('submission_id', v_sub, 'page', v_page, 'name', v_name,
                                                       'phone', v_phone, 'doctor_id', v_doctor, 'item_id', v_item,
                                                       'day', v_day)));

  insert into public.site_daily_stats (site_id, page_slug, day, org_id, submissions)
  values (s.id, v_page, v_today, s.org_id, 1)
  on conflict (site_id, page_slug, day) do update set submissions = public.site_daily_stats.submissions + 1;

  if v_cap is not null and v_used + 1 >= v_cap then
    update public.sites set form_state = 'closed_cap', updated_at = now() where id = s.id;
    insert into public.site_audit (org_id, site_id, action, detail)
    values (s.org_id, s.id, 'form_closed_cap', jsonb_build_object('cap', v_cap, 'used', v_used + 1));
  end if;
  return jsonb_build_object('ok', true);
end;
$function$;

-- ------------------------------------------------------------------------------------------------ rights
revoke all on function public._site_health_word(text) from public, anon, authenticated;
revoke all on function public._site_pixel(uuid) from public, anon, authenticated;
revoke all on function public.site_qr_hit(text, text, boolean) from public, anon, authenticated;
revoke all on function public.site_resolve(text) from public, anon, authenticated;
revoke all on function public.site_form_submit(text, jsonb, text, text) from public, anon, authenticated;
grant execute on function public.site_qr_hit(text, text, boolean) to service_role;
grant execute on function public.site_resolve(text) to service_role;
grant execute on function public.site_form_submit(text, jsonb, text, text) to service_role;
grant execute on function public._site_health_word(text) to service_role;

revoke all on function public.site_tracking_get(uuid) from public, anon;
revoke all on function public.site_pixel_set(uuid, text) from public, anon;
revoke all on function public.site_publish_extras(uuid) from public, anon;
revoke all on function public.site_variant_create(uuid, uuid) from public, anon;
revoke all on function public.site_variant_pick(uuid, uuid, text) from public, anon;
revoke all on function public.site_qr_list(uuid) from public, anon;
revoke all on function public.site_qr_create(uuid, text, text) from public, anon;
revoke all on function public.site_qr_rename(uuid, uuid, text) from public, anon;
revoke all on function public.site_qr_retire(uuid, uuid, boolean) from public, anon;
grant execute on function public.site_tracking_get(uuid) to authenticated;
grant execute on function public.site_pixel_set(uuid, text) to authenticated;
grant execute on function public.site_publish_extras(uuid) to authenticated;
grant execute on function public.site_variant_create(uuid, uuid) to authenticated;
grant execute on function public.site_variant_pick(uuid, uuid, text) to authenticated;
grant execute on function public.site_qr_list(uuid) to authenticated;
grant execute on function public.site_qr_create(uuid, text, text) to authenticated;
grant execute on function public.site_qr_rename(uuid, uuid, text) to authenticated;
grant execute on function public.site_qr_retire(uuid, uuid, boolean) to authenticated;
