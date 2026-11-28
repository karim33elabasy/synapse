-- Messenger and Instagram in the same Inbox (specs/016: channel_identities already model 'messenger' and
-- 'instagram'). The clinic's WhatsApp callback URL also receives `object: "page"` and `object: "instagram"`
-- notices (one Meta app, one app secret, one verify token); wa-webhook hands them to meta_ingest.
--
-- One connection row per channel (messenger, instagram) beside the WhatsApp row. Their channel_secrets rows hold
-- the Page access token in Vault (derived from the clinic's stored Meta system-user token, specs/018 ads_connect);
-- their clinic_key is never a receiving path (wa-webhook only routes 36-hex keys).
-- Non-destructive: new columns and new functions only.

alter table public.channel_connections
  add column if not exists page_id         text,
  add column if not exists ig_user_id      text,
  add column if not exists human_agent_tag boolean not null default false,
  add column if not exists setup_error     text check (setup_error is null or char_length(setup_error) <= 300);
create index if not exists channel_connections_page_idx
  on public.channel_connections (org_id, page_id) where page_id is not null and deleted_at is null;
create index if not exists channel_connections_ig_idx
  on public.channel_connections (org_id, ig_user_id) where ig_user_id is not null and deleted_at is null;

-- A lead created from a channel other than WhatsApp (the 3-argument one stays for WhatsApp).
create or replace function public._grow_new_lead(p_org uuid, p_name text, p_phone text, p_channel text)
returns uuid
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_id uuid := gen_random_uuid();
  v_phone text := case when p_phone like '+%' then p_phone else '' end;
  v_label text := case p_channel when 'messenger' then 'Messenger' when 'instagram' then 'Instagram' else 'WhatsApp' end;
  v_name text := left(coalesce(nullif(btrim(p_name), ''), nullif(v_phone, ''), v_label), 120);
  v_prefix text := case p_channel when 'messenger' then 'FB-' when 'instagram' then 'IG-' else 'WA-' end;
begin
  if char_length(v_name) < 2 then v_name := v_label; end if;
  insert into public.contacts (id, org_id, code, full_name, phone_e164, source, lifecycle)
  values (v_id, p_org, v_prefix || upper(substr(md5(v_id::text), 1, 8)), v_name, v_phone, p_channel, 'lead');
  insert into public.opportunities (id, org_id, contact_id, subject_kind, stage, opened_at, stage_at)
  values (gen_random_uuid(), p_org, v_id, 'free', 'lead', now(), now());
  insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, data, source)
  values (gen_random_uuid(), p_org, v_id, 'lead_created', now(), jsonb_build_object('channel', p_channel), 'system');
  return v_id;
end;
$$;

-- The person behind a PSID/IGSID: identity, contact (a new lead the first time) and conversation.
-- Returns the identity id; p_new tells whether it was just created (its profile name is fetched once).
create or replace function public._meta_person(p_conn public.channel_connections, p_psid text, out o_identity uuid,
                                               out o_contact uuid, out o_conversation uuid, out o_new boolean)
language plpgsql
security definer
set search_path to ''
as $$
declare
  i public.channel_identities;
begin
  o_new := false;
  select * into i from public.channel_identities
   where org_id = p_conn.org_id and channel = p_conn.channel and address = p_psid and deleted_at is null;
  if i.id is null then
    insert into public.channel_identities (id, org_id, channel, address, platform_user_id, wa_state)
    values (gen_random_uuid(), p_conn.org_id, p_conn.channel, p_psid, p_psid, 'confirmed')
    returning * into i;
    o_new := true;
  end if;
  o_identity := i.id;
  o_contact := i.contact_id;
  if o_contact is null then
    o_contact := public._grow_new_lead(p_conn.org_id, null, null, p_conn.channel);
    update public.channel_identities set contact_id = o_contact where id = i.id;
    insert into public.ad_touches (id, org_id, contact_id, identity_id, channel, touched_at)
    values (gen_random_uuid(), p_conn.org_id, o_contact, i.id, p_conn.channel, now());
  end if;
  select id into o_conversation from public.conversations where identity_id = i.id and deleted_at is null;
  if o_conversation is null then
    insert into public.conversations (id, org_id, identity_id, contact_id, connection_id)
    values (gen_random_uuid(), p_conn.org_id, i.id, o_contact, p_conn.id)
    returning id into o_conversation;
  end if;
end;
$$;

-- An ad (or other) referral: one ad touch, the first touch of the person and the conversation.
create or replace function public._meta_touch(p_conn public.channel_connections, p_identity uuid, p_contact uuid,
                                              p_conversation uuid, p_ref jsonb, p_at timestamptz)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_touch uuid;
  v_ctx jsonb := coalesce(p_ref -> 'ads_context_data', '{}'::jsonb);
begin
  if p_ref is null or jsonb_typeof(p_ref) <> 'object' then return; end if;
  insert into public.ad_touches (id, org_id, contact_id, identity_id, channel, ad_id, click_id, headline, source_url,
                                 source_type, touched_at)
  values (gen_random_uuid(), p_conn.org_id, p_contact, p_identity, p_conn.channel, p_ref ->> 'ad_id',
          coalesce(p_ref ->> 'ctwa_clid', p_ref ->> 'fbclid'),
          left(coalesce(v_ctx ->> 'ad_title', p_ref ->> 'ref'), 300),
          left(coalesce(v_ctx ->> 'photo_url', v_ctx ->> 'video_url'), 1000),
          case when upper(p_ref ->> 'source') = 'ADS' or p_ref ->> 'ad_id' is not null then 'ad'
               else lower(p_ref ->> 'source') end,
          p_at)
  returning id into v_touch;
  if p_ref ->> 'ad_id' is not null then
    update public.contacts set first_touch_id = v_touch where id = p_contact and first_touch_id is null;
    update public.conversations set first_touch_id = coalesce(first_touch_id, v_touch) where id = p_conversation;
    update public.opportunities set touch_id = v_touch
     where contact_id = p_contact and touch_id is null and stage = 'lead';
  end if;
end;
$$;

-- One inbound message or postback. 'stored', 'duplicate' or 'dropped'.
create or replace function public._meta_message(p_conn public.channel_connections, ev jsonb, p_identity uuid,
                                                p_contact uuid, p_conversation uuid)
returns text
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_org uuid := p_conn.org_id;
  m jsonb := ev -> 'message';
  pb jsonb := ev -> 'postback';
  att jsonb := ev -> 'message' -> 'attachments' -> 0;
  v_at timestamptz := coalesce(to_timestamp(nullif(ev ->> 'timestamp', '')::double precision / 1000), now());
  v_pid text;
  v_kind text;
  v_body text;
  v_media text;
  v_mime text;
  v_payload text;
  v_msg uuid := gen_random_uuid();
  i public.channel_identities;
  v_last_out timestamptz;
  v_delta int;
begin
  if pb is not null then
    v_pid := coalesce(pb ->> 'mid', 'pb:' || (ev -> 'sender' ->> 'id') || ':' || coalesce(ev ->> 'timestamp', ''));
    v_kind := 'button';
    v_body := pb ->> 'title';
    v_payload := pb ->> 'payload';
  else
    v_pid := m ->> 'mid';
    v_body := m ->> 'text';
    v_payload := m -> 'quick_reply' ->> 'payload';
    v_kind := case when v_payload is not null then 'button'
                   when att is null then 'text'
                   else case att ->> 'type' when 'image' then 'image' when 'audio' then 'audio' when 'video' then 'video'
                                            when 'file' then 'document' else 'other' end end;
    if v_kind in ('image', 'audio', 'video', 'document') then
      -- Meta sends a short-lived CDN URL instead of a media id; wa-send streams it on request.
      v_media := att -> 'payload' ->> 'url';
      v_mime := case v_kind when 'image' then 'image/jpeg' when 'audio' then 'audio/mpeg' when 'video' then 'video/mp4'
                            else 'application/octet-stream' end;
    elsif v_kind = 'other' and v_body is null then
      v_body := left(coalesce(att -> 'payload' ->> 'title', att -> 'payload' ->> 'url', att ->> 'type'), 4096);
    end if;
  end if;
  if v_pid is null then return 'dropped'; end if;
  if exists (select 1 from public.messages where org_id = v_org and provider_id = v_pid) then return 'duplicate'; end if;

  insert into public.messages (id, org_id, conversation_id, direction, kind, body, media_id, media_mime, provider_id,
                               sent_via, state, occurred_at, reply_payload, context_provider_id)
  values (v_msg, v_org, p_conversation, 'in', v_kind, left(v_body, 4096), v_media, v_mime, v_pid, 'api', 'received', v_at,
          left(v_payload, 256), left(m -> 'reply_to' ->> 'mid', 200));

  select * into i from public.channel_identities where id = p_identity;
  update public.conversations set
    last_message_at = greatest(coalesce(last_message_at, v_at), v_at),
    last_message_preview = left(coalesce(v_body, '[' || v_kind || ']'), 120),
    last_direction = 'in',
    waiting_since = coalesce(waiting_since, v_at),
    -- Messenger/Instagram standard window is 24 h; with the HUMAN_AGENT tag allowed, 7 days.
    window_ends_at = greatest(coalesce(window_ends_at, v_at),
                              v_at + case when p_conn.human_agent_tag then interval '7 days' else interval '24 hours' end),
    unread_count = unread_count + 1,
    message_count = message_count + 1,
    is_recent = true,
    rating = case when message_count + 1 <= 1 then 'cold' when rating_source = 'automatic' then null else rating end,
    rating_source = case when message_count + 1 <= 1 then 'automatic' when rating_source = 'automatic' then null else rating_source end,
    updated_at = now()
  where id = p_conversation;

  select max(occurred_at) into v_last_out from public.messages where conversation_id = p_conversation and direction = 'out';
  if v_last_out is not null and (i.last_inbound_at is null or i.last_inbound_at < v_last_out) then
    v_delta := greatest(0, extract(epoch from v_at - v_last_out)::int);
    update public.channel_identities set last_reply_at = v_at, replied_90 = replied_90 + 1,
           median_reply_secs = case when median_reply_secs is null then v_delta else (median_reply_secs * 3 + v_delta) / 4 end
    where id = i.id;
  end if;
  update public.channel_identities set
    last_inbound_at = v_at, undeliverable_count = 0,
    permission = case when public._grow_is_stop(v_body) then 'withdrawn' when permission = 'unknown' then 'given' else permission end,
    permission_at = case when public._grow_is_stop(v_body) or permission = 'unknown' then v_at else permission_at end,
    permission_source = case when public._grow_is_stop(v_body) then 'stop'
                             when permission = 'unknown' then 'inbound_message' else permission_source end,
    updated_at = now()
  where id = i.id;

  if p_contact is not null then
    insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, data, source)
    values (gen_random_uuid(), v_org, p_contact, 'message_received', v_at,
            jsonb_build_object('channel', p_conn.channel, 'conversation_id', p_conversation, 'kind', v_kind,
                               'from_ad', (m -> 'referral' ->> 'ad_id') is not null), 'webhook');
  end if;
  perform public.set_engagement(i.id);
  perform public._ai_mark_safe(p_conversation);
  perform public.set_temperature(p_contact);
  return 'stored';
end;
$$;

-- Delivered / read receipts for our messages to [p_conversation].
create or replace function public._meta_receipt(p_conversation uuid, p_identity uuid, ev jsonb)
returns text
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_n int := 0;
  v_k int;
  v_wm timestamptz;
begin
  if ev ? 'delivery' then
    v_wm := to_timestamp(nullif(ev -> 'delivery' ->> 'watermark', '')::double precision / 1000);
    update public.messages set state = 'delivered', delivered_at = coalesce(delivered_at, now()), updated_at = now()
     where conversation_id = p_conversation and direction = 'out' and state in ('queued', 'sent')
       and (provider_id in (select jsonb_array_elements_text(coalesce(ev -> 'delivery' -> 'mids', '[]'::jsonb)))
            or (v_wm is not null and occurred_at <= v_wm));
    get diagnostics v_k = row_count; v_n := v_n + v_k;
    if v_k > 0 then
      update public.channel_identities set last_delivered_at = now(), delivered_90 = delivered_90 + v_k where id = p_identity;
    end if;
  end if;
  if ev ? 'read' then
    v_wm := coalesce(to_timestamp(nullif(ev -> 'read' ->> 'watermark', '')::double precision / 1000),
                     (select occurred_at from public.messages where conversation_id = p_conversation
                        and provider_id = ev -> 'read' ->> 'mid'));
    update public.messages set state = 'read', read_at = coalesce(read_at, now()),
           delivered_at = coalesce(delivered_at, now()), updated_at = now()
     where conversation_id = p_conversation and direction = 'out' and state in ('queued', 'sent', 'delivered')
       and v_wm is not null and occurred_at <= v_wm;
    get diagnostics v_k = row_count; v_n := v_n + v_k;
    if v_k > 0 then
      update public.channel_identities set last_read_at = now(), read_90 = read_90 + v_k, reads_known = true
       where id = p_identity;
    end if;
  end if;
  return case when v_n > 0 then 'stored' else 'duplicate' end;
end;
$$;

-- A Page (Messenger) or Instagram notice that came on the clinic's WhatsApp callback URL ([p_connection] is the
-- WhatsApp connection of that URL; the signature was checked with the same app secret). Never raises.
create or replace function public.meta_ingest(p_connection uuid, p_body jsonb)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
declare
  wa public.channel_connections;
  conn public.channel_connections;
  e jsonb;
  ev jsonb;
  v_channel text := case p_body ->> 'object' when 'page' then 'messenger' when 'instagram' then 'instagram' end;
  v_psid text;
  v_ids record;
  v_r text;
  v_stored int := 0;
  v_dup int := 0;
  v_dropped int := 0;
  v_new jsonb := '[]'::jsonb;
  v_log uuid;
begin
  select * into wa from public.channel_connections where id = p_connection and deleted_at is null;
  v_log := p_connection;
  if wa.id is null or v_channel is null then
    insert into public.wa_raw_events (connection_id, body, result, detail) values (p_connection, p_body, 'dropped', 'no_connection');
    return jsonb_build_object('result', 'dropped');
  end if;
  for e in select * from jsonb_array_elements(coalesce(p_body -> 'entry', '[]'::jsonb)) loop
    select * into conn from public.channel_connections c
     where c.org_id = wa.org_id and c.channel = v_channel and c.deleted_at is null
       and (case v_channel when 'messenger' then c.page_id else c.ig_user_id end) = e ->> 'id'
     limit 1;
    if conn.id is null then
      v_dropped := v_dropped + 1;
      continue;
    end if;
    v_log := conn.id;
    for ev in select * from jsonb_array_elements(coalesce(e -> 'messaging', '[]'::jsonb)) loop
      -- Our own messages come back as echoes (sender = the Page / the account): wa-send already stored them.
      if (ev -> 'message' ->> 'is_echo') = 'true' or ev -> 'sender' ->> 'id' = e ->> 'id' then
        v_dup := v_dup + 1;
        continue;
      end if;
      v_psid := ev -> 'sender' ->> 'id';
      if v_psid is null or char_length(v_psid) not between 3 and 64 then
        v_dropped := v_dropped + 1;
        continue;
      end if;
      if ev ? 'delivery' or ev ? 'read' then
        select ci.id as identity_id, cv.id as conversation_id into v_ids
          from public.channel_identities ci join public.conversations cv on cv.identity_id = ci.id and cv.deleted_at is null
         where ci.org_id = conn.org_id and ci.channel = conn.channel and ci.address = v_psid and ci.deleted_at is null;
        if v_ids.conversation_id is null then
          v_dropped := v_dropped + 1;
        else
          v_r := public._meta_receipt(v_ids.conversation_id, v_ids.identity_id, ev);
          v_stored := v_stored + (v_r = 'stored')::int; v_dup := v_dup + (v_r = 'duplicate')::int;
        end if;
        continue;
      end if;
      if not (ev ? 'message' or ev ? 'postback' or ev ? 'referral') then
        v_dropped := v_dropped + 1;
        continue;
      end if;
      select * into v_ids from public._meta_person(conn, v_psid);
      if v_ids.o_new then
        v_new := v_new || jsonb_build_array(jsonb_build_object('identity_id', v_ids.o_identity, 'psid', v_psid,
                                                               'channel', conn.channel, 'connection_id', conn.id));
      end if;
      perform public._meta_touch(conn, v_ids.o_identity, v_ids.o_contact, v_ids.o_conversation,
        coalesce(ev -> 'referral', ev -> 'message' -> 'referral', ev -> 'postback' -> 'referral'),
        coalesce(to_timestamp(nullif(ev ->> 'timestamp', '')::double precision / 1000), now()));
      if ev ? 'message' or ev ? 'postback' then
        v_r := public._meta_message(conn, ev, v_ids.o_identity, v_ids.o_contact, v_ids.o_conversation);
        v_stored := v_stored + (v_r = 'stored')::int; v_dup := v_dup + (v_r = 'duplicate')::int;
        v_dropped := v_dropped + (v_r = 'dropped')::int;
      else
        v_stored := v_stored + 1;
      end if;
    end loop;
  end loop;
  insert into public.wa_raw_events (connection_id, body, result, detail)
  values (v_log, p_body,
          case when v_stored > 0 then 'stored' when v_dup > 0 then 'duplicate' else 'dropped' end,
          format('%s: stored %s, duplicate %s, dropped %s', v_channel, v_stored, v_dup, v_dropped));
  if v_stored > 0 then
    update public.channel_connections set status = 'connected', broken_reason = null
     where org_id = wa.org_id and channel = v_channel and deleted_at is null and status <> 'connected';
  end if;
  return jsonb_build_object('result', case when v_stored > 0 then 'stored' when v_dup > 0 then 'duplicate' else 'dropped' end,
                            'stored', v_stored, 'duplicate', v_dup, 'dropped', v_dropped, 'org_id', wa.org_id,
                            'new_profiles', v_new);
exception when others then
  insert into public.wa_raw_events (connection_id, body, result, detail) values (p_connection, p_body, 'error', sqlerrm);
  return jsonb_build_object('result', 'error');
end;
$$;

-- The profile name Meta gave once for a new identity; the lead's placeholder name takes it.
create or replace function public.meta_set_profile(p_identity uuid, p_name text)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_name text := left(btrim(coalesce(p_name, '')), 120);
  i public.channel_identities;
begin
  if char_length(v_name) < 2 then return; end if;
  select * into i from public.channel_identities where id = p_identity;
  if i.id is null then return; end if;
  update public.channel_identities set profile_name = v_name, updated_at = now() where id = i.id;
  update public.contacts set full_name = v_name, updated_at = now()
   where id = i.contact_id and lifecycle = 'lead' and full_name in ('Messenger', 'Instagram');
end;
$$;

-- Stores the Page access token in Vault for the clinic's messenger and instagram connections.
create or replace function public._meta_token_put(p_org uuid, p_token text)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_name text := 'meta_page_token:' || p_org::text;
  v_id uuid;
begin
  if coalesce(char_length(p_token), 0) not between 20 and 1000 or p_token ~ '\s' then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  v_id := (select v.id from vault.secrets v where v.name = v_name);
  if v_id is null then
    v_id := vault.create_secret(p_token, v_name, 'Meta Page access token of a clinic (Messenger/Instagram inbox)');
  else
    perform vault.update_secret(v_id, p_token);
  end if;
  insert into public.channel_secrets (connection_id, org_id, clinic_key, token_secret_id)
  select c.id, c.org_id, 'page:' || c.id::text, v_id
    from public.channel_connections c
   where c.org_id = p_org and c.channel in ('messenger', 'instagram') and c.deleted_at is null
  on conflict (connection_id) do update set token_secret_id = excluded.token_secret_id, updated_at = now();
end;
$$;

create or replace function public.meta_page_token_put(p_org uuid, p_token text)
returns void
language sql
security definer
set search_path to ''
as $$ select public._meta_token_put(p_org, p_token) $$;

-- "Connect Facebook & Instagram" (wa-send meta_connect, settings.clinic): records the Page and the Instagram
-- account on their connection rows and the Page token in Vault, or the reason Meta refused.
create or replace function public.meta_connect_save(p_org uuid, p_member uuid, p_page text, p_page_name text,
                                                    p_ig text, p_ig_name text, p_token text, p_error text)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_ch text;
  v_id uuid;
  v_ok boolean := p_error is null and p_token is not null;
begin
  if p_page is null or p_page !~ '^[0-9]{5,30}$' or (p_ig is not null and p_ig !~ '^[0-9]{5,30}$') then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  foreach v_ch in array array['messenger', 'instagram'] loop
    if v_ch = 'instagram' and p_ig is null and not exists (select 1 from public.channel_connections c
         where c.org_id = p_org and c.channel = 'instagram' and c.deleted_at is null) then
      continue;
    end if;
    select id into v_id from public.channel_connections
     where org_id = p_org and channel = v_ch and deleted_at is null;
    if v_id is null then
      insert into public.channel_connections (id, org_id, channel, status, created_by, updated_by)
      values (gen_random_uuid(), p_org, v_ch, 'not_connected', p_member, p_member)
      returning id into v_id;
    end if;
    update public.channel_connections set
      page_id = p_page,
      ig_user_id = case when v_ch = 'instagram' then coalesce(p_ig, ig_user_id) else p_ig end,
      display_phone = left(case when v_ch = 'messenger' then coalesce(p_page_name, display_phone)
                                else coalesce('@' || nullif(p_ig_name, ''), display_phone) end, 120),
      status = case when v_ok and (v_ch = 'messenger' or p_ig is not null) then 'connected' else 'not_connected' end,
      broken_reason = null,
      setup_error = case when v_ok and v_ch = 'instagram' and p_ig is null then 'no_instagram_account'
                         else left(p_error, 300) end,
      checked_at = now(), updated_at = now(), updated_by = p_member
    where id = v_id;
  end loop;
  if v_ok then
    perform public._meta_token_put(p_org, p_token);
  end if;
  return (select jsonb_agg(jsonb_build_object('channel', c.channel, 'status', c.status, 'name', c.display_phone,
                                              'error', c.setup_error))
            from public.channel_connections c
           where c.org_id = p_org and c.channel in ('messenger', 'instagram') and c.deleted_at is null);
end;
$$;

revoke all on function public._grow_new_lead(uuid, text, text, text) from public, anon, authenticated;
revoke all on function public._meta_person(public.channel_connections, text) from public, anon, authenticated;
revoke all on function public._meta_touch(public.channel_connections, uuid, uuid, uuid, jsonb, timestamptz)
  from public, anon, authenticated;
revoke all on function public._meta_message(public.channel_connections, jsonb, uuid, uuid, uuid) from public, anon, authenticated;
revoke all on function public._meta_receipt(uuid, uuid, jsonb) from public, anon, authenticated;
revoke all on function public.meta_ingest(uuid, jsonb) from public, anon, authenticated;
revoke all on function public.meta_set_profile(uuid, text) from public, anon, authenticated;
revoke all on function public._meta_token_put(uuid, text) from public, anon, authenticated;
revoke all on function public.meta_page_token_put(uuid, text) from public, anon, authenticated;
revoke all on function public.meta_connect_save(uuid, uuid, text, text, text, text, text, text) from public, anon, authenticated;
grant execute on function public.meta_ingest(uuid, jsonb) to service_role;
grant execute on function public.meta_set_profile(uuid, text) to service_role;
grant execute on function public.meta_page_token_put(uuid, text) to service_role;
grant execute on function public.meta_connect_save(uuid, uuid, text, text, text, text, text, text) to service_role;
