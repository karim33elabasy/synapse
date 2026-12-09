-- specs/028 US1 + US6: the Tech Provider app. One Meta app, one app secret, one webhook address for every clinic;
-- the clinic owner connects with one button (Embedded Signup / Facebook Login for Business). The per-clinic manual
-- connection of spec 016 keeps working: nothing of it is changed.
-- Non-destructive: new columns, new tables, new functions, wider CHECKs.

-- 1. Connections: what the embedded flow knows about each asset.
alter table public.channel_connections
  add column if not exists provider              text not null default 'manual',
  add column if not exists meta_business_id      text,
  add column if not exists meta_user_id          text,
  add column if not exists asset_name            text,
  add column if not exists verified_name         text,
  add column if not exists scopes                text[] not null default '{}',
  add column if not exists webhook_subscribed_at timestamptz,
  add column if not exists webhook_last_at       timestamptz,
  add column if not exists registered_at         timestamptz,
  add column if not exists last_error            text,
  add column if not exists last_error_at         timestamptz,
  add column if not exists connected_by          uuid,
  add column if not exists connected_at          timestamptz;

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'channel_connections_provider_check') then
    alter table public.channel_connections add constraint channel_connections_provider_check
      check (provider in ('manual', 'embedded'));
  end if;
  alter table public.channel_connections drop constraint if exists channel_connections_broken_reason_check;
  alter table public.channel_connections add constraint channel_connections_broken_reason_check
    check (broken_reason is null or broken_reason in ('token_expired', 'token_expiring', 'signature_failed',
      'number_removed', 'payment_missing', 'permission_missing', 'webhook_unsubscribed', 'account_restricted',
      'disconnected_by_meta'));
  if not exists (select 1 from pg_constraint where conname = 'channel_connections_last_error_len') then
    alter table public.channel_connections add constraint channel_connections_last_error_len
      check (last_error is null or char_length(last_error) <= 120);
  end if;
end $$;

-- A Page or an Instagram account belongs to one clinic at a time.
create unique index if not exists channel_connections_page_one on public.channel_connections (page_id)
  where channel = 'messenger' and page_id is not null and deleted_at is null;
create unique index if not exists channel_connections_ig_one on public.channel_connections (ig_user_id)
  where channel = 'instagram' and ig_user_id is not null and deleted_at is null;
create index if not exists channel_connections_business_idx on public.channel_connections (business_id)
  where business_id is not null and deleted_at is null;

-- 2. Raw events: retries with backoff, then dead.
alter table public.wa_raw_events
  add column if not exists attempts    integer not null default 0,
  add column if not exists next_try_at timestamptz,
  add column if not exists source      text;
create index if not exists wa_raw_events_retry on public.wa_raw_events (next_try_at) where next_try_at is not null;

-- 3. One connect attempt (server only).
create table if not exists public.meta_connect_sessions (
  id          uuid primary key default gen_random_uuid(),
  org_id      uuid not null references public.organizations (id) on delete cascade,
  member_id   uuid not null,
  secret_hash text not null,
  status      text not null default 'pending' check (status in ('pending', 'working', 'done', 'failed')),
  result      jsonb,
  error       text check (error is null or char_length(error) <= 200),
  created_at  timestamptz not null default now(),
  expires_at  timestamptz not null default now() + interval '15 minutes',
  used_at     timestamptz
);
create index if not exists meta_connect_sessions_org on public.meta_connect_sessions (org_id, created_at desc);
alter table public.meta_connect_sessions enable row level security;
revoke all on public.meta_connect_sessions from public, anon, authenticated;

-- 4. Meta's deauthorize / data-deletion callbacks (server only; the team reads them in the console).
create table if not exists public.meta_data_requests (
  id           uuid primary key default gen_random_uuid(),
  kind         text not null check (kind in ('deauthorize', 'data_deletion')),
  meta_user_id text not null,
  code         text not null unique,
  status       text not null default 'received' check (status in ('received', 'done')),
  created_at   timestamptz not null default now()
);
alter table public.meta_data_requests enable row level security;
revoke all on public.meta_data_requests from public, anon, authenticated;

-- 5. Problems the clinic must see (token expired, webhook dead letter, AI stopped ...). Synced.
create table if not exists public.channel_errors (
  id            uuid primary key default gen_random_uuid(),
  org_id        uuid not null references public.organizations (id) on delete cascade,
  connection_id uuid,
  kind          text not null check (kind in ('connect', 'webhook', 'send', 'ai', 'comment', 'kb', 'health')),
  code          text not null check (char_length(code) between 2 and 60),
  detail        text check (detail is null or char_length(detail) <= 300),
  count         integer not null default 1,
  first_at      timestamptz not null default now(),
  last_at       timestamptz not null default now(),
  resolved_at   timestamptz,
  resolved_by   uuid,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  deleted_at    timestamptz,
  server_received_at timestamptz not null default now()
);
create unique index if not exists channel_errors_open on public.channel_errors
  (org_id, coalesce(connection_id, '00000000-0000-0000-0000-000000000000'::uuid), kind, code) where resolved_at is null;
create index if not exists channel_errors_org on public.channel_errors (org_id, last_at desc);
drop trigger if exists channel_errors_stamp on public.channel_errors;
create trigger channel_errors_stamp before insert or update on public.channel_errors
  for each row execute function public.stamp_server_received_at();
alter table public.channel_errors enable row level security;
revoke all on public.channel_errors from public, anon, authenticated;
grant select on public.channel_errors to authenticated;
drop policy if exists channel_errors_select on public.channel_errors;
create policy channel_errors_select on public.channel_errors for select to authenticated
  using (org_id in (select public.my_org_ids()));

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'powersync')
     and not exists (select 1 from pg_publication_tables where pubname = 'powersync' and schemaname = 'public'
                     and tablename = 'channel_errors') then
    execute 'alter publication powersync add table public.channel_errors';
  end if;
end $$;

create or replace function public.channel_error_add(p_org uuid, p_connection uuid, p_kind text, p_code text, p_detail text)
returns void
language plpgsql
security definer
set search_path to ''
as $$
begin
  if p_org is null or p_code is null then return; end if;
  insert into public.channel_errors (org_id, connection_id, kind, code, detail)
  values (p_org, p_connection, p_kind, left(p_code, 60), left(p_detail, 300))
  on conflict (org_id, coalesce(connection_id, '00000000-0000-0000-0000-000000000000'::uuid), kind, code)
    where resolved_at is null
  do update set count = public.channel_errors.count + 1, last_at = now(), updated_at = now(),
                detail = coalesce(excluded.detail, public.channel_errors.detail);
  if p_connection is not null then
    update public.channel_connections set last_error = left(p_code, 120), last_error_at = now(), updated_at = now()
     where id = p_connection;
  end if;
end;
$$;

create or replace function public.channel_error_clear(p_org uuid, p_connection uuid, p_kind text, p_code text)
returns void
language sql
security definer
set search_path to ''
as $$
  update public.channel_errors set resolved_at = now(), updated_at = now()
   where org_id = p_org and resolved_at is null and kind = p_kind
     and (p_code is null or code = p_code)
     and (p_connection is null or connection_id = p_connection);
$$;

-- The owner hides a problem they have read.
create or replace function public.channel_error_dismiss(p_id uuid)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_org uuid := (select e.org_id from public.channel_errors e where e.id = p_id);
begin
  if v_org is null or public.my_member_id(v_org) is null or not public.has_permission(v_org, 'settings.clinic') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  update public.channel_errors set resolved_at = now(), resolved_by = public.my_member_id(v_org), updated_at = now()
   where id = p_id and resolved_at is null;
end;
$$;

-- 6. The app's settings. Not secret: platform_settings.meta_app. Secret: Vault meta_app_secret, meta_verify_token.
create or replace function public._meta_secret(p_name text, p_make boolean)
returns text
language plpgsql
security definer
set search_path to ''
as $$
declare
  v text := (select d.decrypted_secret from vault.decrypted_secrets d where d.name = p_name);
begin
  if v is null and p_make then
    v := encode(extensions.gen_random_bytes(24), 'hex');
    perform vault.create_secret(v, p_name, 'Meta platform (specs/028)');
  end if;
  return v;
end;
$$;

-- Everything the Edge Functions need (service role only: it carries the app secret).
create or replace function public.meta_app_config()
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
declare
  s jsonb := coalesce((select p.value from public.platform_settings p where p.key = 'meta_app'), '{}'::jsonb);
begin
  return jsonb_build_object(
    'app_id', nullif(s ->> 'app_id', ''),
    'es_config_id', nullif(s ->> 'es_config_id', ''),
    'fb_config_id', nullif(s ->> 'fb_config_id', ''),
    'graph_version', coalesce(nullif(s ->> 'graph_version', ''), 'v26.0'),
    'connect_url', coalesce(nullif(s ->> 'connect_url', ''), 'https://app.bondxtech.com/meta/connect.html'),
    'app_secret', public._meta_secret('meta_app_secret', false),
    'verify_token', public._meta_secret('meta_verify_token', true));
end;
$$;

-- The console: what is set (never the secret itself), the webhook address and its verify token.
create or replace function public.platform_meta_get()
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
declare
  c jsonb;
  v_url text := (select s.value #>> '{}' from public.platform_settings s where s.key = 'engine_functions_url');
begin
  perform public.admin_assert();
  c := public.meta_app_config();
  return (c - 'app_secret') || jsonb_build_object(
    'has_secret', c ->> 'app_secret' is not null,
    'webhook_url', rtrim(coalesce(v_url, ''), '/') || '/meta-webhook',
    'deauth_url', rtrim(coalesce(v_url, ''), '/') || '/meta-webhook/deauth',
    'data_deletion_url', rtrim(coalesce(v_url, ''), '/') || '/meta-webhook/data-deletion',
    'connected', (select count(*) from public.channel_connections x
                   where x.provider = 'embedded' and x.status = 'connected' and x.deleted_at is null),
    'requests', (select coalesce(jsonb_agg(jsonb_build_object('kind', r.kind, 'code', r.code, 'status', r.status,
                                                                'at', r.created_at) order by r.created_at desc), '[]'::jsonb)
                   from (select * from public.meta_data_requests order by created_at desc limit 20) r));
end;
$$;

create or replace function public.platform_meta_set(p_value jsonb)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
declare
  v jsonb;
begin
  perform public.admin_assert();
  if jsonb_typeof(p_value) is distinct from 'object'
     or coalesce(p_value ->> 'app_id', '') !~ '^[0-9]{0,30}$'
     or coalesce(p_value ->> 'es_config_id', '') !~ '^[0-9]{0,30}$'
     or coalesce(p_value ->> 'fb_config_id', '') !~ '^[0-9]{0,30}$'
     or coalesce(p_value ->> 'graph_version', '') !~ '^(|v[0-9]{1,2}\.[0-9])$'
     or coalesce(p_value ->> 'connect_url', '') !~ '^(|https://[a-z0-9.-]{3,100}(/[A-Za-z0-9._/-]{0,100})?)$' then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  v := jsonb_build_object('app_id', coalesce(p_value ->> 'app_id', ''), 'es_config_id', coalesce(p_value ->> 'es_config_id', ''),
                          'fb_config_id', coalesce(p_value ->> 'fb_config_id', ''),
                          'graph_version', coalesce(p_value ->> 'graph_version', ''),
                          'connect_url', coalesce(p_value ->> 'connect_url', ''));
  insert into public.platform_settings (key, value) values ('meta_app', v)
  on conflict (key) do update set value = excluded.value, updated_at = now();
  perform public.admin_log('meta_app_set', null, v);
  return public.platform_meta_get();
end;
$$;

create or replace function public.platform_meta_set_secret(p_secret text)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_id uuid := (select v.id from vault.secrets v where v.name = 'meta_app_secret');
begin
  perform public.admin_assert();
  if coalesce(char_length(p_secret), 0) not between 16 and 200 or p_secret ~ '\s' then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if v_id is null then
    perform vault.create_secret(p_secret, 'meta_app_secret', 'Meta app secret (specs/028)');
  else
    perform vault.update_secret(v_id, p_secret);
  end if;
  perform public.admin_log('meta_app_secret_set', null, '{}'::jsonb);
end;
$$;

-- 7. Sessions.
create or replace function public.meta_session_start(p_org uuid, p_member uuid, p_hash text)
returns uuid
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_id uuid := gen_random_uuid();
begin
  if not exists (select 1 from public.members m where m.id = p_member and m.org_id = p_org and m.is_active)
     or coalesce(p_hash, '') !~ '^[0-9a-f]{64}$' then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  -- At most 10 attempts an hour per clinic.
  if (select count(*) from public.meta_connect_sessions s where s.org_id = p_org and s.created_at > now() - interval '1 hour') >= 10 then
    raise exception 'limited' using errcode = 'P0001';
  end if;
  delete from public.meta_connect_sessions where created_at < now() - interval '7 days';
  insert into public.meta_connect_sessions (id, org_id, member_id, secret_hash) values (v_id, p_org, p_member, p_hash);
  return v_id;
end;
$$;

-- The session of a browser page (its secret's hash), while it is alive. p_claim marks it as being exchanged.
create or replace function public.meta_session_get(p_id uuid, p_hash text, p_claim boolean)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
declare
  s public.meta_connect_sessions;
begin
  select * into s from public.meta_connect_sessions where id = p_id and secret_hash = p_hash for update;
  if s.id is null or s.expires_at < now() then
    return null;
  end if;
  if p_claim then
    update public.meta_connect_sessions set status = 'working', used_at = now() where id = s.id;
  end if;
  return jsonb_build_object('id', s.id, 'org_id', s.org_id, 'member_id', s.member_id, 'status', s.status,
                            'clinic', (select o.name from public.organizations o where o.id = s.org_id));
end;
$$;

create or replace function public.meta_session_finish(p_id uuid, p_ok boolean, p_result jsonb, p_error text)
returns void
language sql
security definer
set search_path to ''
as $$
  update public.meta_connect_sessions
     set status = case when p_ok then 'done' else 'failed' end, result = p_result, error = left(p_error, 200),
         expires_at = case when p_ok then now() + interval '5 minutes' else expires_at end
   where id = p_id;
$$;

-- What the app polls: the last attempt of the clinic (the caller must hold settings.clinic).
create or replace function public.meta_session_status(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path to ''
as $$
begin
  if public.my_member_id(p_org) is null or not public.has_permission(p_org, 'settings.clinic') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  return (select jsonb_build_object('id', s.id, 'status', s.status, 'error', s.error, 'result', s.result,
                                    'created_at', s.created_at)
            from public.meta_connect_sessions s where s.org_id = p_org order by s.created_at desc limit 1);
end;
$$;

-- 8. Tokens. One Vault secret per connection; the clinic_key of an embedded connection is never a receiving path.
create or replace function public._meta_conn_token_put(p_connection uuid, p_org uuid, p_token text)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  s public.channel_secrets;
  v_id uuid;
begin
  if coalesce(char_length(p_token), 0) not between 20 and 2000 or p_token ~ '\s' then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  select * into s from public.channel_secrets where connection_id = p_connection;
  if s.token_secret_id is not null and exists (select 1 from vault.secrets v where v.id = s.token_secret_id
                                                and v.name = 'meta_token_' || p_connection::text) then
    perform vault.update_secret(s.token_secret_id, p_token);
    update public.channel_secrets set signature_failures = 0, updated_at = now() where connection_id = p_connection;
    return;
  end if;
  v_id := (select v.id from vault.secrets v where v.name = 'meta_token_' || p_connection::text);
  if v_id is null then
    v_id := vault.create_secret(p_token, 'meta_token_' || p_connection::text, 'Meta token of one connection (specs/028)');
  else
    perform vault.update_secret(v_id, p_token);
  end if;
  insert into public.channel_secrets (connection_id, org_id, clinic_key, token_secret_id)
  values (p_connection, p_org, 'emb:' || p_connection::text, v_id)
  on conflict (connection_id) do update set token_secret_id = excluded.token_secret_id, signature_failures = 0,
                                            updated_at = now();
end;
$$;

-- The two-step PIN of a WhatsApp number we register (kept in Vault; made once).
create or replace function public.meta_wa_pin(p_connection uuid)
returns text
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_name text := 'meta_wa_pin_' || p_connection::text;
  v text := (select d.decrypted_secret from vault.decrypted_secrets d where d.name = v_name);
begin
  if v is null then
    v := lpad((('x' || encode(extensions.gen_random_bytes(4), 'hex'))::bit(32)::bigint % 1000000)::text, 6, '0');
    perform vault.create_secret(v, v_name, 'WhatsApp two-step PIN (specs/028)');
  end if;
  return v;
end;
$$;

-- 9. Save what the embedded flow found. p_assets:
--   { business_id, user_id, scopes[], token_expires_at,
--     whatsapp:  { waba_id, phone_number_id, display_phone, verified_name, token, subscribed, registered },
--     page:      { id, name, token, subscribed },
--     instagram: { id, username } }
-- An asset that belongs to another clinic raises asset_in_use. Returns the clinic's connections.
create or replace function public.meta_platform_save(p_org uuid, p_member uuid, p_assets jsonb)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
declare
  w jsonb := p_assets -> 'whatsapp';
  pg jsonb := p_assets -> 'page';
  ig jsonb := p_assets -> 'instagram';
  v_scopes text[] := coalesce((select array_agg(x) from jsonb_array_elements_text(coalesce(p_assets -> 'scopes', '[]'::jsonb)) x), '{}');
  v_exp timestamptz := nullif(p_assets ->> 'token_expires_at', '')::timestamptz;
  v_conn uuid;
  v_ch text;
  v_tok text;
begin
  if not exists (select 1 from public.members m where m.id = p_member and m.org_id = p_org and m.is_active) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if w is not null and (coalesce(w ->> 'phone_number_id', '') !~ '^[0-9]{5,30}$' or coalesce(w ->> 'waba_id', '') !~ '^[0-9]{5,30}$') then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if pg is not null and coalesce(pg ->> 'id', '') !~ '^[0-9]{5,30}$' then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if ig is not null and coalesce(ig ->> 'id', '') !~ '^[0-9]{5,30}$' then
    ig := null;
  end if;
  if (w is not null and exists (select 1 from public.channel_connections c where c.phone_number_id = w ->> 'phone_number_id'
                                 and c.org_id <> p_org and c.deleted_at is null))
     or (pg is not null and exists (select 1 from public.channel_connections c where c.page_id = pg ->> 'id'
                                     and c.channel = 'messenger' and c.org_id <> p_org and c.deleted_at is null))
     or (ig is not null and exists (select 1 from public.channel_connections c where c.ig_user_id = ig ->> 'id'
                                     and c.channel = 'instagram' and c.org_id <> p_org and c.deleted_at is null)) then
    raise exception 'asset_in_use' using errcode = 'P0001';
  end if;

  foreach v_ch in array array['whatsapp', 'messenger', 'instagram'] loop
    continue when (v_ch = 'whatsapp' and w is null) or (v_ch = 'messenger' and pg is null)
                  or (v_ch = 'instagram' and (ig is null or pg is null));
    v_tok := case when v_ch = 'whatsapp' then w ->> 'token' else pg ->> 'token' end;
    continue when v_tok is null;
    select id into v_conn from public.channel_connections where org_id = p_org and channel = v_ch and deleted_at is null;
    if v_conn is null then
      v_conn := gen_random_uuid();
      insert into public.channel_connections (id, org_id, channel, status, created_by, updated_by)
      values (v_conn, p_org, v_ch, 'not_connected', p_member, p_member);
    end if;
    update public.channel_connections set
      provider = 'embedded', status = 'connected', broken_reason = null, setup_error = null,
      last_error = null, last_error_at = null,
      meta_business_id = nullif(p_assets ->> 'business_id', ''), meta_user_id = nullif(p_assets ->> 'user_id', ''),
      scopes = v_scopes, token_expires_at = v_exp, connected_by = p_member, connected_at = now(), checked_at = now(),
      phone_number_id = case when v_ch = 'whatsapp' then w ->> 'phone_number_id' else phone_number_id end,
      business_id = case when v_ch = 'whatsapp' then w ->> 'waba_id' else business_id end,
      page_id = case when v_ch = 'whatsapp' then page_id else pg ->> 'id' end,
      ig_user_id = case when v_ch = 'instagram' then ig ->> 'id' else ig_user_id end,
      display_phone = left(case v_ch when 'whatsapp' then coalesce(w ->> 'display_phone', display_phone)
                                     when 'messenger' then coalesce(pg ->> 'name', display_phone)
                                     else coalesce('@' || nullif(ig ->> 'username', ''), display_phone) end, 40),
      asset_name = left(case v_ch when 'whatsapp' then w ->> 'verified_name' when 'messenger' then pg ->> 'name'
                                  else ig ->> 'username' end, 120),
      verified_name = case when v_ch = 'whatsapp' then left(w ->> 'verified_name', 120) else verified_name end,
      webhook_subscribed_at = case when coalesce((case when v_ch = 'whatsapp' then w else pg end ->> 'subscribed')::boolean, false)
                                   then now() else null end,
      registered_at = case when v_ch = 'whatsapp' and coalesce((w ->> 'registered')::boolean, false) then now()
                           else registered_at end,
      updated_at = now(), updated_by = p_member
    where id = v_conn;
    perform public._meta_conn_token_put(v_conn, p_org, v_tok);
    perform public.channel_error_clear(p_org, v_conn, 'connect', null);
    perform public.channel_error_clear(p_org, v_conn, 'health', null);
    if not coalesce((case when v_ch = 'whatsapp' then w else pg end ->> 'subscribed')::boolean, false) then
      perform public.channel_error_add(p_org, v_conn, 'connect', 'webhook_unsubscribed', null);
    end if;
  end loop;
  return (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'channel', c.channel, 'status', c.status,
                                                       'name', coalesce(c.asset_name, c.display_phone))), '[]'::jsonb)
            from public.channel_connections c where c.org_id = p_org and c.deleted_at is null);
end;
$$;

-- 10. Disconnect: the tokens leave Vault, the asset ids are freed, the row and every conversation stay.
create or replace function public.meta_platform_disconnect(p_org uuid, p_member uuid, p_channels text[], p_reason text)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  c record;
begin
  for c in select x.id, s.token_secret_id from public.channel_connections x
             left join public.channel_secrets s on s.connection_id = x.id
            where x.org_id = p_org and x.provider = 'embedded' and x.deleted_at is null
              and x.channel = any (p_channels) loop
    delete from public.channel_secrets where connection_id = c.id;
    delete from vault.secrets where id = c.token_secret_id or name = 'meta_wa_pin_' || c.id::text;
    update public.channel_connections set status = 'not_connected', broken_reason = null, phone_number_id = null,
           business_id = null, page_id = null, ig_user_id = null, webhook_subscribed_at = null, token_expires_at = null,
           last_error = left('disconnected: ' || coalesce(p_reason, ''), 120), last_error_at = now(),
           updated_at = now(), updated_by = p_member
     where id = c.id;
    update public.channel_errors set resolved_at = now(), updated_at = now() where connection_id = c.id and resolved_at is null;
  end loop;
end;
$$;

-- 11. Health written by meta-connect (daily and "Check now"). p: { status, broken_reason, error, subscribed,
-- token_expires_at, name, verified_name }. WhatsApp quality goes through the existing wa_health_save.
create or replace function public.meta_health_save(p_connection uuid, p jsonb)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_org uuid := (select org_id from public.channel_connections where id = p_connection);
  v_broken text := nullif(p ->> 'broken_reason', '');
begin
  if v_org is null then return; end if;
  update public.channel_connections set
    status = case when v_broken is not null then 'broken' when status = 'broken' then 'connected' else status end,
    broken_reason = v_broken,
    webhook_subscribed_at = case when p ? 'subscribed' then
        case when (p ->> 'subscribed')::boolean then coalesce(webhook_subscribed_at, now()) else null end
      else webhook_subscribed_at end,
    token_expires_at = case when p ? 'token_expires_at' then nullif(p ->> 'token_expires_at', '')::timestamptz
                            else token_expires_at end,
    asset_name = coalesce(left(nullif(p ->> 'name', ''), 120), asset_name),
    verified_name = coalesce(left(nullif(p ->> 'verified_name', ''), 120), verified_name),
    registered_at = case when p ->> 'registered' = 'true' then coalesce(registered_at, now()) else registered_at end,
    checked_at = now(), updated_at = now()
  where id = p_connection;
  if v_broken is not null then
    perform public.channel_error_add(v_org, p_connection, 'health', v_broken, left(p ->> 'error', 300));
  else
    perform public.channel_error_clear(v_org, p_connection, 'health', null);
    update public.channel_connections set last_error = null, last_error_at = null where id = p_connection;
  end if;
end;
$$;

-- Embedded connections with their token, for the health run (service role).
create or replace function public.meta_health_targets(p_org uuid)
returns table (connection_id uuid, org_id uuid, channel text, phone_number_id text, waba_id text, page_id text,
               ig_user_id text, token text)
language sql
stable
security definer
set search_path to ''
as $$
  select c.id, c.org_id, c.channel, c.phone_number_id, c.business_id, c.page_id, c.ig_user_id,
         (select d.decrypted_secret from vault.decrypted_secrets d where d.id = s.token_secret_id)
    from public.channel_connections c join public.channel_secrets s on s.connection_id = c.id
   where c.provider = 'embedded' and c.deleted_at is null and c.status <> 'not_connected'
     and (p_org is null or c.org_id = p_org)
$$;

-- 12. Webhook routing: the connection of an asset id (phone number id, WABA id, Page id, Instagram id).
create or replace function public.meta_route(p_object text, p_ids text[])
returns table (asset_id text, connection_id uuid, org_id uuid, channel text)
language sql
stable
security definer
set search_path to ''
as $$
  select x.asset_id, c.id, c.org_id, c.channel
    from unnest(p_ids) as x(asset_id)
    join public.channel_connections c on c.deleted_at is null and c.status <> 'not_connected' and (
         (p_object = 'whatsapp_business_account' and c.channel = 'whatsapp'
            and (c.phone_number_id = x.asset_id or c.business_id = x.asset_id))
      or (p_object = 'page' and c.channel = 'messenger' and c.page_id = x.asset_id)
      or (p_object = 'instagram' and c.channel = 'instagram' and c.ig_user_id = x.asset_id))
$$;

create or replace function public.meta_webhook_seen(p_connections uuid[])
returns void
language sql
security definer
set search_path to ''
as $$
  update public.channel_connections set webhook_last_at = now()
   where id = any (p_connections) and (webhook_last_at is null or webhook_last_at < now() - interval '1 minute');
$$;

-- An event that could not be routed or stored: kept and retried (1 min, 5 min, 30 min, 2 h, 12 h), then dead.
create or replace function public.meta_raw_keep(p_connection uuid, p_body jsonb, p_detail text)
returns void
language sql
security definer
set search_path to ''
as $$
  insert into public.wa_raw_events (connection_id, body, result, detail, source, next_try_at)
  values (p_connection, p_body, 'error', left(p_detail, 300), 'meta-webhook', now() + interval '1 minute');
$$;

create or replace function public.meta_raw_due(p_limit integer)
returns table (id bigint, body jsonb, attempts integer)
language plpgsql
security definer
set search_path to ''
as $$
begin
  return query
  with due as (
    select e.id from public.wa_raw_events e
     where e.next_try_at is not null and e.next_try_at <= now() and e.source = 'meta-webhook'
     order by e.next_try_at limit greatest(1, least(coalesce(p_limit, 20), 50)) for update skip locked)
  update public.wa_raw_events e
     set attempts = e.attempts + 1,
         next_try_at = case e.attempts + 1 when 1 then now() + interval '5 minutes' when 2 then now() + interval '30 minutes'
                                           when 3 then now() + interval '2 hours' when 4 then now() + interval '12 hours'
                                           else null end
    from due where e.id = due.id
  returning e.id, e.body, e.attempts;
end;
$$;

create or replace function public.meta_raw_done(p_id bigint, p_ok boolean, p_org uuid, p_connection uuid)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  e public.wa_raw_events;
begin
  select * into e from public.wa_raw_events where id = p_id;
  if e.id is null then return; end if;
  if p_ok then
    update public.wa_raw_events set result = 'stored', next_try_at = null, detail = 'replayed' where id = p_id;
  elsif e.next_try_at is null and p_org is not null then
    perform public.channel_error_add(p_org, p_connection, 'webhook', 'webhook_dead_letter', 'event ' || p_id::text);
  end if;
end;
$$;

-- 13. Meta's callbacks.
create or replace function public.meta_data_request(p_kind text, p_user text)
returns text
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_code text := encode(extensions.gen_random_bytes(8), 'hex');
  c record;
begin
  if coalesce(p_user, '') !~ '^[0-9]{3,40}$' or p_kind not in ('deauthorize', 'data_deletion') then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  insert into public.meta_data_requests (kind, meta_user_id, code) values (p_kind, p_user, v_code);
  for c in select id, org_id from public.channel_connections
            where meta_user_id = p_user and provider = 'embedded' and deleted_at is null and status = 'connected' loop
    update public.channel_connections set status = 'broken', broken_reason = 'disconnected_by_meta', updated_at = now()
     where id = c.id;
    perform public.channel_error_add(c.org_id, c.id, 'health', 'disconnected_by_meta', null);
  end loop;
  return v_code;
end;
$$;

-- 14. Grants: service role for the Edge Functions; admins and members only what they call themselves.
do $$
declare
  f text;
begin
  foreach f in array array[
    'channel_error_add(uuid, uuid, text, text, text)', 'channel_error_clear(uuid, uuid, text, text)',
    '_meta_secret(text, boolean)', 'meta_app_config()', 'meta_session_start(uuid, uuid, text)',
    'meta_session_get(uuid, text, boolean)', 'meta_session_finish(uuid, boolean, jsonb, text)',
    '_meta_conn_token_put(uuid, uuid, text)', 'meta_wa_pin(uuid)', 'meta_platform_save(uuid, uuid, jsonb)',
    'meta_platform_disconnect(uuid, uuid, text[], text)', 'meta_health_save(uuid, jsonb)', 'meta_health_targets(uuid)',
    'meta_route(text, text[])', 'meta_webhook_seen(uuid[])', 'meta_raw_keep(uuid, jsonb, text)',
    'meta_raw_due(integer)', 'meta_raw_done(bigint, boolean, uuid, uuid)', 'meta_data_request(text, text)'] loop
    execute format('revoke all on function public.%s from public, anon, authenticated', f);
    execute format('grant execute on function public.%s to service_role', f);
  end loop;
  foreach f in array array['channel_error_dismiss(uuid)', 'platform_meta_get()', 'platform_meta_set(jsonb)',
                           'platform_meta_set_secret(text)', 'meta_session_status(uuid)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated, service_role', f);
  end loop;
end $$;
