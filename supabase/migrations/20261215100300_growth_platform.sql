-- Growth engine part 1 (specs/016, M4, US7): the Synapse team inside a clinic, each clinic's WhatsApp keys in
-- Vault, and remote switches. Every function here is for Edge Functions with the service role only.

-- 1. A role key for the hidden "Synapse team" member of each clinic.
alter table public.roles drop constraint if exists roles_key_check;
alter table public.roles add constraint roles_key_check check (key is null or key = any (array[
  'owner', 'receptionist', 'accountant', 'branch_manager', 'doctor', 'room_assistant', 'cashier', 'synapse_team']));

-- 2. The platform owner (who sets passcodes). With one admin today, that admin is the owner.
update public.platform_admins set is_owner = true
 where (select count(*) from public.platform_admins) = 1 and not is_owner;

-- 3. The hidden member a Synapse admin works as inside one clinic. Made on first entry, kept active.
create or replace function public.platform_team_member(p_org uuid, p_user uuid, p_sign_in_name text, p_display_name text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role uuid;
  v_member uuid;
begin
  if not exists (select 1 from public.organizations where id = p_org) then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  select id into v_role from public.roles where org_id = p_org and key = 'synapse_team';
  if v_role is null then
    insert into public.roles (org_id, key, name, is_system, permissions)
    values (p_org, 'synapse_team', 'Synapse team', true,
            (select jsonb_object_agg(c.key, true) from public.permission_catalogue() c))
    returning id into v_role;
  else
    update public.roles set permissions = (select jsonb_object_agg(c.key, true) from public.permission_catalogue() c)
     where id = v_role;
  end if;
  select id into v_member from public.members where org_id = p_org and user_id = p_user;
  if v_member is null then
    insert into public.members (org_id, user_id, role_id, display_name, sign_in_name, is_active, is_system)
    values (p_org, p_user, v_role, left(coalesce(nullif(btrim(p_display_name), ''), 'Synapse team'), 60), p_sign_in_name, true, true)
    returning id into v_member;
  else
    update public.members set is_active = true, disabled_reason = null, role_id = v_role, is_system = true
     where id = v_member;
  end if;
  return v_member;
end;
$$;

-- 4. Connect a clinic's WhatsApp: the token, app secret and a new verify token go to Vault; the connection
--    row holds no secret. Returns the receiving key and the verify token (shown once to the admin).
create or replace function public.platform_connect_whatsapp(p_org uuid, p_phone_number_id text, p_business_id text,
  p_display_phone text, p_token text, p_app_secret text, p_token_expires_at timestamptz)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_conn uuid;
  v_key text := encode(extensions.gen_random_bytes(18), 'hex');
  v_verify text := encode(extensions.gen_random_bytes(16), 'hex');
  s public.channel_secrets;
begin
  if p_phone_number_id !~ '^[0-9]{5,30}$' or coalesce(p_business_id, '') !~ '^[0-9]{0,30}$'
     or char_length(coalesce(p_token, '')) < 20 or char_length(coalesce(p_app_secret, '')) < 16 then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.channel_connections c where c.phone_number_id = p_phone_number_id
             and c.org_id <> p_org and c.deleted_at is null) then
    raise exception 'number_in_use' using errcode = 'P0001';
  end if;
  select id into v_conn from public.channel_connections
   where org_id = p_org and channel = 'whatsapp' and deleted_at is null;
  if v_conn is null then
    v_conn := gen_random_uuid();
    insert into public.channel_connections (id, org_id, channel, phone_number_id, business_id, display_phone,
                                            status, token_expires_at)
    values (v_conn, p_org, 'whatsapp', p_phone_number_id, nullif(p_business_id, ''), left(p_display_phone, 32),
            'not_connected', p_token_expires_at);
  else
    update public.channel_connections set phone_number_id = p_phone_number_id, business_id = nullif(p_business_id, ''),
           display_phone = left(p_display_phone, 32), status = 'not_connected', broken_reason = null,
           token_expires_at = p_token_expires_at, updated_at = now()
     where id = v_conn;
  end if;
  select * into s from public.channel_secrets where connection_id = v_conn;
  if s.connection_id is not null then
    delete from vault.secrets where id in (s.token_secret_id, s.app_secret_id, s.verify_token_secret_id);
    delete from public.channel_secrets where connection_id = v_conn;
  end if;
  insert into public.channel_secrets (connection_id, org_id, clinic_key, token_secret_id, app_secret_id, verify_token_secret_id)
  values (v_conn, p_org, v_key,
          vault.create_secret(p_token, 'wa_token_' || v_conn, 'WhatsApp token'),
          vault.create_secret(p_app_secret, 'wa_app_secret_' || v_conn, 'WhatsApp app secret'),
          vault.create_secret(v_verify, 'wa_verify_' || v_conn, 'WhatsApp webhook verify token'));
  return jsonb_build_object('connection_id', v_conn, 'clinic_key', v_key, 'verify_token', v_verify);
end;
$$;

create or replace function public.platform_disconnect_whatsapp(p_org uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.channel_secrets;
begin
  for s in select cs.* from public.channel_secrets cs where cs.org_id = p_org loop
    delete from vault.secrets where id in (s.token_secret_id, s.app_secret_id, s.verify_token_secret_id);
    delete from public.channel_secrets where connection_id = s.connection_id;
  end loop;
  update public.channel_connections set status = 'not_connected', broken_reason = null, deleted_at = now(), updated_at = now()
   where org_id = p_org and deleted_at is null;
end;
$$;

-- 5. For wa-webhook: the connection behind a receiving key, with its app secret and verify token.
create or replace function public.wa_connection_for_key(p_key text)
returns table (connection_id uuid, org_id uuid, app_secret text, verify_token text, signature_failures int)
language sql
stable
security definer
set search_path = ''
as $$
  select s.connection_id, s.org_id,
         (select d.decrypted_secret from vault.decrypted_secrets d where d.id = s.app_secret_id),
         (select d.decrypted_secret from vault.decrypted_secrets d where d.id = s.verify_token_secret_id),
         s.signature_failures
    from public.channel_secrets s
    join public.channel_connections c on c.id = s.connection_id and c.deleted_at is null
   where s.clinic_key = p_key
$$;

-- Five bad signatures in a row break the connection; a good one resets the count.
create or replace function public.wa_signature_result(p_connection uuid, p_ok boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_ok then
    update public.channel_secrets set signature_failures = 0, updated_at = now()
     where connection_id = p_connection and signature_failures <> 0;
  else
    update public.channel_secrets set signature_failures = signature_failures + 1, updated_at = now()
     where connection_id = p_connection;
    update public.channel_connections set status = 'broken', broken_reason = 'signature_failed', updated_at = now()
     where id = p_connection and (select signature_failures from public.channel_secrets where connection_id = p_connection) >= 5;
  end if;
end;
$$;

-- 6. For wa-send: the token and number of a clinic's connection.
create or replace function public.wa_token_for(p_connection uuid)
returns table (phone_number_id text, token text)
language sql
stable
security definer
set search_path = ''
as $$
  select c.phone_number_id, (select d.decrypted_secret from vault.decrypted_secrets d where d.id = s.token_secret_id)
    from public.channel_connections c join public.channel_secrets s on s.connection_id = c.id
   where c.id = p_connection and c.deleted_at is null
$$;

-- 7. Remote switches: the global row (p_org null) or one clinic's row.
create or replace function public.platform_set_app_config(p_org uuid, p_switches jsonb, p_min_version text,
                                                          p_message_en text, p_message_ar text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid;
begin
  if jsonb_typeof(coalesce(p_switches, '{}'::jsonb)) <> 'object' then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  select id into v_id from public.app_config where org_id is not distinct from p_org limit 1;
  if v_id is null then
    insert into public.app_config (org_id, switches, min_version, message_en, message_ar)
    values (p_org, coalesce(p_switches, '{}'::jsonb), nullif(p_min_version, ''), nullif(p_message_en, ''), nullif(p_message_ar, ''));
  else
    update public.app_config set switches = coalesce(p_switches, '{}'::jsonb), min_version = nullif(p_min_version, ''),
           message_en = nullif(p_message_en, ''), message_ar = nullif(p_message_ar, ''), updated_at = now()
     where id = v_id;
  end if;
end;
$$;

do $do$
declare
  f text;
begin
  foreach f in array array[
    'public.platform_team_member(uuid,uuid,text,text)',
    'public.platform_connect_whatsapp(uuid,text,text,text,text,text,timestamptz)',
    'public.platform_disconnect_whatsapp(uuid)', 'public.wa_connection_for_key(text)',
    'public.wa_signature_result(uuid,boolean)', 'public.wa_token_for(uuid)',
    'public.platform_set_app_config(uuid,jsonb,text,text,text)'] loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
    execute format('grant execute on function %s to service_role', f);
  end loop;
end
$do$;
