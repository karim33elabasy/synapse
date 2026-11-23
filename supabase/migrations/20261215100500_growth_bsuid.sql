-- specs/016: WhatsApp usernames. Meta may send a business-scoped user id (BSUID) instead of the phone number.
-- Such a person is stored under that id; when a status or message later shows the phone, the identity takes it
-- and is matched to the patient with that phone. Sending goes to the phone, or to the BSUID ("recipient").

-- A lead may have no phone yet (WhatsApp username, phone hidden): an empty phone, filled when it shows.
create or replace function public._grow_new_lead(p_org uuid, p_name text, p_phone text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid := gen_random_uuid();
  v_phone text := case when p_phone like '+%' then p_phone else '' end;
  v_name text := left(coalesce(nullif(btrim(p_name), ''), nullif(v_phone, ''), 'WhatsApp'), 120);
begin
  if char_length(v_name) < 2 then v_name := 'WhatsApp'; end if;
  insert into public.contacts (id, org_id, code, full_name, phone_e164, source, lifecycle)
  values (v_id, p_org, 'WA-' || upper(substr(md5(v_id::text), 1, 8)), v_name, v_phone, 'whatsapp', 'lead');
  insert into public.opportunities (id, org_id, contact_id, subject_kind, stage, opened_at, stage_at)
  values (gen_random_uuid(), p_org, v_id, 'free', 'lead', now(), now());
  insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, data, source)
  values (gen_random_uuid(), p_org, v_id, 'lead_created', now(), jsonb_build_object('channel', 'whatsapp'), 'system');
  return v_id;
end;
$$;
revoke all on function public._grow_new_lead(uuid, text, text) from public, anon, authenticated;

-- When a status or a later message shows the phone of a person known only by their user id (BSUID), the identity
-- takes the phone and the person is matched to a patient with that phone (one match only), as on arrival.
create or replace function public._wa_link_phone(p_identity uuid, p_digits text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  i public.channel_identities;
  v_addr text := '+' || regexp_replace(coalesce(p_digits, ''), '\D', '', 'g');
  v_match uuid;
  v_count int;
  c public.contacts;
begin
  if char_length(v_addr) < 8 then return; end if;
  select * into i from public.channel_identities where id = p_identity;
  if i.id is null or i.address like '+%' then return; end if;
  if exists (select 1 from public.channel_identities x where x.org_id = i.org_id and x.channel = i.channel
             and x.address = v_addr and x.deleted_at is null) then
    return;
  end if;
  update public.channel_identities set platform_user_id = coalesce(platform_user_id, address), address = v_addr,
         updated_at = now() where id = i.id;
  select count(*), min(x.id::text)::uuid into v_count, v_match from public.contacts x
   where x.org_id = i.org_id and x.deleted_at is null and x.lifecycle not in ('merged', 'lead')
     and (x.phone_e164 = v_addr or x.phone2 = v_addr);
  select * into c from public.contacts where id = i.contact_id;
  if v_count = 1 and c.id is not null and c.lifecycle = 'lead' then
    -- The lead made for the user id is the same person as this patient.
    update public.channel_identities set contact_id = v_match where contact_id = c.id;
    update public.conversations set contact_id = v_match where contact_id = c.id;
    update public.ad_touches set contact_id = v_match where contact_id = c.id;
    update public.opportunities set contact_id = v_match where contact_id = c.id;
    update public.contacts set first_touch_id = coalesce(first_touch_id, c.first_touch_id) where id = v_match;
    update public.contacts set lifecycle = 'merged', merged_into_id = v_match where id = c.id;
  elsif c.id is not null and c.lifecycle = 'lead' and coalesce(c.phone_e164, '') = '' then
    update public.contacts set phone_e164 = v_addr where id = c.id;
  end if;
end;
$$;

create or replace function public._wa_message(p_conn public.channel_connections, m jsonb, p_profile text, p_user text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org uuid := p_conn.org_id;
  v_pid text := m ->> 'id';
  v_digits text := regexp_replace(coalesce(m ->> 'from', ''), '\D', '', 'g');
  -- With WhatsApp usernames Meta may send only a business-scoped user id (BSUID), no phone number.
  v_addr text := case when char_length(v_digits) >= 7 then '+' || v_digits else nullif(p_user, '') end;
  v_at timestamptz := coalesce(to_timestamp(nullif(m ->> 'timestamp', '')::double precision), now());
  v_kind text;
  v_body text;
  v_media text;
  v_mime text;
  i public.channel_identities;
  cv public.conversations;
  v_contact uuid;
  v_count int;
  v_touch uuid;
  v_ref jsonb := m -> 'referral';
  v_last_out timestamptz;
  v_delta int;
  v_typed text;
  v_new_lead boolean := false;
begin
  if v_pid is null or v_addr is null then return 'dropped'; end if;
  if exists (select 1 from public.messages where org_id = v_org and provider_id = v_pid) then return 'duplicate'; end if;

  v_kind := case m ->> 'type'
    when 'text' then 'text' when 'image' then 'image' when 'audio' then 'audio' when 'video' then 'video'
    when 'document' then 'document' when 'interactive' then 'button' when 'button' then 'button' else 'other' end;
  v_body := coalesce(m -> 'text' ->> 'body', m -> (m ->> 'type') ->> 'caption',
                     m -> 'interactive' -> 'button_reply' ->> 'title', m -> 'interactive' -> 'list_reply' ->> 'title',
                     m -> 'button' ->> 'text');
  v_media := m -> (m ->> 'type') ->> 'id';
  v_mime := m -> (m ->> 'type') ->> 'mime_type';
  if v_kind not in ('image', 'audio', 'video', 'document') then v_media := null; v_mime := null; end if;

  -- The identity (by number, else by Meta's user id).
  select * into i from public.channel_identities
  where org_id = v_org and channel = 'whatsapp' and deleted_at is null
    and (address = v_addr or (p_user is not null and platform_user_id = p_user))
  order by (address = v_addr) desc limit 1;
  -- A person known by their user id whose phone now shows: the identity takes the phone.
  if i.id is not null and v_addr like '+%' and i.address not like '+%' then
    perform public._wa_link_phone(i.id, v_addr);
    select * into i from public.channel_identities where id = i.id;
  end if;
  if i.id is null then
    insert into public.channel_identities (id, org_id, channel, address, platform_user_id, profile_name)
    values (gen_random_uuid(), v_org, 'whatsapp', v_addr, p_user, left(p_profile, 120))
    returning * into i;
  end if;

  -- The person.
  v_contact := i.contact_id;
  v_count := 0;
  if v_contact is null and i.address not like '+%' then
    -- No phone yet: a new lead named after the profile; the phone joins later.
    v_contact := public._grow_new_lead(v_org, p_profile, null);
    v_new_lead := true;
    update public.channel_identities set contact_id = v_contact where id = i.id;
  elsif v_contact is null then
    select count(*), min(c.id::text)::uuid into v_count, v_contact from public.contacts c
    where c.org_id = v_org and c.deleted_at is null and c.lifecycle <> 'merged'
      and (c.phone_e164 = i.address or c.phone2 = i.address);
    if v_count = 0 then
      v_contact := public._grow_new_lead(v_org, p_profile, i.address);
      v_new_lead := true;
    elsif v_count > 1 then
      v_contact := null;
    end if;
    update public.channel_identities set contact_id = v_contact where id = i.id;
  end if;

  -- The conversation.
  select * into cv from public.conversations where identity_id = i.id and deleted_at is null;
  if cv.id is null then
    insert into public.conversations (id, org_id, identity_id, contact_id, connection_id, needs_person)
    values (gen_random_uuid(), v_org, i.id, v_contact, p_conn.id, v_contact is null and v_count > 1)
    returning * into cv;
  end if;

  -- The ad, from day one.
  if v_ref is not null then
    insert into public.ad_touches (id, org_id, contact_id, identity_id, channel, ad_id, click_id, headline, source_url,
                                   source_type, touched_at)
    values (gen_random_uuid(), v_org, v_contact, i.id, 'whatsapp', v_ref ->> 'source_id', v_ref ->> 'ctwa_clid',
            left(v_ref ->> 'headline', 300), left(v_ref ->> 'source_url', 1000), v_ref ->> 'source_type', v_at)
    returning id into v_touch;
    update public.contacts set first_touch_id = v_touch where id = v_contact and first_touch_id is null;
    update public.conversations set first_touch_id = coalesce(first_touch_id, v_touch),
           free_ends_at = coalesce(free_ends_at, v_at + make_interval(hours => p_conn.free_window_hours))
    where id = cv.id;
    update public.opportunities set touch_id = v_touch where contact_id = v_contact and touch_id is null and stage = 'lead';
  elsif v_new_lead then
    insert into public.ad_touches (id, org_id, contact_id, identity_id, channel, touched_at)
    values (gen_random_uuid(), v_org, v_contact, i.id, 'whatsapp', v_at);
  end if;

  insert into public.messages (id, org_id, conversation_id, direction, kind, body, media_id, media_mime, provider_id,
                               sent_via, state, occurred_at)
  values (gen_random_uuid(), v_org, cv.id, 'in', v_kind, left(v_body, 4096), v_media, v_mime, v_pid, 'api', 'received', v_at);

  -- A number typed in the chat: reception confirms it.
  v_typed := public._grow_typed_phone(v_body);
  if v_typed is not null and v_typed is distinct from i.address and not exists (
       select 1 from public.contacts c where c.id = v_contact and (c.phone_e164 = v_typed or c.phone2 = v_typed)) then
    update public.conversations set pending_phone = v_typed, pending_phone_answer = null where id = cv.id;
  end if;

  update public.conversations set
    last_message_at = greatest(coalesce(last_message_at, v_at), v_at),
    last_message_preview = left(coalesce(v_body, '[' || v_kind || ']'), 120),
    last_direction = 'in',
    waiting_since = coalesce(waiting_since, v_at),
    window_ends_at = greatest(coalesce(window_ends_at, v_at), v_at + interval '24 hours'),
    unread_count = unread_count + 1,
    message_count = message_count + 1,
    is_recent = true,
    rating = case when message_count + 1 <= 1 then 'cold' when rating_source = 'automatic' then null else rating end,
    rating_source = case when message_count + 1 <= 1 then 'automatic' when rating_source = 'automatic' then null else rating_source end,
    updated_at = now()
  where id = cv.id;

  -- Engagement counters: a reply after our last message.
  select max(occurred_at) into v_last_out from public.messages where conversation_id = cv.id and direction = 'out';
  if v_last_out is not null and (i.last_inbound_at is null or i.last_inbound_at < v_last_out) then
    v_delta := greatest(0, extract(epoch from v_at - v_last_out)::int);
    update public.channel_identities set last_reply_at = v_at, replied_90 = replied_90 + 1,
           median_reply_secs = case when median_reply_secs is null then v_delta else (median_reply_secs * 3 + v_delta) / 4 end
    where id = i.id;
  end if;
  update public.channel_identities set
    last_inbound_at = v_at, wa_state = 'confirmed', wa_state_by = 'inbound', undeliverable_count = 0,
    profile_name = coalesce(left(p_profile, 120), profile_name),
    platform_user_id = coalesce(platform_user_id, p_user),
    permission = case when public._grow_is_stop(v_body) then 'withdrawn'
                      when permission = 'unknown' then 'given' else permission end,
    permission_at = case when public._grow_is_stop(v_body) or permission = 'unknown' then v_at else permission_at end,
    permission_source = case when public._grow_is_stop(v_body) then 'stop'
                             when permission = 'unknown' then 'inbound_message' else permission_source end,
    updated_at = now()
  where id = i.id;

  if v_contact is not null then
    insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, data, source)
    values (gen_random_uuid(), v_org, v_contact, 'message_received', v_at,
            jsonb_build_object('channel', 'whatsapp', 'conversation_id', cv.id, 'kind', v_kind,
                               'from_ad', v_ref is not null), 'webhook');
  end if;
  perform public.set_engagement(i.id);
  perform public.set_temperature(v_contact);
  return 'stored';
end;
$$;

create or replace function public._wa_status(p_conn public.channel_connections, st jsonb)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org uuid := p_conn.org_id;
  msg public.messages;
  cv public.conversations;
  v_status text := st ->> 'status';
  v_at timestamptz := coalesce(to_timestamp(nullif(st ->> 'timestamp', '')::double precision), now());
  v_rank_old int;
  v_rank_new int;
  v_code text := st -> 'errors' -> 0 ->> 'code';
  v_delta int;
begin
  select * into msg from public.messages where org_id = v_org and provider_id = st ->> 'id';
  if msg.id is null then return 'dropped'; end if;
  select * into cv from public.conversations where id = msg.conversation_id;
  perform public._wa_link_phone(cv.identity_id, st ->> 'recipient_id');
  v_rank_old := case msg.state when 'queued' then 0 when 'sent' then 1 when 'delivered' then 2 when 'read' then 3
                               when 'failed' then 4 else 0 end;
  v_rank_new := case v_status when 'sent' then 1 when 'delivered' then 2 when 'read' then 3 when 'played' then 3
                              when 'failed' then 4 else -1 end;
  if v_rank_new < 0 then return 'dropped'; end if;

  if v_status = 'failed' then
    if msg.state = 'failed' then return 'duplicate'; end if;
    update public.messages set state = 'failed', failed_at = v_at, failure_code = coalesce(v_code, failure_code),
           updated_at = now() where id = msg.id;
    if v_code = '131026' then
      update public.channel_identities set undeliverable_count = undeliverable_count + 1,
             wa_state = case when undeliverable_count + 1 >= 2 then 'none' else wa_state end,
             wa_state_by = case when undeliverable_count + 1 >= 2 then 'failures' else wa_state_by end
      where id = cv.identity_id;
    elsif v_code = '131050' then
      update public.channel_identities set permission = 'withdrawn', permission_at = v_at,
             permission_source = 'meta_opt_out' where id = cv.identity_id;
    end if;
  else
    if v_rank_new <= v_rank_old and msg.state <> 'queued' then
      -- An older or equal state: only fill a missing time.
      update public.messages set
        delivered_at = case when v_status = 'delivered' then coalesce(delivered_at, v_at) else delivered_at end,
        updated_at = now()
      where id = msg.id and v_status = 'delivered' and delivered_at is null;
      return 'duplicate';
    end if;
    update public.messages set
      state = case when v_status = 'played' then 'read' else v_status end,
      sent_at = coalesce(sent_at, v_at),
      delivered_at = case when v_rank_new >= 2 then coalesce(delivered_at, v_at) else delivered_at end,
      read_at = case when v_rank_new >= 3 then coalesce(read_at, v_at) else read_at end,
      pricing_type = coalesce(st -> 'pricing' ->> 'type', pricing_type),
      updated_at = now()
    where id = msg.id;
    if v_rank_new >= 2 then
      update public.channel_identities set last_delivered_at = greatest(coalesce(last_delivered_at, v_at), v_at),
             delivered_90 = delivered_90 + case when msg.delivered_at is null then 1 else 0 end,
             wa_state = 'confirmed', wa_state_by = coalesce(wa_state_by, 'delivered'), undeliverable_count = 0
      where id = cv.identity_id;
    end if;
    if v_rank_new >= 3 and msg.read_at is null then
      v_delta := greatest(0, extract(epoch from v_at - coalesce(msg.sent_at, msg.occurred_at))::int);
      update public.channel_identities set last_read_at = v_at, read_90 = read_90 + 1, reads_known = true,
             median_read_secs = case when median_read_secs is null then v_delta else (median_read_secs * 3 + v_delta) / 4 end
      where id = cv.identity_id;
    end if;
    if st -> 'pricing' ->> 'type' = 'free_entry_point' and (st -> 'conversation' ->> 'expiration_timestamp') is not null then
      update public.conversations set free_ends_at = to_timestamp((st -> 'conversation' ->> 'expiration_timestamp')::double precision)
      where id = cv.id;
    end if;
    if st -> 'pricing' ->> 'type' = 'free_customer_service' then
      update public.channel_connections set free_service_used = free_service_used + 1 where id = p_conn.id;
    end if;
  end if;
  perform public.set_engagement(cv.identity_id);
  perform public.set_temperature(cv.contact_id);
  return 'stored';
end;
$$;

create or replace function public.wa_outbound(p_member uuid, p_conversation uuid, p_id uuid, p_text text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  cv public.conversations;
  i public.channel_identities;
  c public.contacts;
begin
  select * into cv from public.conversations where id = p_conversation;
  if cv.id is null or not exists (select 1 from public.members m where m.id = p_member and m.org_id = cv.org_id and m.is_active) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  select * into i from public.channel_identities where id = cv.identity_id;
  select * into c from public.contacts where id = cv.contact_id;
  if c.do_not_message or i.permission = 'withdrawn' then
    raise exception 'do_not_message' using errcode = 'P0001';
  end if;
  if cv.window_ends_at is null or cv.window_ends_at < now() then
    raise exception 'window_closed' using errcode = 'P0001';
  end if;
  insert into public.messages (id, org_id, conversation_id, direction, kind, body, sent_via, state, sender_member_id,
                               occurred_at, created_by, updated_by)
  values (p_id, cv.org_id, cv.id, 'out', 'text', left(p_text, 4096), 'api', 'queued', p_member, now(), p_member, p_member)
  on conflict (id) do nothing;
  return jsonb_build_object('to', case when i.address like '+%' then regexp_replace(i.address, '\D', '', 'g') end,
                            'recipient', case when i.address like '+%' then null else i.address end, 'org_id', cv.org_id,
                            'connection_id', cv.connection_id, 'state', (select state from public.messages where id = p_id));
end;
$$;

revoke all on function public._wa_link_phone(uuid, text) from public, anon, authenticated;
revoke all on function public._wa_message(public.channel_connections, jsonb, text, text) from public, anon, authenticated;
revoke all on function public._wa_status(public.channel_connections, jsonb) from public, anon, authenticated;
revoke all on function public.wa_outbound(uuid, uuid, uuid, text) from public, anon, authenticated;
