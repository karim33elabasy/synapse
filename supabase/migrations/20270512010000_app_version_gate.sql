-- App version gate and offline lease (owner's requirements A-D, 2026-12-06).
--
-- 1. platform_settings key `app_versions` (no new table). Shape (every key present after a save):
--      {"min_supported":  {"default": "2.3.0", "windows": "…", "android": "…", "macos": "…", "linux": "…"},
--       "previous_min":   {…same shape…},   the minimum in force before `enforce_from` (kept by the server)
--       "enforce_from":   null | "2027-01-01T00:00:00Z",   when `min_supported` starts to apply
--       "latest":         {"version": "2.3.0", "notes_en": "", "notes_ar": ""},
--       "download_base":  "https://github.com/karim33elabasy/synapse/releases/download",
--       "download_page":  "https://github.com/karim33elabasy/synapse/releases",
--       "downloads":      {"windows"|"android"|"macos"|"linux": "https://…"},   optional full-URL overrides
--       "max_offline_days": 30}                                                1–90
--    Platform keys of min_supported are optional (the default applies). Defaults lock nobody: minimum 2.3.0 (the
--    version in the field), 30 days offline. No select policy: members read it through the signed lease
--    (Edge Function `app-lease`) and `app_version_status()`; the console through platform_app_versions_get.
-- 2. Which version is calling: the app sends `x-synapse-version` and `x-synapse-platform` on every request. A request
--    without them whose `x-client-info` is the Dart client (`supabase-dart/…`, `supabase-flutter/…`) is a build from
--    before this change and counts as 2.3.0 (decision: it keeps working until the owner raises the minimum above
--    2.3.0). Any other request (the console, Edge Functions, cron, SQL) is not the app and is never checked.
-- 3. Server enforcement: `stamp_server_received_at` (the BEFORE INSERT/UPDATE trigger on every synced table) now
--    calls `_app_version_assert()` first, so every write the app makes, through merge_row, record_money, any other
--    RPC or a direct insert, is refused for a version below the minimum, in the same transaction (nothing partly
--    written). Not checked: devices, member_devices, security_events (heartbeat, sign-in and PIN records, so the
--    console still sees which version a blocked PC runs). The error is SQLSTATE 53400 with the message
--    `app_version_unsupported` (detail: {"version","required"}): every build's upload classifier, the 2.3.0 one
--    included, treats a 53xxx code as temporary and RETRIES, so the change stays in the device's upload queue (it is
--    never parked or dropped) and goes up after the update.
-- 4. Lease: `app_lease_inputs(device, version, platform)` (as the caller) checks the member and the PC and returns what
--    the Edge Function `app-lease` signs (Ed25519). The signing seed is generated here, inside the database, in Vault
--    (`app_lease_seed`, 32 random bytes) and read only by the service role through `_app_lease_seed()`; it never leaves
--    the server. An Edge Function secret APP_LEASE_SEED, when set, takes precedence (key rotation, docs/SUPABASE.md).
-- 5. Console: platform_app_versions_get / platform_app_versions_set (platform admin, validated, platform_audit), called
--    by the platform-admin Edge Function (`versions_get`, `versions_set`).
-- Non-destructive: no drop, delete or truncate; the trigger function is patched in place on an exact anchor.

-- Versions are three whole numbers.
create or replace function public._semver_ok(p_v text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p_v is not null and p_v ~ '^[0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,6}$';
$$;

-- -1, 0 or 1; an invalid version counts as 0.0.0.
create or replace function public._semver_cmp(p_a text, p_b text)
returns integer
language sql
immutable
set search_path = ''
as $$
  with v as (
    select case when public._semver_ok(p_a) then string_to_array(p_a, '.')::integer[] else array[0, 0, 0] end a,
           case when public._semver_ok(p_b) then string_to_array(p_b, '.')::integer[] else array[0, 0, 0] end b
  )
  select case when a < b then -1 when a > b then 1 else 0 end from v;
$$;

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
           "downloads": {}, "max_offline_days": 30}'::jsonb;
$$;

insert into public.platform_settings (key, value) values ('app_versions', public._app_versions_default())
on conflict (key) do nothing;

-- The stored settings over the defaults.
create or replace function public._app_versions()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select public._app_versions_default()
         || coalesce((select s.value from public.platform_settings s where s.key = 'app_versions'), '{}'::jsonb);
$$;

-- The minimum for a platform in a map such as min_supported ({"default": …, "windows": …}).
create or replace function public._app_min_in(p_map jsonb, p_platform text)
returns text
language sql
immutable
set search_path = ''
as $$
  select coalesce(nullif(p_map ->> coalesce(p_platform, 'default'), ''), nullif(p_map ->> 'default', ''), '0.0.0');
$$;

-- The minimum in force for a platform at a time: min_supported from enforce_from on, previous_min before it.
create or replace function public._app_min_at(p_s jsonb, p_platform text, p_at timestamptz)
returns text
language sql
stable
set search_path = ''
as $$
  select case
    when nullif(p_s ->> 'enforce_from', '') is null or p_at >= (p_s ->> 'enforce_from')::timestamptz
      then public._app_min_in(p_s -> 'min_supported', p_platform)
    else public._app_min_in(coalesce(p_s -> 'previous_min', p_s -> 'min_supported'), p_platform)
  end;
$$;

-- The calling app: {"version", "platform", "legacy"}, or null when the request is not from the app.
create or replace function public._app_request()
returns jsonb
language plpgsql
stable
set search_path = ''
as $$
declare
  v_raw text := current_setting('request.headers', true);
  v_h jsonb;
  v_version text;
  v_platform text;
  v_info text;
begin
  if v_raw is null or v_raw = '' then
    return null;
  end if;
  begin
    v_h := v_raw::jsonb;
  exception when others then
    return null;
  end;
  if jsonb_typeof(v_h) <> 'object' then
    return null;
  end if;
  v_version := btrim(v_h ->> 'x-synapse-version');
  v_platform := lower(btrim(coalesce(v_h ->> 'x-synapse-platform', '')));
  v_info := coalesce(v_h ->> 'x-client-info', '');
  if v_platform not in ('windows', 'android', 'macos', 'linux', 'ios') then
    v_platform := coalesce(lower(substring(v_info from 'platform=([A-Za-z]+)')), 'default');
    if v_platform not in ('windows', 'android', 'macos', 'linux', 'ios') then
      v_platform := 'default';
    end if;
  end if;
  if v_version is not null and v_version <> '' then
    -- A version that is not three numbers is not a build of ours: it counts as 0.0.0.
    return jsonb_build_object('version', case when public._semver_ok(v_version) then v_version else '0.0.0' end,
                              'platform', v_platform, 'legacy', false);
  end if;
  if v_info like 'supabase-dart/%' or v_info like 'supabase-flutter/%' then
    return jsonb_build_object('version', '2.3.0', 'platform', v_platform, 'legacy', true);
  end if;
  return null;
end;
$$;

-- Refuses the request when the calling app is below the minimum in force (SQLSTATE 53400, retried by the app).
create or replace function public._app_version_assert()
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_req jsonb := public._app_request();
  v_min text;
begin
  if v_req is null then
    return;
  end if;
  v_min := public._app_min_at(public._app_versions(), v_req ->> 'platform', now());
  if public._semver_cmp(v_req ->> 'version', v_min) < 0 then
    raise exception 'app_version_unsupported' using errcode = '53400',
      detail = jsonb_build_object('version', v_req ->> 'version', 'required', v_min)::text,
      hint = v_min;
  end if;
end;
$$;
revoke all on function public._app_version_assert() from public;
grant execute on function public._app_version_assert() to anon, authenticated, service_role;

-- 3. The write trigger checks the version first (exact anchor; skipped when already patched).
do $mig$
declare
  v_def text := pg_get_functiondef('public.stamp_server_received_at()'::regprocedure);
  v_old text := E'  new.server_received_at := now();\n';
  v_new text := E'  new.server_received_at := now();\n'
             || E'  if tg_table_name not in (''devices'', ''member_devices'', ''security_events'') then\n'
             || E'    perform public._app_version_assert();\n'
             || E'  end if;\n';
begin
  if position('_app_version_assert' in v_def) > 0 then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_old, ''))) / length(v_old) <> 1 then
    raise exception 'stamp_server_received_at: anchor did not match exactly once (app version gate)';
  end if;
  execute replace(v_def, v_old, v_new);
end;
$mig$;

-- What the server sees of the calling app, for the app's diagnostics and the tests. Reveals only public facts.
create or replace function public.app_version_status()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_req jsonb := public._app_request();
  v_s jsonb := public._app_versions();
  v_min text;
begin
  if v_req is null then
    return jsonb_build_object('app', false, 'now', now());
  end if;
  v_min := public._app_min_at(v_s, v_req ->> 'platform', now());
  return jsonb_build_object('app', true, 'now', now(), 'version', v_req ->> 'version',
    'platform', v_req ->> 'platform', 'legacy', (v_req ->> 'legacy')::boolean, 'required', v_min,
    'supported', public._semver_cmp(v_req ->> 'version', v_min) >= 0,
    'latest', v_s -> 'latest' -> 'version');
end;
$$;
revoke all on function public.app_version_status() from public;
grant execute on function public.app_version_status() to anon, authenticated;

-- 4. The lease's facts, for the Edge Function `app-lease` acting as the member. Errors: not_allowed.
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
    'downloads', v_s -> 'downloads');
end;
$$;
revoke all on function public.app_lease_inputs(uuid, text, text) from public, anon;
grant execute on function public.app_lease_inputs(uuid, text, text) to authenticated;

-- The signing seed, created once inside the database. Only the service role (the Edge Function) reads it.
do $seed$
begin
  if not exists (select 1 from vault.secrets where name = 'app_lease_seed') then
    perform vault.create_secret(encode(extensions.gen_random_bytes(32), 'base64'), 'app_lease_seed',
      'Ed25519 seed of the app lease (Edge Function app-lease)');
  end if;
end;
$seed$;

create or replace function public._app_lease_seed()
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select d.decrypted_secret from vault.decrypted_secrets d where d.name = 'app_lease_seed';
$$;
revoke all on function public._app_lease_seed() from public, anon, authenticated;
grant execute on function public._app_lease_seed() to service_role;

-- 5. Console.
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
    -- PCs in use (not removed), by version and system, read only.
    'devices', coalesce((
      select jsonb_agg(jsonb_build_object('version', x.v, 'os', x.os, 'count', x.n, 'last_seen_at', x.seen)
                       order by x.n desc, x.v)
        from (select coalesce(d.app_version, '') v, coalesce(d.os, '') os, count(*)::integer n,
                     max(d.last_seen_at) seen
                from public.devices d
               where d.retired_at is null
               group by 1, 2) x), '[]'::jsonb));
end;
$$;
revoke all on function public.platform_app_versions_get() from public, anon;
grant execute on function public.platform_app_versions_get() to authenticated;

-- A https link of at most 300 characters.
create or replace function public._app_link_ok(p_url text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p_url is not null and char_length(p_url) <= 300
     and p_url ~ '^https://[A-Za-z0-9.-]+\.[A-Za-z]{2,}(:[0-9]{1,5})?(/[^[:space:]]*)?$';
$$;

-- Checks and saves the whole block; returns what was stored. Errors: not_allowed, invalid_value (detail names the
-- field). When enforce_from is in the future the minimum in force now is kept as previous_min, so the old floor
-- holds until then.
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
begin
  if not public.is_platform_admin() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_value is null or jsonb_typeof(p_value) <> 'object' then
    raise exception 'invalid_value' using errcode = 'P0001', detail = 'value';
  end if;
  if exists (select 1 from jsonb_object_keys(p_value) k
              where k not in ('min_supported', 'enforce_from', 'latest', 'download_base', 'download_page',
                              'downloads', 'max_offline_days')) then
    raise exception 'invalid_value' using errcode = 'P0001', detail = 'key';
  end if;

  -- The latest version and its notes.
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

  -- The minimum: a default and optional platforms, never above the latest version (nobody could update).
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

  -- When it applies: null or a time (at most a year ahead). The minimum in force now holds until then.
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

  -- Where to download.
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

  -- How long a PC may stay offline: 1 to 90 whole days.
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
