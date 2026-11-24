-- Growth engine part 2 (specs/017, M4): what arrives from Meta for the engine, and the Inbox's template send.
--   * wa_ingest learns the three template fields (research R3): message_template_status_update,
--     template_category_update, message_template_quality_update. An approved v<n+1> archives the v<n> it replaces
--     (research R2). The first such notice marks channel_connections.waba_status_fields.
--   * _wa_message stores the button id / payload (reply_payload) and the answered message (context_provider_id),
--     then calls engine_on_reply (decision 4) inside its own block, so an engine error never loses a message.
--   * _wa_status stores Meta's pricing category and billable flag and the actual cost (spend_add, decision 2);
--     131050 blocks marketing only (data-model.md); 131049 holds marketing to that person for 24 hours (R7).
--   * wa_ingest returns org_id and engine_due, so wa-webhook runs the clinic's engine at once (T029, R6).
--   * _engine_sendable_template: a step that names an older version keeps sending once a newer one is approved.
--   * wa_template_outbound / wa_template_result: the Inbox's "Send a template" (FR-023) for wa-templates.
-- Live functions are patched at exact anchors read from their live definitions: an anchor not found exactly once
-- raises; a function already patched is skipped. Nothing here drops or deletes anything.

-- 1. A template's status, category or quality from Meta (a notice or wa-templates refresh). Returns stored or
--    duplicate. An archived row stays archived; an approved replacement archives the version it replaces.
create or replace function public.wa_template_status(p_template uuid, p_status text, p_reason text, p_category text,
                                                     p_quality text, p_meta_id text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  t public.message_templates;
  v_status text;
  v_category text;
  v_quality text;
  v_reason text;
begin
  select * into t from public.message_templates where id = p_template and deleted_at is null for update;
  if t.id is null or t.kind <> 'template' then
    return 'dropped';
  end if;
  v_status := case when t.status = 'archived' then 'archived'
                   when p_status in ('submitted', 'approved', 'rejected', 'paused', 'disabled', 'archived') then p_status
                   else t.status end;
  v_category := case when lower(p_category) in ('marketing', 'utility', 'authentication') then lower(p_category)
                     else t.category end;
  v_quality := case when lower(p_quality) in ('green', 'yellow', 'red', 'unknown') then lower(p_quality)
                    else t.quality end;
  v_reason := case when p_status is null then t.status_reason
                   when v_status in ('rejected', 'paused', 'disabled') then left(nullif(btrim(p_reason), ''), 300)
                   else null end;
  if v_status = t.status and v_category is not distinct from t.category and v_quality = t.quality
     and v_reason is not distinct from t.status_reason
     and (p_meta_id is null or t.meta_template_id is not distinct from p_meta_id) then
    return 'duplicate';
  end if;
  update public.message_templates set
    status = v_status,
    status_reason = v_reason,
    status_at = case when v_status <> t.status or v_reason is distinct from t.status_reason then now() else status_at end,
    category = v_category,
    quality = v_quality,
    meta_template_id = coalesce(meta_template_id, nullif(p_meta_id, '')),
    updated_at = now()
  where id = t.id;
  if v_status = 'approved' and t.status <> 'approved' and t.replaces_id is not null then
    update public.message_templates set status = 'archived', status_at = now(), updated_at = now()
     where id = t.replaces_id and org_id = t.org_id and status in ('approved', 'paused', 'disabled');
  end if;
  return 'stored';
end;
$$;

-- 2. One template notice of a clinic's WhatsApp account. The template is found by Meta's id, else by its Meta name
--    <key>_v<version> and language.
create or replace function public._wa_template_notice(p_conn public.channel_connections, p_field text, v jsonb)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_meta text := nullif(v ->> 'message_template_id', '');
  v_name text := nullif(v ->> 'message_template_name', '');
  v_lang text := nullif(v ->> 'message_template_language', '');
  v_event text := upper(coalesce(v ->> 'event', ''));
  v_template uuid;
  v_reason text;
begin
  select x.id into v_template from public.message_templates x
   where x.org_id = p_conn.org_id and x.kind = 'template' and x.deleted_at is null
     and (x.meta_template_id = v_meta
          or (x.meta_template_id is null and x.key || '_v' || x.version = v_name
              and (v_lang is null or x.language = v_lang)))
   order by (x.meta_template_id = v_meta) desc nulls last, x.version desc
   limit 1;
  if v_template is null then
    return 'dropped';
  end if;
  update public.channel_connections set waba_status_fields = true, updated_at = now()
   where id = p_conn.id and not waba_status_fields;
  if p_field = 'message_template_status_update' then
    v_reason := concat_ws(': ', nullif(nullif(v ->> 'reason', ''), 'NONE'),
                          nullif(v -> 'other_info' ->> 'title', ''), nullif(v -> 'other_info' ->> 'description', ''));
    return public.wa_template_status(
      v_template,
      case v_event when 'APPROVED' then 'approved' when 'REINSTATED' then 'approved' when 'REJECTED' then 'rejected'
                   when 'PENDING' then 'submitted' when 'IN_APPEAL' then 'submitted' when 'PAUSED' then 'paused'
                   when 'DISABLED' then 'disabled' when 'ARCHIVED' then 'archived'
                   when 'PENDING_DELETION' then 'archived' when 'DELETED' then 'archived' end,
      nullif(v_reason, ''),
      null,
      case when v_event = 'FLAGGED' then 'red' end,
      v_meta);
  elsif p_field = 'template_category_update' then
    return public.wa_template_status(v_template, null, null,
                                     coalesce(v ->> 'new_category', v ->> 'correct_category'), null, v_meta);
  elsif p_field = 'message_template_quality_update' then
    return public.wa_template_status(v_template, null, null, null, v ->> 'new_quality_score', v_meta);
  end if;
  return 'dropped';
end;
$$;

-- 3. wa_ingest: the template fields, and org_id / engine_due in the answer.
do $mig$
declare
  v_def text := pg_get_functiondef('public.wa_ingest(uuid,jsonb)'::regprocedure);
  v_new text := v_def;
  pairs text[][] := array[
    array[$a$  v_result text;
begin$a$,
          $a$  v_result text;
  v_tpl int := 0;
begin$a$],
    array[$a$      if ch ->> 'field' <> 'messages' or v -> 'metadata' ->> 'phone_number_id' is distinct from conn.phone_number_id then$a$,
          $a$      -- Template notices (specs/017 M4) come for the clinic's WhatsApp account (entry id = business_id).
      if ch ->> 'field' in ('message_template_status_update', 'template_category_update',
                            'message_template_quality_update') then
        v_r := case when conn.business_id is null or e ->> 'id' is not distinct from conn.business_id
                    then public._wa_template_notice(conn, ch ->> 'field', v) else 'dropped' end;
        v_tpl := v_tpl + (v_r = 'stored')::int; v_dup := v_dup + (v_r = 'duplicate')::int;
        v_dropped := v_dropped + (v_r = 'dropped')::int;
        continue;
      end if;
      if ch ->> 'field' <> 'messages' or v -> 'metadata' ->> 'phone_number_id' is distinct from conn.phone_number_id then$a$],
    array[$a$  v_result := case when v_stored > 0 then 'stored' when v_dup > 0 then 'duplicate' else 'dropped' end;$a$,
          $a$  v_result := case when v_stored + v_tpl > 0 then 'stored' when v_dup > 0 then 'duplicate' else 'dropped' end;$a$],
    array[$a$  return jsonb_build_object('result', v_result, 'stored', v_stored, 'duplicate', v_dup, 'dropped', v_dropped);$a$,
          $a$  return jsonb_build_object('result', v_result, 'stored', v_stored + v_tpl, 'duplicate', v_dup, 'dropped', v_dropped,
    'org_id', conn.org_id,
    -- The instant path (research R6): rules or runs of this clinic to process now.
    'engine_due', v_stored > 0 and (
      exists (select 1 from public.engine_queue q where q.org_id = conn.org_id and q.processed_at is null
                and (q.not_before is null or q.not_before <= now()))
      or exists (select 1 from public.flow_runs r where r.org_id = conn.org_id and r.status in ('active', 'waiting')
                   and r.next_at <= now())));$a$]
  ];
  i int;
begin
  if v_def like '%_wa_template_notice%' then
    return;
  end if;
  for i in 1 .. array_length(pairs, 1) loop
    if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
      raise exception 'wa_ingest anchor % not found exactly once (engine)', i;
    end if;
    v_new := replace(v_new, pairs[i][1], pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;

-- 4. _wa_message: the button id or payload, the answered message, and the engine's reply handling.
do $mig$
declare
  v_def text := pg_get_functiondef('public._wa_message(public.channel_connections,jsonb,text,text)'::regprocedure);
  v_new text := v_def;
  pairs text[][] := array[
    array[$a$  v_new_lead boolean := false;
begin$a$,
          $a$  v_new_lead boolean := false;
  v_msg uuid := gen_random_uuid();
begin$a$],
    array[$a$  insert into public.messages (id, org_id, conversation_id, direction, kind, body, media_id, media_mime, provider_id,
                               sent_via, state, occurred_at)
  values (gen_random_uuid(), v_org, cv.id, 'in', v_kind, left(v_body, 4096), v_media, v_mime, v_pid, 'api', 'received', v_at);$a$,
          $a$  insert into public.messages (id, org_id, conversation_id, direction, kind, body, media_id, media_mime, provider_id,
                               sent_via, state, occurred_at, reply_payload, context_provider_id)
  values (v_msg, v_org, cv.id, 'in', v_kind, left(v_body, 4096), v_media, v_mime, v_pid, 'api', 'received', v_at,
          left(coalesce(m -> 'interactive' -> 'button_reply' ->> 'id', m -> 'interactive' -> 'list_reply' ->> 'id',
                        m -> 'button' ->> 'payload'), 256),
          left(m -> 'context' ->> 'id', 200));$a$],
    array[$a$  perform public.set_engagement(i.id);
  perform public.set_temperature(v_contact);
  return 'stored';$a$,
          $a$  -- specs/017 decision 4: a button routes its run, free text hands over. Never loses the message.
  begin
    perform public.engine_on_reply(cv.id, v_msg);
  exception when others then
    if not exists (select 1 from public.platform_audit a where a.action = 'engine_error' and a.at > now() - interval '1 hour') then
      insert into public.platform_audit (admin_id, action, org_id, detail)
      values (null, 'engine_error', v_org, jsonb_build_object('where', 'engine_on_reply', 'sqlstate', sqlstate,
                                                              'message', left(sqlerrm, 300)));
    end if;
  end;
  perform public.set_engagement(i.id);
  perform public.set_temperature(v_contact);
  return 'stored';$a$]
  ];
  i int;
begin
  if v_def like '%engine_on_reply%' then
    return;
  end if;
  for i in 1 .. array_length(pairs, 1) loop
    if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
      raise exception '_wa_message anchor % not found exactly once (engine)', i;
    end if;
    v_new := replace(v_new, pairs[i][1], pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;

-- 5. _wa_status: Meta's pricing (category, billable, actual cost), marketing-only opt-out, marketing hold.
do $mig$
declare
  v_def text := pg_get_functiondef('public._wa_status(public.channel_connections,jsonb)'::regprocedure);
  v_new text := v_def;
  pairs text[][] := array[
    array[$a$  v_delta int;
begin$a$,
          $a$  v_delta int;
  v_cat text;
  v_billable boolean;
  v_price int;
begin$a$],
    array[$a$    elsif v_code = '131050' then
      update public.channel_identities set permission = 'withdrawn', permission_at = v_at,
             permission_source = 'meta_opt_out' where id = cv.identity_id;$a$,
          $a$    elsif v_code = '131050' then
      -- specs/017: Meta's marketing opt-out blocks marketing only; utility and replies still go.
      update public.channel_identities set permission_at = v_at, permission_source = 'meta_opt_out',
             updated_at = now() where id = cv.identity_id;
    elsif v_code = '131049' then
      update public.channel_identities set marketing_held_until = v_at + interval '24 hours', updated_at = now()
       where id = cv.identity_id;$a$],
    array[$a$  perform public.set_engagement(cv.identity_id);
  perform public.set_temperature(cv.contact_id);
  return 'stored';$a$,
          $a$  -- specs/017 decision 2: Meta's category and billable flag; the actual cost replaces the estimate.
  if msg.direction = 'out' and v_status <> 'failed' and jsonb_typeof(st -> 'pricing') = 'object' then
    v_cat := case lower(st -> 'pricing' ->> 'category')
               when 'marketing' then 'marketing' when 'marketing_lite' then 'marketing'
               when 'utility' then 'utility'
               when 'authentication' then 'authentication' when 'authentication_international' then 'authentication'
               when 'service' then 'service' when 'referral_conversion' then 'service' end;
    v_billable := case lower(st -> 'pricing' ->> 'billable') when 'true' then true when 'false' then false end;
    update public.messages set pricing_category = coalesce(v_cat, pricing_category),
           billable = coalesce(v_billable, billable), updated_at = now()
     where id = msg.id and (pricing_category is distinct from coalesce(v_cat, pricing_category)
                            or billable is distinct from coalesce(v_billable, billable));
    if v_billable is not null then
      v_price := case when not v_billable or v_cat is null then 0
                      else public._engine_price(
                             public._engine_country(v_org, (select x.address from public.channel_identities x
                                                             where x.id = cv.identity_id)),
                             case when v_cat = 'service' then 'utility' else v_cat end) end;
      if (v_price > 0 or coalesce(msg.cost_usd_micro, 0) > 0)
         and (not msg.cost_confirmed or msg.cost_usd_micro is distinct from v_price) then
        perform public.spend_add(v_org, msg.id, v_price, true);
      end if;
    end if;
  end if;
  perform public.set_engagement(cv.identity_id);
  perform public.set_temperature(cv.contact_id);
  return 'stored';$a$]
  ];
  i int;
begin
  if v_def like '%spend_add%' then
    return;
  end if;
  for i in 1 .. array_length(pairs, 1) loop
    if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
      raise exception '_wa_status anchor % not found exactly once (engine)', i;
    end if;
    v_new := replace(v_new, pairs[i][1], pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;

-- 6. The template a step can send now: the one named if approved, else the latest approved version of the same key
--    (an edited template keeps sending v<n> until v<n+1> is approved; a step that still names v<n> sends v<n+1> once
--    v<n> is archived by that approval). Replaces M2's version, which only looked at earlier versions.
create or replace function public._engine_sendable_template(p_template uuid)
returns public.message_templates
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  t public.message_templates;
  v public.message_templates;
begin
  select * into t from public.message_templates where id = p_template and deleted_at is null;
  if t.id is null then
    return v;
  end if;
  if t.kind = 'session' or t.status = 'approved' then
    return t;
  end if;
  select * into v from public.message_templates x
   where x.org_id = t.org_id and x.key = t.key and x.language = t.language and x.kind = 'template'
     and x.status = 'approved' and x.deleted_at is null
   order by x.version desc limit 1;
  return v;
end;
$$;

-- 7. The Inbox's template send (FR-023), for wa-templates send_template with the service role after it checked the
--    member's inbox.reply. 016's reply checks (do not message, stop) plus the engine's checks that apply to a person
--    sending by hand (an approved template of the clinic, Meta's marketing opt-out and per-person hold, values for
--    every variable). Quiet hours, weekly limits and the spending cap are for automatic sends only.
--    Returns what to send to Meta; the same p_id twice returns the state found and sends nothing.
create or replace function public.wa_template_outbound(p_member uuid, p_conversation uuid, p_id uuid, p_template uuid,
                                                       p_values jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  cv public.conversations;
  i public.channel_identities;
  c public.contacts;
  t public.message_templates;
  v_values jsonb := case when jsonb_typeof(p_values) = 'object' then p_values else '{}'::jsonb end;
  v_body jsonb := '[]'::jsonb;
  v_header jsonb := '[]'::jsonb;
  v_buttons jsonb := '[]'::jsonb;
  v_text text;
  v_val text;
  m text;
  b jsonb;
  n int := 0;
  v_state text;
begin
  select * into cv from public.conversations where id = p_conversation and deleted_at is null;
  if cv.id is null or not exists (select 1 from public.members x where x.id = p_member and x.org_id = cv.org_id
                                  and x.is_active) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  select state into v_state from public.messages where id = p_id;
  if v_state is not null then
    return jsonb_build_object('state', v_state);
  end if;
  select * into i from public.channel_identities where id = cv.identity_id;
  select * into c from public.contacts where id = cv.contact_id;
  if c.do_not_message or i.permission = 'withdrawn' then
    raise exception 'do_not_message' using errcode = 'P0001';
  end if;
  select * into t from public.message_templates where id = p_template and org_id = cv.org_id and deleted_at is null;
  t := public._engine_sendable_template(t.id);
  if t.id is null or t.kind <> 'template' or t.status <> 'approved' then
    raise exception 'not_ready' using errcode = 'P0001';
  end if;
  if t.category = 'marketing' then
    if i.permission_source = 'meta_opt_out' then
      raise exception 'opted_out' using errcode = 'P0001';
    end if;
    if i.marketing_held_until > now() then
      raise exception 'marketing_limit' using errcode = 'P0001';
    end if;
  end if;
  -- Named parameters (research R1, R4): one value per variable; Meta refuses new lines and empty values.
  v_text := concat_ws(E'\n', nullif(t.header_text, ''), t.body, nullif(t.footer, ''));
  for m in select distinct (regexp_matches(v_text, '\{\{([a-z_]+)\}\}', 'g'))[1] loop
    v_val := nullif(btrim(regexp_replace(coalesce(v_values ->> m, ''), '\s+', ' ', 'g')), '');
    v_val := coalesce(v_val, nullif(btrim(t.variable_fallbacks ->> m), ''));
    if v_val is null then
      raise exception 'invalid_input' using errcode = 'P0001';
    end if;
    if position('{{' || m || '}}' in coalesce(t.header_text, '')) > 0 then
      v_header := v_header || jsonb_build_array(jsonb_build_object('name', m, 'value', left(v_val, 60)));
    end if;
    if position('{{' || m || '}}' in t.body) > 0 then
      v_body := v_body || jsonb_build_array(jsonb_build_object('name', m, 'value', left(v_val, 1000)));
    end if;
    v_text := replace(v_text, '{{' || m || '}}', v_val);
  end loop;
  for b in select * from jsonb_array_elements(t.buttons) loop
    if b ->> 'type' = 'quick_reply' then
      v_buttons := v_buttons || jsonb_build_array(jsonb_build_object('index', n,
                     'payload', left('msg:' || p_id || ':' || coalesce(nullif(b ->> 'key', ''), n::text), 256)));
    end if;
    n := n + 1;
  end loop;
  insert into public.messages (id, org_id, conversation_id, direction, kind, body, sent_via, state, sender_member_id,
                               occurred_at, created_by, updated_by, template_id, pricing_category)
  values (p_id, cv.org_id, cv.id, 'out', 'template', left(v_text, 4096), 'api', 'queued', p_member, now(), p_member,
          p_member, t.id, t.category)
  on conflict (id) do nothing;
  return jsonb_build_object(
    'state', (select x.state from public.messages x where x.id = p_id),
    'to', case when i.address like '+%' then regexp_replace(i.address, '\D', '', 'g') end,
    'recipient', case when i.address like '+%' then null else i.address end,
    'org_id', cv.org_id,
    'connection_id', coalesce(cv.connection_id, (select x.id from public.channel_connections x
                                                  where x.org_id = cv.org_id and x.channel = 'whatsapp'
                                                    and x.deleted_at is null limit 1)),
    'template', jsonb_build_object('name', t.key || '_v' || t.version, 'language', t.language,
                                   'header', v_header, 'body', v_body, 'buttons', v_buttons));
end;
$$;

-- The result of that Meta call: 016's message and conversation result, the estimated cost on the clinic's day
-- (decision 2), and research R7's marks on the person or the template.
create or replace function public.wa_template_result(p_id uuid, p_provider text, p_error text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  msg public.messages;
  cv public.conversations;
  v_code int := nullif(regexp_replace(coalesce(p_error, ''), '\D', '', 'g'), '')::int;
begin
  select * into msg from public.messages where id = p_id;
  if msg.id is null then
    return;
  end if;
  perform public.wa_outbound_result(p_id, p_provider, p_error);
  select * into cv from public.conversations where id = msg.conversation_id;
  if p_provider is not null then
    perform public.spend_add(msg.org_id, p_id,
                             public._engine_cost(msg.org_id, (select x.address from public.channel_identities x
                                                                where x.id = cv.identity_id),
                                                 msg.pricing_category, cv.id),
                             false);
    return;
  end if;
  if v_code = 131049 then
    update public.channel_identities set marketing_held_until = now() + interval '24 hours', updated_at = now()
     where id = cv.identity_id;
  elsif v_code = 131050 then
    update public.channel_identities set permission_source = 'meta_opt_out', permission_at = now(), updated_at = now()
     where id = cv.identity_id;
  elsif v_code between 132000 and 132016 then
    update public.message_templates set status = case when v_code in (132015, 132016) then 'paused' else status end,
           status_reason = 'meta_' || v_code, status_at = now(), updated_at = now()
     where id = msg.template_id;
  end if;
end;
$$;

-- 8. Grants: all server only (wa-webhook and wa-templates call them with the service role).
do $do$
declare
  f text;
begin
  foreach f in array array[
    'public.wa_template_status(uuid,text,text,text,text,text)',
    'public._wa_template_notice(public.channel_connections,text,jsonb)',
    'public.wa_ingest(uuid,jsonb)', 'public._wa_message(public.channel_connections,jsonb,text,text)',
    'public._wa_status(public.channel_connections,jsonb)', 'public._engine_sendable_template(uuid)',
    'public.wa_template_outbound(uuid,uuid,uuid,uuid,jsonb)', 'public.wa_template_result(uuid,text,text)'] loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
  end loop;
end
$do$;
