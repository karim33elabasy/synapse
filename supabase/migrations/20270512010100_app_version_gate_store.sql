-- Store-only install (owner's addition, 2026-12-06), folded into the version gate (20270512010000): the same
-- `app_versions` settings, the same lease, the same write check, the same lock screen.
--
-- 1. Settings (platform_settings `app_versions`) gain:
--      "store_only": {"windows": false, "android": false, "macos": false, "ios": false}   every one off by default
--      "store_urls": {"windows"|"android"|"macos"|"ios": "https://…"}                      empty by default
--      "play_integrity_enabled": false
--    Linux has no store: never enforced. A platform cannot be switched on without its store link (invalid_value,
--    detail `store_only.<platform>.no_url`): its users would be locked with nowhere to install from.
-- 2. Where a PC's app came from: `devices.install_source` (store | direct | sideload | unknown),
--    `install_verified` (true only when the server checked it cryptographically: Play Integrity or the App Store's
--    signed AppTransaction) and `install_checked_at`. Written only by the Edge Function `app-lease` with the service
--    role (`_app_lease_record`), never by the app.
-- 3. Writes: the same trigger refuses a write from the app when store-only is on for its platform and its PC's
--    recorded source is not `store` (a PC never recorded falls back to the app's own `x-synapse-source` header, a
--    build without it counts as not from the store). SQLSTATE 53400, message `install_source_not_allowed`: every
--    build retries, so nothing is parked or dropped. Not sticky: switching store-only off lets writes through at once.
-- 4. The lease inputs carry the store settings; the Edge Function decides the source (verified where it can) and
--    signs `install_allowed` / `store_url` into the lease.
-- Non-destructive: add column if not exists, create or replace, and an exact-anchor patch of the trigger function.

alter table public.devices
  add column if not exists install_source text
    check (install_source is null or install_source in ('store', 'direct', 'sideload', 'unknown')),
  add column if not exists install_verified boolean not null default false,
  add column if not exists install_checked_at timestamptz;

create or replace function public._app_versions_default()
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select '{"min_supported": {"default": "2.3.0"}, "previous_min": {"default": "2.3.0"}, "enforce_from": null,
           "latest": {"version": "2.3.0", "notes_en": "", "notes_ar": ""},
           "download_base": "https://github.com/karim33elabasy/synapse/releases/download",
           "download_page": "https://github.com/karim33elabasy/synapse/releases",
           "downloads": {}, "max_offline_days": 30,
           "store_only": {"windows": false, "android": false, "macos": false, "ios": false},
           "store_urls": {}, "play_integrity_enabled": false}'::jsonb;
$$;

-- Whether a source may run on a platform under the settings (linux and unknown platforms: always).
create or replace function public._app_install_allowed(p_s jsonb, p_platform text, p_source text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select case
    when p_platform not in ('windows', 'android', 'macos', 'ios') then true
    when coalesce((p_s -> 'store_only' ->> p_platform)::boolean, false) = false then true
    else p_source = 'store'
  end;
$$;

-- Refuses the request when store-only is on for the calling app's platform and its PC is not a store install.
-- [p_row_device] is the device_id of the row being written (text, may be empty or invalid).
create or replace function public._app_install_assert(p_row_device text)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_req jsonb := public._app_request();
  v_s jsonb;
  v_raw text := current_setting('request.headers', true);
  v_dev uuid;
  v_source text;
  v_text text;
begin
  if v_req is null then
    return;
  end if;
  v_s := public._app_versions();
  if public._app_install_allowed(v_s, v_req ->> 'platform', 'none') then
    return;
  end if;
  begin
    v_text := coalesce(nullif(btrim(v_raw::jsonb ->> 'x-synapse-device'), ''), nullif(p_row_device, ''));
    v_dev := v_text::uuid;
  exception when others then
    v_dev := null;
  end;
  if v_dev is not null then
    select d.install_source into v_source from public.devices d where d.id = v_dev;
  end if;
  if v_source is null then
    begin
      v_source := lower(btrim(v_raw::jsonb ->> 'x-synapse-source'));
    exception when others then
      v_source := null;
    end;
  end if;
  if not public._app_install_allowed(v_s, v_req ->> 'platform', coalesce(v_source, 'unknown')) then
    raise exception 'install_source_not_allowed' using errcode = '53400',
      detail = jsonb_build_object('platform', v_req ->> 'platform', 'source', coalesce(v_source, 'unknown'))::text;
  end if;
end;
$$;
revoke all on function public._app_install_assert(text) from public;
grant execute on function public._app_install_assert(text) to anon, authenticated, service_role;

-- The write trigger: the install check right after the version check (exact anchor; skipped when patched).
do $mig$
declare
  v_def text := pg_get_functiondef('public.stamp_server_received_at()'::regprocedure);
  v_old text := E'    perform public._app_version_assert();\n';
  v_new text := E'    perform public._app_version_assert();\n'
             || E'    perform public._app_install_assert(to_jsonb(new) ->> ''device_id'');\n';
begin
  if position('_app_install_assert' in v_def) > 0 then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_old, ''))) / length(v_old) <> 1 then
    raise exception 'stamp_server_received_at: anchor did not match exactly once (store-only install)';
  end if;
  execute replace(v_def, v_old, v_new);
end;
$mig$;

-- The lease's facts, now with the store settings.
create or replace function public.app_lease_inputs(p_device uuid, p_version text, p_platform text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_d public.devices;
  v_member uuid;
  v_s jsonb := public._app_versions();
  v_now_min jsonb := '{}'::jsonb;
  v_p text;
begin
  select * into v_d from public.devices where id = p_device;
  if auth.uid() is null or v_d.id is null or v_d.retired_at is not null or not public._session_ok() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  v_member := public.my_member_id(v_d.org_id);
  if v_member is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  foreach v_p in array array['default', 'windows', 'android', 'macos', 'linux'] loop
    v_now_min := v_now_min || jsonb_build_object(v_p, public._app_min_at(v_s, v_p, now()));
  end loop;
  return jsonb_build_object(
    'org_id', v_d.org_id,
    'device_id', v_d.id,
    'member_id', v_member,
    'now', now(),
    'app_version', case when public._semver_ok(p_version) then p_version else null end,
    'platform', case when p_platform in ('windows', 'android', 'macos', 'linux', 'ios') then p_platform else null end,
    'max_offline_days', (v_s ->> 'max_offline_days')::integer,
    'min_now', v_now_min,
    'min_next', jsonb_build_object(
      'default', public._app_min_in(v_s -> 'min_supported', 'default'),
      'windows', public._app_min_in(v_s -> 'min_supported', 'windows'),
      'android', public._app_min_in(v_s -> 'min_supported', 'android'),
      'macos', public._app_min_in(v_s -> 'min_supported', 'macos'),
      'linux', public._app_min_in(v_s -> 'min_supported', 'linux')),
    'enforce_from', v_s -> 'enforce_from',
    'latest', v_s -> 'latest',
    'download_base', v_s -> 'download_base',
    'download_page', v_s -> 'download_page',
    'downloads', v_s -> 'downloads',
    'store_only', v_s -> 'store_only',
    'store_urls', v_s -> 'store_urls',
    'play_integrity_enabled', coalesce((v_s ->> 'play_integrity_enabled')::boolean, false));
end;
$$;

-- What the Edge Function decided about a PC's install (service role only).
create or replace function public._app_lease_record(p_device uuid, p_source text, p_verified boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_source not in ('store', 'direct', 'sideload', 'unknown') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  update public.devices
     set install_source = p_source, install_verified = coalesce(p_verified, false), install_checked_at = now()
   where id = p_device;
end;
$$;
revoke all on function public._app_lease_record(uuid, text, boolean) from public, anon, authenticated;
grant execute on function public._app_lease_record(uuid, text, boolean) to service_role;

-- Console: also the PCs by system and install source.
create or replace function public.platform_app_versions_get()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_s jsonb := public._app_versions();
begin
  if not public.is_platform_admin() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  return jsonb_build_object(
    'settings', v_s,
    'updated_at', (select s.updated_at from public.platform_settings s where s.key = 'app_versions'),
    'in_force', jsonb_build_object(
      'default', public._app_min_at(v_s, 'default', now()),
      'windows', public._app_min_at(v_s, 'windows', now()),
      'android', public._app_min_at(v_s, 'android', now()),
      'macos', public._app_min_at(v_s, 'macos', now()),
      'linux', public._app_min_at(v_s, 'linux', now())),
    'now', now(),
    'devices', coalesce((
      select jsonb_agg(jsonb_build_object('version', x.v, 'os', x.os, 'count', x.n, 'last_seen_at', x.seen)
                       order by x.n desc, x.v)
        from (select coalesce(d.app_version, '') v, coalesce(d.os, '') os, count(*)::integer n,
                     max(d.last_seen_at) seen
                from public.devices d
               where d.retired_at is null
               group by 1, 2) x), '[]'::jsonb),
    'install_sources', coalesce((
      select jsonb_agg(jsonb_build_object('os', x.os, 'source', x.src, 'verified', x.ver, 'count', x.n)
                       order by x.os, x.src)
        from (select coalesce(d.os, '') os, coalesce(d.install_source, 'not_reported') src,
                     d.install_verified ver, count(*)::integer n
                from public.devices d
               where d.retired_at is null
               group by 1, 2, 3) x), '[]'::jsonb));
end;
$$;
revoke all on function public.platform_app_versions_get() from public, anon;
grant execute on function public.platform_app_versions_get() to authenticated;

-- Checks and saves the whole block (the version settings as before, plus the store settings).
create or replace function public.platform_app_versions_set(p_value jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor  uuid := (select auth.uid());
  v_before jsonb := public._app_versions();
  v_out    jsonb := public._app_versions_default();
  v_map    jsonb := '{}'::jsonb;
  v_prev   jsonb := '{}'::jsonb;
  v_k      text;
  v_v      jsonb;
  v_text   text;
  v_from   timestamptz;
  v_days   numeric;
  v_latest text;
  v_p      text;
  v_on     jsonb := '{"windows": false, "android": false, "macos": false, "ios": false}'::jsonb;
  v_urls   jsonb := '{}'::jsonb;
begin
  if not public.is_platform_admin() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_value is null or jsonb_typeof(p_value) <> 'object' then
    raise exception 'invalid_value' using errcode = 'P0001', detail = 'value';
  end if;
  if exists (select 1 from jsonb_object_keys(p_value) k
              where k not in ('min_supported', 'enforce_from', 'latest', 'download_base', 'download_page',
                              'downloads', 'max_offline_days', 'store_only', 'store_urls',
                              'play_integrity_enabled')) then
    raise exception 'invalid_value' using errcode = 'P0001', detail = 'key';
  end if;

  v_v := coalesce(p_value -> 'latest', '{}'::jsonb);
  if jsonb_typeof(v_v) <> 'object'
     or exists (select 1 from jsonb_object_keys(v_v) k where k not in ('version', 'notes_en', 'notes_ar')) then
    raise exception 'invalid_value' using errcode = 'P0001', detail = 'latest';
  end if;
  v_latest := btrim(coalesce(v_v ->> 'version', ''));
  if not public._semver_ok(v_latest) then
    raise exception 'invalid_value' using errcode = 'P0001', detail = 'latest.version';
  end if;
  foreach v_k in array array['notes_en', 'notes_ar'] loop
    if v_v ? v_k and (jsonb_typeof(v_v -> v_k) <> 'string' or char_length(v_v ->> v_k) > 2000) then
      raise exception 'invalid_value' using errcode = 'P0001', detail = 'latest.' || v_k;
    end if;
  end loop;
  v_out := jsonb_set(v_out, '{latest}', jsonb_build_object('version', v_latest,
    'notes_en', btrim(coalesce(v_v ->> 'notes_en', '')), 'notes_ar', btrim(coalesce(v_v ->> 'notes_ar', ''))));

  v_v := p_value -> 'min_supported';
  if v_v is null or jsonb_typeof(v_v) <> 'object' then
    raise exception 'invalid_value' using errcode = 'P0001', detail = 'min_supported';
  end if;
  for v_k, v_v in select * from jsonb_each(p_value -> 'min_supported') loop
    if v_k not in ('default', 'windows', 'android', 'macos', 'linux') then
      raise exception 'invalid_value' using errcode = 'P0001', detail = 'min_supported.' || v_k;
    end if;
    if jsonb_typeof(v_v) = 'null' or (jsonb_typeof(v_v) = 'string' and btrim(v_v #>> '{}') = '' and v_k <> 'default') then
      continue;
    end if;
    v_text := btrim(coalesce(v_v #>> '{}', ''));
    if jsonb_typeof(v_v) <> 'string' or not public._semver_ok(v_text) then
      raise exception 'invalid_value' using errcode = 'P0001', detail = 'min_supported.' || v_k;
    end if;
    if public._semver_cmp(v_text, v_latest) > 0 then
      raise exception 'invalid_value' using errcode = 'P0001', detail = 'min_supported.' || v_k || '.above_latest';
    end if;
    v_map := v_map || jsonb_build_object(v_k, v_text);
  end loop;
  if not v_map ? 'default' then
    raise exception 'invalid_value' using errcode = 'P0001', detail = 'min_supported.default';
  end if;
  v_out := jsonb_set(v_out, '{min_supported}', v_map);

  v_from := null;
  if p_value ? 'enforce_from' and jsonb_typeof(p_value -> 'enforce_from') <> 'null' then
    begin
      v_from := (p_value ->> 'enforce_from')::timestamptz;
    exception when others then
      raise exception 'invalid_value' using errcode = 'P0001', detail = 'enforce_from';
    end;
    if jsonb_typeof(p_value -> 'enforce_from') <> 'string' or v_from > now() + interval '366 days' then
      raise exception 'invalid_value' using errcode = 'P0001', detail = 'enforce_from';
    end if;
  end if;
  if v_from is not null and v_from > now() then
    foreach v_p in array array['default', 'windows', 'android', 'macos', 'linux'] loop
      v_prev := v_prev || jsonb_build_object(v_p, public._app_min_at(v_before, v_p, now()));
    end loop;
    v_out := jsonb_set(v_out, '{enforce_from}', to_jsonb(v_from));
  else
    v_prev := v_map;
    v_out := jsonb_set(v_out, '{enforce_from}', case when v_from is null then 'null'::jsonb else to_jsonb(v_from) end);
  end if;
  v_out := jsonb_set(v_out, '{previous_min}', v_prev);

  foreach v_k in array array['download_base', 'download_page'] loop
    if p_value ? v_k then
      v_text := btrim(coalesce(p_value ->> v_k, ''));
      if jsonb_typeof(p_value -> v_k) <> 'string' or not public._app_link_ok(v_text) then
        raise exception 'invalid_value' using errcode = 'P0001', detail = v_k;
      end if;
      v_out := jsonb_set(v_out, array[v_k], to_jsonb(rtrim(v_text, '/')));
    end if;
  end loop;
  v_map := '{}'::jsonb;
  if p_value ? 'downloads' then
    if jsonb_typeof(p_value -> 'downloads') <> 'object' then
      raise exception 'invalid_value' using errcode = 'P0001', detail = 'downloads';
    end if;
    for v_k, v_v in select * from jsonb_each(p_value -> 'downloads') loop
      if v_k not in ('windows', 'android', 'macos', 'linux') or jsonb_typeof(v_v) <> 'string' then
        raise exception 'invalid_value' using errcode = 'P0001', detail = 'downloads.' || v_k;
      end if;
      v_text := btrim(v_v #>> '{}');
      if v_text = '' then
        continue;
      end if;
      if not public._app_link_ok(v_text) then
        raise exception 'invalid_value' using errcode = 'P0001', detail = 'downloads.' || v_k;
      end if;
      v_map := v_map || jsonb_build_object(v_k, v_text);
    end loop;
  end if;
  v_out := jsonb_set(v_out, '{downloads}', v_map);

  if p_value ? 'max_offline_days' then
    if jsonb_typeof(p_value -> 'max_offline_days') <> 'number' then
      raise exception 'invalid_value' using errcode = 'P0001', detail = 'max_offline_days';
    end if;
    v_days := (p_value ->> 'max_offline_days')::numeric;
    if v_days <> trunc(v_days) or v_days < 1 or v_days > 90 then
      raise exception 'invalid_value' using errcode = 'P0001', detail = 'max_offline_days';
    end if;
    v_out := jsonb_set(v_out, '{max_offline_days}', to_jsonb(v_days::integer));
  end if;

  -- Store links: https, per store platform.
  if p_value ? 'store_urls' then
    if jsonb_typeof(p_value -> 'store_urls') <> 'object' then
      raise exception 'invalid_value' using errcode = 'P0001', detail = 'store_urls';
    end if;
    for v_k, v_v in select * from jsonb_each(p_value -> 'store_urls') loop
      if v_k not in ('windows', 'android', 'macos', 'ios') or jsonb_typeof(v_v) <> 'string' then
        raise exception 'invalid_value' using errcode = 'P0001', detail = 'store_urls.' || v_k;
      end if;
      v_text := btrim(v_v #>> '{}');
      if v_text = '' then
        continue;
      end if;
      if not public._app_link_ok(v_text) then
        raise exception 'invalid_value' using errcode = 'P0001', detail = 'store_urls.' || v_k;
      end if;
      v_urls := v_urls || jsonb_build_object(v_k, v_text);
    end loop;
  end if;
  v_out := jsonb_set(v_out, '{store_urls}', v_urls);

  -- Store only: per store platform, never without its link.
  if p_value ? 'store_only' then
    if jsonb_typeof(p_value -> 'store_only') <> 'object' then
      raise exception 'invalid_value' using errcode = 'P0001', detail = 'store_only';
    end if;
    for v_k, v_v in select * from jsonb_each(p_value -> 'store_only') loop
      if v_k not in ('windows', 'android', 'macos', 'ios') or jsonb_typeof(v_v) <> 'boolean' then
        raise exception 'invalid_value' using errcode = 'P0001', detail = 'store_only.' || v_k;
      end if;
      if (v_v #>> '{}')::boolean and not v_urls ? v_k then
        raise exception 'invalid_value' using errcode = 'P0001', detail = 'store_only.' || v_k || '.no_url';
      end if;
      v_on := jsonb_set(v_on, array[v_k], v_v);
    end loop;
  end if;
  v_out := jsonb_set(v_out, '{store_only}', v_on);

  if p_value ? 'play_integrity_enabled' then
    if jsonb_typeof(p_value -> 'play_integrity_enabled') <> 'boolean' then
      raise exception 'invalid_value' using errcode = 'P0001', detail = 'play_integrity_enabled';
    end if;
    v_out := jsonb_set(v_out, '{play_integrity_enabled}', p_value -> 'play_integrity_enabled');
  end if;

  insert into public.platform_settings (key, value, updated_at)
  values ('app_versions', v_out, now())
  on conflict (key) do update set value = excluded.value, updated_at = now();

  insert into public.platform_audit (admin_id, action, org_id, detail)
  values (v_actor, 'app_versions_set', null, jsonb_build_object('before', v_before, 'after', v_out));
  return v_out;
end;
$$;
revoke all on function public.platform_app_versions_set(jsonb) from public, anon;
grant execute on function public.platform_app_versions_set(jsonb) to authenticated;
