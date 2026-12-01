-- Spec 024, T023 (+ T027 limits and cap): the public form becomes a lead. Non-destructive.
--
-- 1. _grow_new_lead: `form` channel (code WEB-…, label "Website"); _engine_event_keys(): `form_filled`.
-- 2. site_form_submit(p_host, p_payload, p_ip_hash, p_ua) (service role only): host → site → org (never from the
--    payload), validation and length limits, limits (IP per minute / day, phone per day, site per hour from
--    platform_settings.sites), monthly cap (the submission that reaches it is accepted and closes the form, audited),
--    contact by phone or a new lead, `form` touch (first touch only when none), submission, `form_filled` event,
--    `web_request` task, stats. Refusals are counted in site_daily_stats.refused, never stored.
-- 3. messages trigger: the first inbound WhatsApp message holding a page code (SP-XXXXXX) adds a touch for that page.
-- 4. web_request_done(p_task, p_outcome, p_note) (appointments.manage).

-- 1 ---------------------------------------------------------------------------------------------------------------
create or replace function public._grow_new_lead(p_org uuid, p_name text, p_phone text, p_channel text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid := gen_random_uuid();
  v_phone text := case when p_phone like '+%' then p_phone else '' end;
  v_label text := case p_channel when 'messenger' then 'Messenger' when 'instagram' then 'Instagram'
                                 when 'form' then 'Website' else 'WhatsApp' end;
  v_name text := left(coalesce(nullif(btrim(p_name), ''), nullif(v_phone, ''), v_label), 120);
  v_prefix text := case p_channel when 'messenger' then 'FB-' when 'instagram' then 'IG-' when 'form' then 'WEB-'
                                  else 'WA-' end;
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
revoke all on function public._grow_new_lead(uuid, text, text, text) from public, anon, authenticated;

create or replace function public._engine_event_keys()
returns text[]
language sql
immutable
security definer
set search_path = ''
as $$
  select array['message_received', 'replied', 'message_sent', 'message_delivered', 'message_read', 'message_failed',
               'stop', 'not_interested', 'lead_created', 'became_patient', 'temperature_changed', 'score_changed',
               'tag_added', 'tag_removed', 'appointment_booked', 'appointment_confirmed', 'appointment_moved',
               'appointment_cancelled', 'no_show', 'patient_arrived', 'visit_recorded', 'service_recorded',
               'diagnosis_recorded', 'payment_received', 'instalment_late', 'task_outcome', 'flow_entered',
               'flow_ended', 'goal_reached', 'every_night', 'birthday', 'fixed_date', 'by_hand', 'form_filled']
$$;

-- 2 ---------------------------------------------------------------------------------------------------------------
-- A refusal is counted (site_daily_stats.refused), never stored.
create or replace function public._site_refuse(p_site public.sites, p_page text, p_code text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_day date := (now() at time zone coalesce((select nullif(o.timezone, '') from public.organizations o
                                              where o.id = p_site.org_id), 'Africa/Cairo'))::date;
begin
  if p_site.id is not null then
    insert into public.site_daily_stats (site_id, page_slug, day, org_id, refused)
    values (p_site.id, coalesce(p_page, ''), v_day, p_site.org_id, 1)
    on conflict (site_id, page_slug, day) do update set refused = public.site_daily_stats.refused + 1;
  end if;
  return jsonb_build_object('ok', false, 'code', p_code);
end;
$$;

create or replace function public.site_form_submit(p_host text, p_payload jsonb, p_ip_hash text, p_ua text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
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
  -- Host → site → org. Any org_id / site_id in the payload is never read.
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

  -- Validation (SEC-007). Text fields must be strings; ids are kept only when they are the clinic's shown rows.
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
    'ad_id', v_ad, 'ref_host', v_ref));

  -- Limits (SEC-010): per IP (all sites), per phone and per site. The attempt is counted first, so a refused
  -- attempt still counts against the IP.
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

  -- Monthly cap (SEC-011): the clinic's own cap, else the platform default; null = no cap.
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

  -- The person: found by phone (016 matching) or a new lead.
  select c.id into v_contact from public.contacts c
   where c.org_id = s.org_id and c.phone_e164 = v_phone and c.deleted_at is null and c.merged_into_id is null
   order by (c.lifecycle = 'lead'), c.created_at
   limit 1;
  if v_contact is null then
    v_contact := public._grow_new_lead(s.org_id, v_name, v_phone, 'form');
    v_new := true;
  end if;

  -- The touch (FR-024, FR-025): first touch only when the person had none.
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

  -- The submission that reaches the cap is accepted and closes the form.
  if v_cap is not null and v_used + 1 >= v_cap then
    update public.sites set form_state = 'closed_cap', updated_at = now() where id = s.id;
    insert into public.site_audit (org_id, site_id, action, detail)
    values (s.org_id, s.id, 'form_closed_cap', jsonb_build_object('cap', v_cap, 'used', v_used + 1));
  end if;
  return jsonb_build_object('ok', true);
end;
$$;

-- 3 ---------------------------------------------------------------------------------------------------------------
-- An unknown or old code is ignored; nothing here may break the message ingest.
create or replace function public._site_messages_code_trigger()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_code text;
  pc public.site_page_codes;
  cv public.conversations;
  v_touch uuid := gen_random_uuid();
  v_sub text;
begin
  if new.direction <> 'in' or new.body is null or new.body !~ 'SP-[A-Z0-9]{6}' then
    return null;
  end if;
  begin
    v_code := substring(new.body from 'SP-[A-Z0-9]{6}');
    select * into pc from public.site_page_codes c where c.code = v_code and c.org_id = new.org_id;
    select * into cv from public.conversations c where c.id = new.conversation_id;
    if pc.code is null or cv.contact_id is null
       or exists (select 1 from public.messages m where m.conversation_id = new.conversation_id
                  and m.direction = 'in' and m.id <> new.id and m.occurred_at <= new.occurred_at) then
      return null;
    end if;
    select s.subdomain into v_sub from public.sites s where s.id = pc.site_id;
    insert into public.ad_touches (id, org_id, contact_id, identity_id, channel, headline, source_url, source_type,
                                   touched_at)
    values (v_touch, new.org_id, cv.contact_id, cv.identity_id, 'whatsapp',
            'page:' || case when pc.page_slug = '' then 'home' else pc.page_slug end,
            'https://' || v_sub || '.' || (public._site_settings() ->> 'root_domain') || '/'
              || case when pc.page_slug = '' then '' else pc.page_slug || '/' end,
            'page', new.occurred_at);
    update public.contacts set first_touch_id = v_touch where id = cv.contact_id and first_touch_id is null;
    update public.conversations set first_touch_id = coalesce(first_touch_id, v_touch) where id = cv.id;
    update public.opportunities set touch_id = v_touch
     where contact_id = cv.contact_id and touch_id is null and stage = 'lead';
  exception when others then
    return null;
  end;
  return null;
end;
$$;
revoke all on function public._site_messages_code_trigger() from public, anon, authenticated;
do $do$
begin
  if not exists (select 1 from pg_trigger where tgname = 'messages_site_code') then
    create trigger messages_site_code after insert on public.messages
      for each row execute function public._site_messages_code_trigger();
  end if;
end
$do$;

-- 4 ---------------------------------------------------------------------------------------------------------------
create or replace function public.web_request_done(p_task uuid, p_outcome text, p_note text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  tk public.flow_tasks;
  v_member uuid;
  v_note text := nullif(btrim(coalesce(p_note, '')), '');
begin
  select * into tk from public.flow_tasks t where t.id = p_task;
  if tk.id is null or tk.kind <> 'web_request' or (select auth.uid()) is null
     or not public.has_permission(tk.org_id, 'appointments.manage') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  v_member := public.my_member_id(tk.org_id);
  perform public._licence_assert_write(tk.org_id, now());
  if p_outcome is null or p_outcome not in ('booked', 'declined', 'reached', 'no_answer', 'wrong_number')
     or char_length(v_note) > 500 then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  if p_outcome = 'declined' and char_length(coalesce(v_note, '')) < 3 then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;
  if tk.status = 'done' and tk.outcome = p_outcome then
    return;
  end if;
  update public.flow_tasks
     set status = 'done', outcome = p_outcome, outcome_note = coalesce(v_note, outcome_note), done_by = v_member,
         done_at = now(), updated_at = now(), updated_by = v_member
   where id = tk.id;
end;
$$;

revoke all on function public._site_refuse(public.sites, text, text) from public, anon, authenticated;
revoke all on function public.site_form_submit(text, jsonb, text, text) from public, anon, authenticated;
grant execute on function public.site_form_submit(text, jsonb, text, text) to service_role;
revoke all on function public.web_request_done(uuid, text, text) from public, anon;
grant execute on function public.web_request_done(uuid, text, text) to authenticated;
