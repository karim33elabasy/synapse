-- Growth engine part 1 (specs/016, M2): permissions, receiving WhatsApp (wa_ingest), engagement and
-- temperature, tags, leads and their link to patients, manual messages, and the merge_row whitelist.
--
-- All functions: security definer, empty search_path, revoked from public and anon. Server-only ones are also
-- revoked from authenticated (called by Edge Functions with the service role, or by other functions).

-- 1. Permissions: inbox.view, inbox.reply, tags.manage (patched into the live catalogue at exact anchors).
do $mig$
declare
  v_def text := pg_get_functiondef('public.permission_catalogue()'::regprocedure);
  v_anchor text := $a$('reports.view', 'reports', array[]::text[], true)$a$;
begin
  if v_def like '%inbox.view%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'permission_catalogue anchor not found exactly once (growth)';
  end if;
  execute replace(v_def, v_anchor, v_anchor || $a$,
    ('inbox.view', 'messages', array[]::text[], false),
    ('inbox.reply', 'messages', array['inbox.view'], false),
    ('tags.manage', 'messages', array['patients.view'], true)$a$);
end;
$mig$;

do $mig$
declare
  v_def text := pg_get_functiondef('public.role_templates()'::regprocedure);
  v_new text := v_def;
  pairs text[][] := array[
    array[$a$"cash.manage": true, "doctors.absence": true, "expenses.record": true, "doctors.pay": true}'::jsonb$a$,
          $a$"cash.manage": true, "doctors.absence": true, "expenses.record": true, "doctors.pay": true,
           "inbox.view": true, "inbox.reply": true}'::jsonb$a$],
    array[$a$"doctors.pay": true, "reports.view": true}'::jsonb
  union all
  select 'doctor'$a$,
          $a$"doctors.pay": true, "reports.view": true, "inbox.view": true, "inbox.reply": true,
           "tags.manage": true}'::jsonb
  union all
  select 'doctor'$a$]
  ];
  i int;
begin
  if v_def like '%inbox.view%' then
    return;
  end if;
  for i in 1 .. array_length(pairs, 1) loop
    if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
      raise exception 'role_templates anchor % not found exactly once (growth)', i;
    end if;
    v_new := replace(v_new, pairs[i][1], pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;
revoke all on function public.role_templates() from public, anon, authenticated;

update public.roles r set permissions = r.permissions || '{"inbox.view": true, "inbox.reply": true, "tags.manage": true}'::jsonb
 where r.key = 'owner';
update public.roles r set permissions = r.permissions || '{"inbox.view": true, "inbox.reply": true}'::jsonb
 where r.key = 'receptionist' and not r.permissions ? 'inbox.view';
update public.roles r set permissions = r.permissions || '{"inbox.view": true, "inbox.reply": true, "tags.manage": true}'::jsonb
 where r.key = 'branch_manager' and not r.permissions ? 'inbox.view';

-- 2. Helpers.
create or replace function public._grow_settings(p_org uuid)
returns public.engagement_settings
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v public.engagement_settings;
begin
  select * into v from public.engagement_settings s where s.org_id = p_org;
  if v.id is null then
    v.hot_reply_minutes := 30; v.hot_within_days := 2; v.reads_no_reply_after := 3;
    v.does_not_read_after := 3; v.cold_after_days := 14;
  end if;
  return v;
end;
$$;

-- Digits of a phone written by a person (Arabic or Western digits, with or without a country code) to E.164.
create or replace function public._grow_phone(p_text text)
returns text
language plpgsql
immutable
security definer
set search_path = ''
as $$
declare
  d text := regexp_replace(translate(coalesce(p_text, ''), '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹', '01234567890123456789'), '\D', '', 'g');
begin
  if d ~ '^00' then d := substr(d, 3); end if;
  if d ~ '^01[0125][0-9]{8}$' then return '+20' || substr(d, 2); end if;            -- Egypt, local
  if d ~ '^201[0125][0-9]{8}$' then return '+' || d; end if;                          -- Egypt
  if d ~ '^05[0-9]{8}$' then return '+966' || substr(d, 2); end if;                   -- Saudi Arabia, local
  if d ~ '^9665[0-9]{8}$' or d ~ '^9715[0-9]{8}$' or d ~ '^965[0-9]{8}$'
     or d ~ '^974[0-9]{8}$' or d ~ '^973[0-9]{8}$' or d ~ '^968[0-9]{8}$' then return '+' || d; end if;
  return null;
end;
$$;

-- The first phone number typed in a text, as E.164, or null.
create or replace function public._grow_typed_phone(p_text text)
returns text
language plpgsql
immutable
security definer
set search_path = ''
as $$
declare
  t text := translate(coalesce(p_text, ''), '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹', '01234567890123456789');
  m text;
begin
  for m in select (regexp_matches(t, '(\+?[0-9][0-9 \-]{8,16}[0-9])', 'g'))[1] loop
    if public._grow_phone(m) is not null then
      return public._grow_phone(m);
    end if;
  end loop;
  return null;
end;
$$;

create or replace function public._grow_is_stop(p_text text)
returns boolean
language sql
immutable
security definer
set search_path = ''
as $$
  select btrim(lower(coalesce(p_text, ''))) in
    ('stop', 'unsubscribe', 'وقف', 'توقف', 'الغاء', 'إلغاء', 'الغاء الاشتراك', 'إلغاء الاشتراك', 'مش عايز رسايل',
     'لا ترسل', 'لا تراسلني')
$$;

-- 3. Engagement of one identity (pure reading).
create or replace function public.engagement_of(p_identity uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  i public.channel_identities;
  s public.engagement_settings;
  n int;
  v_count int;
  v_read int;
  v_delivered int;
  v_first timestamptz;
begin
  select * into i from public.channel_identities where id = p_identity;
  if i.id is null then return 'unknown'; end if;
  if i.permission = 'withdrawn' then return 'said_no'; end if;
  if i.wa_state = 'none' then return 'unreachable'; end if;
  if i.last_reply_at > now() - interval '14 days' then return 'engaged'; end if;
  s := public._grow_settings(i.org_id);

  n := s.reads_no_reply_after;
  select count(*), count(m.read_at), min(m.occurred_at) into v_count, v_read, v_first
  from (select m.read_at, m.occurred_at from public.messages m
        join public.conversations c on c.id = m.conversation_id
        where c.identity_id = p_identity and m.direction = 'out' and m.sent_via = 'api' and m.state <> 'failed'
        order by m.occurred_at desc limit n) m;
  if v_count = n and v_read = n and (i.last_inbound_at is null or i.last_inbound_at < v_first) then
    return 'reads_no_reply';
  end if;

  n := s.does_not_read_after;
  select count(*), count(m.read_at), count(m.delivered_at), min(m.occurred_at)
    into v_count, v_read, v_delivered, v_first
  from (select m.read_at, m.delivered_at, m.occurred_at from public.messages m
        join public.conversations c on c.id = m.conversation_id
        where c.identity_id = p_identity and m.direction = 'out' and m.sent_via = 'api' and m.state <> 'failed'
        order by m.occurred_at desc limit n) m;
  if i.reads_known and v_count = n and v_delivered = n and v_read = 0
     and (i.last_inbound_at is null or i.last_inbound_at < v_first) then
    return 'does_not_read';
  end if;
  return 'unknown';
end;
$$;

create or replace function public.set_engagement(p_identity uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.channel_identities i set engagement = public.engagement_of(p_identity)
  where i.id = p_identity and i.engagement is distinct from public.engagement_of(p_identity)
$$;

-- 4. Temperature of one person (one place; the AI score of spec 017 joins here).
create or replace function public.temperature_of(p_contact uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  c public.contacts;
  s public.engagement_settings;
  v_ids int;
  v_none int;
  v_msgs int;
begin
  select * into c from public.contacts where id = p_contact;
  if c.id is null then return 'not_yet'; end if;
  if c.do_not_message or exists (select 1 from public.channel_identities i
                                 where i.contact_id = p_contact and i.permission = 'withdrawn' and i.deleted_at is null) then
    return 'not_interested';
  end if;
  select count(*), count(*) filter (where i.wa_state = 'none') into v_ids, v_none
  from public.channel_identities i where i.contact_id = p_contact and i.deleted_at is null;
  if v_ids = 0 then return 'not_yet'; end if;
  if v_none = v_ids then return 'unreachable'; end if;
  select coalesce(sum(cv.message_count), 0) into v_msgs
  from public.conversations cv where cv.contact_id = p_contact and cv.deleted_at is null;
  if v_msgs <= 1 then return 'not_yet'; end if;
  s := public._grow_settings(c.org_id);
  if exists (select 1 from public.channel_identities i
             where i.contact_id = p_contact and i.deleted_at is null
               and i.last_reply_at > now() - make_interval(days => s.hot_within_days)
               and coalesce(i.median_reply_secs, 0) <= s.hot_reply_minutes * 60) then
    return 'hot';
  end if;
  if exists (select 1 from public.channel_identities i
             where i.contact_id = p_contact and i.deleted_at is null
               and (i.last_reply_at > now() - make_interval(days => s.cold_after_days)
                    or i.last_inbound_at > now() - make_interval(days => s.cold_after_days)
                    or i.engagement = 'reads_no_reply')) then
    return 'warm';
  end if;
  return 'cold';
end;
$$;

create or replace function public.set_temperature(p_contact uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v text;
begin
  if p_contact is null then return; end if;
  v := public.temperature_of(p_contact);
  update public.contacts c set temperature = v, temperature_at = now()
  where c.id = p_contact and c.temperature is distinct from v;
end;
$$;

-- 5. Tags.
create or replace function public._tag(p_org uuid, p_contact uuid, p_tag uuid, p_by_kind text, p_by text,
                                       p_expires timestamptz, p_member uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  t public.tags;
  v_id uuid := public._uuid_v5(p_org::text || 'contact_tag|' || p_contact || '|' || p_tag);
begin
  select * into t from public.tags where id = p_tag and org_id = p_org and deleted_at is null;
  if t.id is null or t.archived_at is not null or t.kind = 'computed' then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.contact_tags where id = v_id) then
    update public.contact_tags set expires_at = coalesce(p_expires,
             case when t.kind = 'temporary' then now() + make_interval(days => t.default_days) end), updated_at = now()
    where id = v_id;
    return 'kept';
  end if;
  if (select count(*) from public.contact_tags where org_id = p_org and contact_id = p_contact) >= 100 then
    raise exception 'too_many_tags' using errcode = 'P0001';
  end if;
  insert into public.contact_tags (id, org_id, contact_id, tag_id, added_by_kind, added_by, added_at, expires_at,
                                   created_by, updated_by)
  values (v_id, p_org, p_contact, p_tag, p_by_kind, p_by, now(),
          coalesce(p_expires, case when t.kind = 'temporary' then now() + make_interval(days => t.default_days) end),
          p_member, p_member);
  insert into public.tag_history (org_id, contact_id, tag_id, action, by_kind, by_ref)
  values (p_org, p_contact, p_tag, 'added', p_by_kind, p_by);
  return 'added';
end;
$$;

create or replace function public._untag(p_org uuid, p_contact uuid, p_tag uuid, p_action text, p_by_kind text, p_by text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.contact_tags where org_id = p_org and contact_id = p_contact and tag_id = p_tag;
  if found then
    insert into public.tag_history (org_id, contact_id, tag_id, action, by_kind, by_ref)
    values (p_org, p_contact, p_tag, p_action, p_by_kind, p_by);
  end if;
end;
$$;

-- Devices: a member with tags.manage, or patients.edit for a clinic tag.
create or replace function public.tag_contact(p_contact uuid, p_tag uuid, p_expires timestamptz default null)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org uuid;
  v_member uuid;
  v_system boolean;
begin
  select org_id into v_org from public.contacts where id = p_contact;
  v_member := public.my_member_id(v_org);
  if v_member is null or not (public.has_permission(v_org, 'tags.manage') or public.has_permission(v_org, 'patients.edit')) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  select is_system into v_system from public.members where id = v_member;
  return public._tag(v_org, p_contact, p_tag, case when v_system then 'synapse' else 'member' end, v_member::text,
                     p_expires, v_member);
end;
$$;

create or replace function public.untag_contact(p_contact uuid, p_tag uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org uuid;
  v_member uuid;
  v_system boolean;
begin
  select org_id into v_org from public.contacts where id = p_contact;
  v_member := public.my_member_id(v_org);
  if v_member is null or not (public.has_permission(v_org, 'tags.manage') or public.has_permission(v_org, 'patients.edit')) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  select is_system into v_system from public.members where id = v_member;
  perform public._untag(v_org, p_contact, p_tag, 'removed', case when v_system then 'synapse' else 'member' end, v_member::text);
end;
$$;

-- 6. A lead joins the patient it became (devices, patients.edit). The patient is the one kept.
create or replace function public.link_lead(p_lead uuid, p_patient uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org uuid;
  v_member uuid;
  l public.contacts;
  p public.contacts;
begin
  select * into l from public.contacts where id = p_lead;
  select * into p from public.contacts where id = p_patient;
  if l.id is null or p.id is null or l.org_id <> p.org_id or l.id = p.id then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  v_org := l.org_id;
  v_member := public.my_member_id(v_org);
  if v_member is null or not public.has_permission(v_org, 'patients.edit') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if l.lifecycle = 'merged' then return; end if;

  update public.channel_identities set contact_id = p_patient, updated_at = now() where contact_id = p_lead;
  update public.conversations set contact_id = p_patient, needs_person = false, updated_at = now() where contact_id = p_lead;
  update public.ad_touches set contact_id = p_patient, updated_at = now() where contact_id = p_lead;
  update public.opportunities set contact_id = p_patient, updated_at = now() where contact_id = p_lead;
  insert into public.contact_tags (id, org_id, contact_id, tag_id, added_by_kind, added_by, added_at, expires_at,
                                   created_by, updated_by)
  select public._uuid_v5(v_org::text || 'contact_tag|' || p_patient || '|' || ct.tag_id), v_org, p_patient, ct.tag_id,
         ct.added_by_kind, ct.added_by, ct.added_at, ct.expires_at, ct.created_by, v_member
  from public.contact_tags ct where ct.contact_id = p_lead
  on conflict (org_id, contact_id, tag_id) do nothing;
  delete from public.contact_tags where contact_id = p_lead;
  update public.contacts set first_touch_id = coalesce(first_touch_id, l.first_touch_id),
         lifecycle = case when lifecycle = 'lead' then 'active' else lifecycle end, updated_at = now(), updated_by = v_member
  where id = p_patient;
  update public.contacts set lifecycle = 'merged', merged_into_id = p_patient, updated_at = now(), updated_by = v_member
  where id = p_lead;
  insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, actor_member_id, data, source, created_by, updated_by)
  values (gen_random_uuid(), v_org, p_patient, 'lead_linked', now(), v_member, jsonb_build_object('lead_id', p_lead), 'system',
          v_member, v_member);
  perform public.set_temperature(p_patient);
end;
$$;

-- 7. Reception's answers in a conversation.
create or replace function public.answer_pending_phone(p_conversation uuid, p_answer text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  cv public.conversations;
  v_member uuid;
  v_other uuid;
begin
  select * into cv from public.conversations where id = p_conversation;
  v_member := public.my_member_id(cv.org_id);
  if cv.id is null or v_member is null or not public.has_permission(cv.org_id, 'inbox.view') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_answer not in ('yes', 'no') or cv.pending_phone is null then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  if p_answer = 'yes' and cv.contact_id is not null then
    update public.contacts c set phone2 = cv.pending_phone, updated_at = now(), updated_by = v_member
    where c.id = cv.contact_id and c.phone_e164 <> cv.pending_phone and c.phone2 is null;
    -- A lead already known on that number is the same person.
    select c.id into v_other from public.contacts c
    where c.org_id = cv.org_id and c.lifecycle = 'lead' and c.id <> cv.contact_id and c.phone_e164 = cv.pending_phone
    limit 1;
    if v_other is not null then
      perform public.link_lead(v_other, cv.contact_id);
    end if;
  end if;
  update public.conversations set pending_phone = null, pending_phone_answer = p_answer, updated_at = now()
  where id = p_conversation;
end;
$$;

-- Who is writing on a shared number: a person of the clinic, or null for someone new (a lead).
create or replace function public.attach_conversation(p_conversation uuid, p_contact uuid)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  cv public.conversations;
  i public.channel_identities;
  v_member uuid;
  v_contact uuid := p_contact;
begin
  select * into cv from public.conversations where id = p_conversation;
  v_member := public.my_member_id(cv.org_id);
  if cv.id is null or v_member is null or not public.has_permission(cv.org_id, 'inbox.view') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  select * into i from public.channel_identities where id = cv.identity_id;
  if v_contact is null then
    v_contact := public._grow_new_lead(cv.org_id, i.profile_name, i.address);
  elsif not exists (select 1 from public.contacts where id = v_contact and org_id = cv.org_id) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  update public.channel_identities set contact_id = v_contact, updated_at = now() where id = i.id;
  update public.conversations set contact_id = v_contact, needs_person = false, updated_at = now() where id = cv.id;
  update public.ad_touches set contact_id = v_contact where identity_id = i.id and contact_id is null;
  update public.contacts c set first_touch_id = (select t.id from public.ad_touches t where t.identity_id = i.id
                                                 and t.ad_id is not null order by t.touched_at limit 1)
  where c.id = v_contact and c.first_touch_id is null;
  perform public.set_temperature(v_contact);
  return v_contact;
end;
$$;

-- 8. A new lead (server). Its code is "WA-" and 8 characters; a patient keeps its own code when they join.
create or replace function public._grow_new_lead(p_org uuid, p_name text, p_phone text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid := gen_random_uuid();
  v_name text := left(coalesce(nullif(btrim(p_name), ''), p_phone), 120);
begin
  if char_length(v_name) < 2 then v_name := p_phone; end if;
  insert into public.contacts (id, org_id, code, full_name, phone_e164, source, lifecycle)
  values (v_id, p_org, 'WA-' || upper(substr(md5(v_id::text), 1, 8)), v_name, p_phone, 'whatsapp', 'lead');
  insert into public.opportunities (id, org_id, contact_id, subject_kind, stage, opened_at, stage_at)
  values (gen_random_uuid(), p_org, v_id, 'free', 'lead', now(), now());
  insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, data, source)
  values (gen_random_uuid(), p_org, v_id, 'lead_created', now(), jsonb_build_object('channel', 'whatsapp'), 'system');
  return v_id;
end;
$$;

-- 9. Receiving: one inbound message.
create or replace function public._wa_message(p_conn public.channel_connections, m jsonb, p_profile text, p_user text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org uuid := p_conn.org_id;
  v_pid text := m ->> 'id';
  v_addr text := '+' || regexp_replace(coalesce(m ->> 'from', ''), '\D', '', 'g');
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
  if v_pid is null then return 'dropped'; end if;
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
  if i.id is null then
    insert into public.channel_identities (id, org_id, channel, address, platform_user_id, profile_name)
    values (gen_random_uuid(), v_org, 'whatsapp', v_addr, p_user, left(p_profile, 120))
    returning * into i;
  end if;

  -- The person.
  v_contact := i.contact_id;
  if v_contact is null then
    select count(*), min(c.id::text)::uuid into v_count, v_contact from public.contacts c
    where c.org_id = v_org and c.deleted_at is null and c.lifecycle <> 'merged'
      and (c.phone_e164 = v_addr or c.phone2 = v_addr);
    if v_count = 0 then
      v_contact := public._grow_new_lead(v_org, p_profile, v_addr);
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
  if v_typed is not null and v_typed <> v_addr and not exists (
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

-- 10. Receiving: one status of a message we sent. States only move forward.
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

-- 11. Receiving: the whole notice (called by the wa-webhook function after the signature is checked).
create or replace function public.wa_ingest(p_connection uuid, p_body jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  conn public.channel_connections;
  e jsonb;
  ch jsonb;
  v jsonb;
  m jsonb;
  st jsonb;
  v_profile text;
  v_user text;
  v_r text;
  v_stored int := 0;
  v_dup int := 0;
  v_dropped int := 0;
  v_result text;
begin
  select * into conn from public.channel_connections where id = p_connection and deleted_at is null;
  if conn.id is null then
    insert into public.wa_raw_events (connection_id, body, result, detail) values (p_connection, p_body, 'dropped', 'no_connection');
    return jsonb_build_object('result', 'dropped');
  end if;
  for e in select * from jsonb_array_elements(coalesce(p_body -> 'entry', '[]'::jsonb)) loop
    for ch in select * from jsonb_array_elements(coalesce(e -> 'changes', '[]'::jsonb)) loop
      v := ch -> 'value';
      if ch ->> 'field' <> 'messages' or v -> 'metadata' ->> 'phone_number_id' is distinct from conn.phone_number_id then
        v_dropped := v_dropped + 1;
        continue;
      end if;
      for m in select * from jsonb_array_elements(coalesce(v -> 'messages', '[]'::jsonb)) loop
        select x ->> 'user_id', x -> 'profile' ->> 'name' into v_user, v_profile
        from jsonb_array_elements(coalesce(v -> 'contacts', '[]'::jsonb)) x
        where x ->> 'wa_id' = m ->> 'from' or (x ->> 'user_id') = (m ->> 'from_user_id') limit 1;
        v_r := public._wa_message(conn, m, v_profile, coalesce(v_user, m ->> 'from_user_id'));
        v_stored := v_stored + (v_r = 'stored')::int; v_dup := v_dup + (v_r = 'duplicate')::int;
        v_dropped := v_dropped + (v_r = 'dropped')::int;
      end loop;
      for st in select * from jsonb_array_elements(coalesce(v -> 'statuses', '[]'::jsonb)) loop
        v_r := public._wa_status(conn, st);
        v_stored := v_stored + (v_r = 'stored')::int; v_dup := v_dup + (v_r = 'duplicate')::int;
        v_dropped := v_dropped + (v_r = 'dropped')::int;
      end loop;
    end loop;
  end loop;
  v_result := case when v_stored > 0 then 'stored' when v_dup > 0 then 'duplicate' else 'dropped' end;
  insert into public.wa_raw_events (connection_id, body, result, detail)
  values (conn.id, p_body, v_result, format('stored %s, duplicate %s, dropped %s', v_stored, v_dup, v_dropped));
  if conn.status <> 'connected' and v_stored > 0 then
    update public.channel_connections set status = 'connected', broken_reason = null where id = conn.id;
  end if;
  return jsonb_build_object('result', v_result, 'stored', v_stored, 'duplicate', v_dup, 'dropped', v_dropped);
exception when others then
  insert into public.wa_raw_events (connection_id, body, result, detail) values (p_connection, p_body, 'error', sqlerrm);
  return jsonb_build_object('result', 'error');
end;
$$;

-- 12. Sending (wa-send function, service role): record one outbound message before and after calling Meta.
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
  return jsonb_build_object('to', regexp_replace(i.address, '\D', '', 'g'), 'org_id', cv.org_id,
                            'connection_id', cv.connection_id, 'state', (select state from public.messages where id = p_id));
end;
$$;

create or replace function public.wa_outbound_result(p_id uuid, p_provider text, p_error text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  msg public.messages;
begin
  select * into msg from public.messages where id = p_id;
  if msg.id is null then return; end if;
  if p_provider is not null then
    update public.messages set provider_id = p_provider, state = case when state = 'queued' then 'sent' else state end,
           sent_at = coalesce(sent_at, now()), updated_at = now() where id = p_id;
    update public.conversations set last_message_at = now(), last_message_preview = left(msg.body, 120),
           last_direction = 'out', waiting_since = null, message_count = message_count + 1, is_recent = true,
           rating = case when rating_source = 'automatic' then null else rating end,
           rating_source = case when rating_source = 'automatic' then null else rating_source end,
           updated_at = now()
    where id = msg.conversation_id;
    update public.channel_identities set sent_90 = sent_90 + 1
    where id = (select identity_id from public.conversations where id = msg.conversation_id);
  else
    update public.messages set state = 'failed', failed_at = now(), failure_code = p_error, updated_at = now() where id = p_id;
  end if;
  perform public.set_temperature((select contact_id from public.conversations where id = msg.conversation_id));
end;
$$;

-- 13. Manual messages (devices, inbox.reply): a task to send by hand, then its outcome.
create or replace function public.record_manual_message(p_id uuid, p_contact uuid, p_text text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.contacts;
  v_member uuid;
  i public.channel_identities;
  cv public.conversations;
  v_limit int;
begin
  select * into c from public.contacts where id = p_contact;
  v_member := public.my_member_id(c.org_id);
  if c.id is null or v_member is null or not public.has_permission(c.org_id, 'inbox.reply') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.messages where id = p_id) then return p_id; end if;
  if c.do_not_message then raise exception 'do_not_message' using errcode = 'P0001'; end if;
  select coalesce(max(manual_daily_limit), 50) into v_limit from public.channel_connections where org_id = c.org_id;
  if (select count(*) from public.messages m where m.org_id = c.org_id and m.sent_via = 'manual'
      and m.occurred_at >= date_trunc('day', now())) >= v_limit then
    raise exception 'manual_limit' using errcode = 'P0001';
  end if;
  select * into i from public.channel_identities
  where org_id = c.org_id and channel = 'whatsapp' and address = c.phone_e164 and deleted_at is null;
  if i.id is null then
    insert into public.channel_identities (id, org_id, channel, address, contact_id)
    values (gen_random_uuid(), c.org_id, 'whatsapp', c.phone_e164, c.id) returning * into i;
  end if;
  select * into cv from public.conversations where identity_id = i.id and deleted_at is null;
  if cv.id is null then
    insert into public.conversations (id, org_id, identity_id, contact_id) values (gen_random_uuid(), c.org_id, i.id, c.id)
    returning * into cv;
  end if;
  insert into public.messages (id, org_id, conversation_id, direction, kind, body, sent_via, state, sender_member_id,
                               occurred_at, created_by, updated_by)
  values (p_id, c.org_id, cv.id, 'out', 'text', left(p_text, 4096), 'manual', 'manual_pending', v_member, now(),
          v_member, v_member);
  return p_id;
end;
$$;

create or replace function public.mark_manual_message(p_id uuid, p_outcome text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  msg public.messages;
  v_member uuid;
begin
  select * into msg from public.messages where id = p_id and sent_via = 'manual';
  v_member := public.my_member_id(msg.org_id);
  if msg.id is null or v_member is null or not public.has_permission(msg.org_id, 'inbox.reply') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_outcome = 'sent' then
    update public.messages set state = 'manual_sent', sent_at = now(), updated_at = now(), updated_by = v_member
    where id = p_id and state = 'manual_pending';
    update public.conversations set last_message_at = now(), last_message_preview = left(msg.body, 120),
           last_direction = 'out', message_count = message_count + 1, is_recent = true, updated_at = now()
    where id = msg.conversation_id;
  elsif p_outcome = 'no_whatsapp' then
    update public.messages set state = 'failed', failed_at = now(), failure_code = 'manual_no_whatsapp', updated_at = now()
    where id = p_id;
    update public.channel_identities set wa_state = 'none', wa_state_by = 'manual'
    where id = (select identity_id from public.conversations where id = msg.conversation_id);
    perform public.set_temperature((select contact_id from public.conversations where id = msg.conversation_id));
  else
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
end;
$$;

-- 14. Profile switches (devices).
create or replace function public.set_do_not_message(p_contact uuid, p_value boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.contacts;
  v_member uuid;
begin
  select * into c from public.contacts where id = p_contact;
  v_member := public.my_member_id(c.org_id);
  if c.id is null or v_member is null or not public.has_permission(c.org_id, 'patients.edit') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  update public.contacts set do_not_message = p_value, updated_at = now(), updated_by = v_member where id = p_contact;
  update public.channel_identities i set
    permission = case when p_value then 'withdrawn' else 'given' end, permission_at = now(), permission_source = 'profile'
  where i.org_id = c.org_id and (i.contact_id = p_contact or i.address in (c.phone_e164, c.phone2));
  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
  values (c.org_id, v_member, 'contacts', p_contact, 'consent_changed', jsonb_build_object('value', p_value),
          v_member, v_member);
  -- Everyone sharing the number follows.
  update public.contacts set do_not_message = p_value
  where org_id = c.org_id and id <> p_contact and phone_e164 = c.phone_e164 and lifecycle <> 'merged';
  perform public.set_temperature(x.id) from public.contacts x
  where x.org_id = c.org_id and (x.id = p_contact or x.phone_e164 = c.phone_e164);
end;
$$;

create or replace function public.set_wa_state(p_contact uuid, p_state text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.contacts;
  v_member uuid;
begin
  select * into c from public.contacts where id = p_contact;
  v_member := public.my_member_id(c.org_id);
  if c.id is null or v_member is null or not public.has_permission(c.org_id, 'patients.edit') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_state not in ('unknown', 'confirmed', 'none') then raise exception 'invalid_value' using errcode = 'P0001'; end if;
  insert into public.channel_identities (id, org_id, channel, address, contact_id, wa_state, wa_state_by)
  values (gen_random_uuid(), c.org_id, 'whatsapp', c.phone_e164, c.id, p_state, 'manual')
  on conflict (org_id, channel, address) where deleted_at is null
  do update set wa_state = excluded.wa_state, wa_state_by = 'manual', undeliverable_count = 0, updated_at = now();
  perform public.set_temperature(p_contact);
end;
$$;

-- 15. Older messages, 50 at a time (devices, online).
create or replace function public.messages_before(p_conversation uuid, p_before timestamptz, p_limit int default 50)
returns setof public.messages
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_org uuid;
begin
  select org_id into v_org from public.conversations where id = p_conversation;
  if v_org is null or not public.has_permission(v_org, 'inbox.view') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  return query select * from public.messages m
    where m.conversation_id = p_conversation and m.occurred_at < p_before and m.deleted_at is null
    order by m.occurred_at desc limit least(greatest(p_limit, 1), 100);
end;
$$;

-- 16. A lead becomes a patient when booked or arrived.
create or replace function public._grow_lead_to_patient()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.contacts set lifecycle = 'active' where id = new.contact_id and lifecycle = 'lead';
  update public.opportunities set stage = case when tg_table_name = 'queue_tickets' then 'attended' else 'booked' end,
         stage_at = now()
  where contact_id = new.contact_id and stage = 'lead' and deleted_at is null;
  return null;
end;
$$;
drop trigger if exists appointments_grow_lead on public.appointments;
create trigger appointments_grow_lead after insert on public.appointments
  for each row execute function public._grow_lead_to_patient();
drop trigger if exists queue_tickets_grow_lead on public.queue_tickets;
create trigger queue_tickets_grow_lead after insert on public.queue_tickets
  for each row execute function public._grow_lead_to_patient();

-- 17. merge_row: tags, opportunities, engagement settings, unread counts, the connection's limits.
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_new text := v_def;
  pairs text[][] := array[
    array[$a$    when 'expense_categories' then array['name_i18n',$a$,
          $a$    when 'tags' then array['key', 'name_en', 'name_ar', 'description_en', 'description_ar', 'color_index',
      'department_id', 'sub_specialty', 'kind', 'default_days', 'stage', 'sort', 'archived_at', 'deleted_at',
      'updated_at', 'device_id']
    when 'opportunities' then array['contact_id', 'subject_kind', 'subject_id', 'subject_text', 'stage', 'lost_reason',
      'opened_at', 'stage_at', 'deleted_at', 'updated_at', 'device_id']
    when 'engagement_settings' then array['hot_reply_minutes', 'hot_within_days', 'reads_no_reply_after',
      'does_not_read_after', 'cold_after_days', 'updated_at', 'device_id']
    when 'conversations' then array['unread_count', 'updated_at', 'device_id']
    when 'channel_connections' then array['reply_limit_minutes', 'manual_daily_limit', 'updated_at', 'device_id']
    when 'expense_categories' then array['name_i18n',$a$],
    array[$a$    when p_table = 'doctor_shifts_worked' then null$a$,
          $a$    when p_table = 'doctor_shifts_worked' then null
    when p_table in ('tags', 'engagement_settings') then 'tags.manage'
    when p_table = 'opportunities' then 'patients.edit'
    when p_table = 'conversations' then 'inbox.view'
    when p_table = 'channel_connections' then 'settings.clinic'$a$]
  ];
  i int;
begin
  if v_def like '%''engagement_settings''%' then
    return;
  end if;
  for i in 1 .. array_length(pairs, 1) loop
    if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
      raise exception 'merge_row anchor % not found exactly once (growth)', i;
    end if;
    v_new := replace(v_new, pairs[i][1], pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;
revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;

-- A tag's catalogue change keeps temperature-safe rules: system and computed tags are not changed by devices.
create or replace function public._tags_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' and old.owner = 'system' and coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '') = 'authenticated' then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if tg_op = 'INSERT' and new.kind in ('system', 'computed') and coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '') = 'authenticated' then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  return new;
end;
$$;
drop trigger if exists tags_guard on public.tags;
create trigger tags_guard before insert or update on public.tags for each row execute function public._tags_guard();

-- 18. Grants.
do $do$
declare
  f text;
begin
  foreach f in array array[
    'public._grow_settings(uuid)', 'public._grow_phone(text)', 'public._grow_typed_phone(text)', 'public._grow_is_stop(text)',
    'public.engagement_of(uuid)', 'public.set_engagement(uuid)', 'public.temperature_of(uuid)', 'public.set_temperature(uuid)',
    'public._tag(uuid,uuid,uuid,text,text,timestamptz,uuid)', 'public._untag(uuid,uuid,uuid,text,text,text)',
    'public._grow_new_lead(uuid,text,text)', 'public._wa_message(public.channel_connections,jsonb,text,text)',
    'public._wa_status(public.channel_connections,jsonb)', 'public.wa_ingest(uuid,jsonb)',
    'public.wa_outbound(uuid,uuid,uuid,text)', 'public.wa_outbound_result(uuid,text,text)',
    'public._grow_lead_to_patient()', 'public._tags_guard()'] loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
  end loop;
  foreach f in array array[
    'public.tag_contact(uuid,uuid,timestamptz)', 'public.untag_contact(uuid,uuid)', 'public.link_lead(uuid,uuid)',
    'public.answer_pending_phone(uuid,text)', 'public.attach_conversation(uuid,uuid)',
    'public.record_manual_message(uuid,uuid,text)', 'public.mark_manual_message(uuid,text)',
    'public.set_do_not_message(uuid,boolean)', 'public.set_wa_state(uuid,text)',
    'public.messages_before(uuid,timestamptz,integer)'] loop
    execute format('revoke all on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end
$do$;
