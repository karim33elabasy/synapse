-- specs/028 round 2, security review (meta-security-review.md): H2 connect confirmed in the app, H3 real deauthorize /
-- data deletion, L2 atomic claim, L4 replay dedupe, M8 opt-out confirmation. Additive (create or replace, new columns).

alter table public.meta_data_requests add column if not exists issued_at bigint;
alter table public.meta_data_requests add column if not exists done_at timestamptz;
alter table public.meta_data_requests add column if not exists orgs integer;

-- ---------------------------------------------------------------------------------------------------------------
-- H2 / L2: the connect page can only DISCOVER. The assets wait in Vault until the member who started the connection
-- confirms the names in the app.
-- ---------------------------------------------------------------------------------------------------------------
create or replace function public.meta_session_claim(p_id uuid, p_hash text)
returns jsonb
language sql
security definer
set search_path = ''
as $$
  update public.meta_connect_sessions s set status = 'working', used_at = now()
   where s.id = p_id and s.secret_hash = p_hash and s.status = 'pending' and s.expires_at > now()
  returning jsonb_build_object('org_id', s.org_id, 'member_id', s.member_id);
$$;

create or replace function public.meta_session_hold(p_id uuid, p_assets jsonb, p_summary jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_name text := 'meta_connect_' || p_id::text;
  v_secret uuid;
begin
  if not exists (select 1 from public.meta_connect_sessions s where s.id = p_id and s.status = 'working') then
    raise exception 'expired' using errcode = 'P0001';
  end if;
  select id into v_secret from vault.secrets where name = v_name;
  if v_secret is null then
    perform vault.create_secret(p_assets::text, v_name, 'meta-connect: assets waiting for the owner''s confirmation');
  else
    perform vault.update_secret(v_secret, p_assets::text);
  end if;
  update public.meta_connect_sessions set status = 'confirm', result = p_summary, error = null,
         expires_at = now() + interval '15 minutes'
   where id = p_id;
end;
$$;

create or replace function public.meta_session_take(p_id uuid, p_org uuid, p_member uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_name text := 'meta_connect_' || p_id::text;
  v_assets jsonb;
begin
  update public.meta_connect_sessions s set status = 'working'
   where s.id = p_id and s.org_id = p_org and s.member_id = p_member and s.status = 'confirm' and s.expires_at > now();
  if not found then
    return null;
  end if;
  select decrypted_secret::jsonb into v_assets from vault.decrypted_secrets where name = v_name;
  perform vault.update_secret(id, '{}') from vault.secrets where name = v_name;
  return v_assets;
end;
$$;

create or replace function public.meta_session_cancel(p_id uuid, p_org uuid, p_member uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.meta_connect_sessions s set status = 'cancelled', result = null
   where s.id = p_id and s.org_id = p_org and s.member_id = p_member and s.status in ('pending', 'confirm');
  perform vault.update_secret(id, '{}') from vault.secrets where name = 'meta_connect_' || p_id::text;
end;
$$;

-- The app's view of the last attempt: the names to confirm, and whether THIS member may confirm them.
create or replace function public.meta_session_status(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if public.my_member_id(p_org) is null or not public.has_permission(p_org, 'settings.clinic') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  return (select jsonb_build_object('id', s.id, 'status', case when s.status = 'confirm' and s.expires_at < now()
                                                                then 'failed' else s.status end,
                                    'error', case when s.status = 'confirm' and s.expires_at < now() then 'expired' else s.error end,
                                    'result', s.result, 'created_at', s.created_at, 'expires_at', s.expires_at,
                                    'mine', s.member_id = public.my_member_id(p_org))
            from public.meta_connect_sessions s where s.org_id = p_org order by s.created_at desc limit 1);
end;
$$;

revoke execute on function public.meta_session_claim(uuid, text) from public, anon, authenticated;
revoke execute on function public.meta_session_hold(uuid, jsonb, jsonb) from public, anon, authenticated;
revoke execute on function public.meta_session_take(uuid, uuid, uuid) from public, anon, authenticated;
revoke execute on function public.meta_session_cancel(uuid, uuid, uuid) from public, anon, authenticated;
grant execute on function public.meta_session_claim(uuid, text) to service_role;
grant execute on function public.meta_session_hold(uuid, jsonb, jsonb) to service_role;
grant execute on function public.meta_session_take(uuid, uuid, uuid) to service_role;
grant execute on function public.meta_session_cancel(uuid, uuid, uuid) to service_role;

-- ---------------------------------------------------------------------------------------------------------------
-- H3: deauthorize and data deletion really remove what came from that Meta user; L4: a replay is answered with the
-- first code and changes nothing.
-- ---------------------------------------------------------------------------------------------------------------
create or replace function public.meta_data_request(p_kind text, p_user text, p_issued bigint)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_code text;
  c record;
  v_orgs integer := 0;
begin
  if coalesce(p_user, '') !~ '^[0-9]{3,40}$' or p_kind not in ('deauthorize', 'data_deletion') then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  select r.code into v_code from public.meta_data_requests r
   where r.meta_user_id = p_user and r.kind = p_kind and r.issued_at = p_issued and p_issued > 0;
  if v_code is not null then
    return v_code;
  end if;
  v_code := encode(extensions.gen_random_bytes(8), 'hex');
  insert into public.meta_data_requests (kind, meta_user_id, code, issued_at) values (p_kind, p_user, v_code, p_issued);
  for c in select x.id, x.org_id, s.token_secret_id from public.channel_connections x
             left join public.channel_secrets s on s.connection_id = x.id
            where x.meta_user_id = p_user and x.provider = 'embedded' and x.deleted_at is null loop
    -- the token in Vault is overwritten with nothing (no token is left), the Meta user id and scopes are forgotten,
    -- the asset shows as disconnected by Meta
    if c.token_secret_id is not null then
      perform vault.update_secret(c.token_secret_id, '');
    end if;
    update public.channel_connections set status = 'broken', broken_reason = 'disconnected_by_meta', meta_user_id = null,
           scopes = null, token_expires_at = null, webhook_subscribed_at = null,
           last_error = 'disconnected_by_meta', last_error_at = now(), updated_at = now()
     where id = c.id;
    perform public.channel_error_add(c.org_id, c.id, 'health', 'disconnected_by_meta', null);
    v_orgs := v_orgs + 1;
  end loop;
  update public.meta_data_requests set status = 'done', done_at = now(), orgs = v_orgs where code = v_code;
  return v_code;
end;
$$;
revoke execute on function public.meta_data_request(text, text, bigint) from public, anon, authenticated;
grant execute on function public.meta_data_request(text, text, bigint) to service_role;

-- The deletion status page reads one request by its code (nothing else).
create or replace function public.meta_data_status(p_code text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('status', r.status, 'kind', r.kind, 'received_at', r.created_at, 'done_at', r.done_at)
    from public.meta_data_requests r where p_code ~ '^[0-9a-f]{16}$' and r.code = p_code
$$;
revoke execute on function public.meta_data_status(text) from public;
grant execute on function public.meta_data_status(text) to anon, authenticated, service_role;

-- ---------------------------------------------------------------------------------------------------------------
-- M8: the one confirmation after "stop" (allowed although permission is withdrawn; inside the 24 h window; once).
-- ---------------------------------------------------------------------------------------------------------------
create or replace function public.ai_agent_optout_begin(p_conversation uuid, p_id uuid, p_text_ar text, p_text_en text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  cv public.conversations;
  i public.channel_identities;
  v_last text;
  v_text text;
begin
  select * into cv from public.conversations where id = p_conversation for update;
  select * into i from public.channel_identities where id = cv.identity_id;
  if cv.id is null or i.permission is distinct from 'withdrawn' or cv.window_ends_at is null or cv.window_ends_at < now() then
    return jsonb_build_object('ok', false);
  end if;
  if exists (select 1 from public.messages m where m.conversation_id = cv.id and m.direction = 'out'
               and m.occurred_at > coalesce(i.permission_at, now()) - interval '1 second') then
    return jsonb_build_object('ok', false);
  end if;
  select m.body into v_last from public.messages m where m.conversation_id = cv.id and m.direction = 'in'
   order by m.occurred_at desc limit 1;
  v_text := case when coalesce(v_last, '') ~ '[؀-ۿ]' then p_text_ar else p_text_en end;
  insert into public.messages (id, org_id, conversation_id, direction, kind, body, sent_via, state, by_ai, occurred_at)
  values (p_id, cv.org_id, cv.id, 'out', 'text', left(v_text, 1000), 'api', 'queued', true, now())
  on conflict (id) do nothing;
  return jsonb_build_object('ok', true, 'text', v_text, 'channel', i.channel, 'connection_id', cv.connection_id,
                            'to', case when i.address like '+%' then regexp_replace(i.address, '\D', '', 'g') end,
                            'recipient', case when i.address like '+%' then null else i.address end);
end;
$$;
revoke execute on function public.ai_agent_optout_begin(uuid, uuid, text, text) from public, anon, authenticated;
grant execute on function public.ai_agent_optout_begin(uuid, uuid, text, text) to service_role;
