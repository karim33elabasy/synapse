-- Growth engine part 2 (specs/017, M6 / US8 T047): AI scoring and the final temperature (station 5).
--   * The rating selection of the data model (FR-046/047), ai_mark(conversation): a conversation with one message or
--     with messages from one side only keeps the automatic lowest rating and never goes to the AI; a person who
--     booked, said stop, has a wrong number or is marked "do not message" is not rated; a conversation never rated
--     with both sides talking, or rated before with more than five new messages since, waits for the AI (ad leads
--     first). A hand rating holds until the next of these. Called after every message written: _wa_message
--     (inbound), wa_outbound_result (016's replies and the Inbox's template send through wa_template_result) and
--     engine_send_result (the engine's sends); each call is wrapped so a rating problem never loses a message.
--   * ai-rate's database side (server contract "ai-rate"): ai_key() (the Gemini key from Vault, service role only),
--     ai_claim_batch (one clinic's waiting conversations, ad leads and Rate now first, within the day's budget and
--     the clinic's share, claimed for 5 minutes; their messages as data with the media kind, the names to remove
--     and the clinic's service list, research R24/R25; nothing is stored), ai_save_rating (checks every value again
--     in SQL, research R26; the conversation's columns, a history row, the counter reset to the messages after the
--     included one, the temperature, score_changed), ai_release (a missing or refused result goes back to the
--     queue), ai_usage_add, ai_pause (HTTP 429 or two failures in a row: paused until the next midnight Pacific and
--     one platform_audit row for the Synapse team), engine_rate_now (Rate now: inbox.view, the clinic's daily limit,
--     priority 3).
--   * Hand ratings (set_rating_by_hand, and the merge_row route of the contract): a device writes rating,
--     ai_item_id, ai_service_key, ai_concerns and ai_reason (the note) through merge_row (inbox.view); the trigger
--     conversations_rating_by_hand recognises a device's write by its field_times and makes it a hand rating (source
--     manual, checked, holds until more than five new messages), keeps it in the history and raises score_changed.
--     rating_checked alone is "Looks right" on a low-confidence rating. engagement_settings gains intent_weight,
--     hot_min and warm_min on merge_row (Settings › Temperature, tags.manage), and a change recomputes the clinic's
--     temperatures like 016's numbers.
--   * temperature_of (research R30, decision 6): the facts first (unchanged); then a booking or an arrival in the
--     last 7 days makes a person Ready; then engagement (hot 90, warm 60, cold 20) joined with the latest AI score (a
--     low confidence one only once checked) or hand grade: final = (engagement x (100 - w) + intent x w) / 100,
--     Ready at hot_min (70), Interested at warm_min (40), else Quiet; with weight 0 or no intent, engagement alone
--     (016's words). intent_weight stays 0 on every clinic until trial T5 passes (T046); this migration sets
--     nothing. set_temperature raises temperature_changed when the word changes; appointments recompute the
--     temperature and the rating selection when booked or when their status changes.
--   * Computed tags in rule conditions (data model "Computed tags added"): _engine_computed_tag(contact, key) answers
--     the shipped computed tags of 016 and the new ones (ai_hot/warm/cold, ai_unrated, ai_concern_*,
--     ai_low_confidence, in_any_flow/in_care_flow/in_sales_flow, service_no_next_step) on the server, so a rule's
--     "tags" condition may name rule:<key> as the device's filters do (engine_condition anchor patch); a preset keeps
--     rule:<key> as it is (_preset_tree anchor patch).
-- ai_settings.enabled stays false and no key is set here: the Synapse team sets the key in the admin console and
-- switches the AI on after T046.
-- Live functions are patched at exact anchors read from their live definitions: an anchor not found exactly once
-- raises; a function that already carries the marker "(engine_ai)" is skipped. Every function is security definer
-- with an empty search_path, revoked from public and anon (server-only ones also from authenticated); create or
-- replace keeps the grants of the patched ones. Nothing is dropped, deleted or truncated.

-- 1. The rating selection (FR-046/047). Server only.
create or replace function public._ai_excluded(p_conversation uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  -- No person behind the conversation (reception still has to pick one), "do not message", said stop, a wrong
  -- number (no WhatsApp on the number, or a flow call answered "wrong number" in the last 90 days), or booked
  -- (an appointment from today on that is not cancelled or missed).
  select cv.contact_id is null
      or exists (select 1 from public.contacts c where c.id = cv.contact_id and c.do_not_message)
      or exists (select 1 from public.channel_identities i where i.id = cv.identity_id
                   and (i.permission = 'withdrawn' or i.wa_state = 'none'))
      or exists (select 1 from public.flow_tasks t where t.contact_id = cv.contact_id and t.org_id = cv.org_id
                   and t.outcome = 'wrong_number' and t.done_at > now() - interval '90 days')
      or exists (select 1 from public.appointments a
                  where a.org_id = cv.org_id and a.contact_id = cv.contact_id and a.deleted_at is null
                    and a.status in ('booked', 'confirmed', 'arrived', 'in_room')
                    and a.date >= (now() at time zone coalesce(nullif(o.timezone, ''), 'Africa/Cairo'))::date)
    from public.conversations cv join public.organizations o on o.id = cv.org_id
   where cv.id = p_conversation
$$;
revoke all on function public._ai_excluded(uuid) from public, anon, authenticated;

create or replace function public.ai_mark(p_conversation uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  cv public.conversations;
  v_in boolean;
  v_out boolean;
  v_new int;
  v_needs boolean;
  v_priority smallint;
begin
  select * into cv from public.conversations where id = p_conversation for update;
  if cv.id is null or cv.deleted_at is not null then
    return;
  end if;
  v_in := exists (select 1 from public.messages m where m.conversation_id = cv.id and m.direction = 'in'
                    and m.deleted_at is null);
  v_out := exists (select 1 from public.messages m where m.conversation_id = cv.id and m.direction = 'out'
                     and m.deleted_at is null and m.state <> 'failed');
  v_new := case when cv.rated_upto_at is null then cv.message_count
                else (select count(*) from public.messages m where m.conversation_id = cv.id
                        and m.occurred_at > cv.rated_upto_at and m.deleted_at is null) end;

  if cv.message_count <= 1 or not v_in or not v_out then
    -- One side only: the automatic lowest rating, never the AI (a hand rating holds).
    if cv.rating_source is distinct from 'manual'
       and (cv.rating is distinct from 'cold' or cv.rating_source is distinct from 'automatic') then
      update public.conversations set rating = 'cold', rating_source = 'automatic', rating_at = now(),
             needs_rating = false, rating_priority = 1, rating_claim_at = null, new_since_rating = v_new,
             updated_at = now()
       where id = cv.id;
      insert into public.conversation_ratings (org_id, conversation_id, contact_id, source, grade, upto_at, at)
      values (cv.org_id, cv.id, cv.contact_id, 'automatic', 'cold', cv.last_message_at, now());
    elsif cv.needs_rating or cv.new_since_rating is distinct from v_new then
      update public.conversations set needs_rating = false, rating_priority = 1, rating_claim_at = null,
             new_since_rating = v_new, updated_at = now()
       where id = cv.id;
    end if;
    return;
  end if;

  v_needs := not public._ai_excluded(cv.id) and (cv.rated_upto_at is null or v_new > 5);
  v_priority := case
    when not v_needs then 1
    when cv.rating_priority = 3 then 3
    when exists (select 1 from public.ad_touches t where t.id = cv.first_touch_id and t.ad_id is not null) then 2
    else 1 end;
  if cv.needs_rating is distinct from v_needs or cv.rating_priority is distinct from v_priority
     or cv.new_since_rating is distinct from v_new then
    update public.conversations set needs_rating = v_needs, rating_priority = v_priority,
           rating_claim_at = case when v_needs then rating_claim_at end, new_since_rating = v_new,
           updated_at = now()
     where id = cv.id;
  end if;
end;
$$;
revoke all on function public.ai_mark(uuid) from public, anon, authenticated;

-- The writers' call: a rating problem is told to the Synapse team once an hour and never loses the message.
create or replace function public._ai_mark_safe(p_conversation uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.ai_mark(p_conversation);
exception when others then
  if not exists (select 1 from public.platform_audit a where a.action = 'engine_error' and a.at > now() - interval '1 hour') then
    insert into public.platform_audit (admin_id, action, org_id, detail)
    values (null, 'engine_error', (select c.org_id from public.conversations c where c.id = p_conversation),
            jsonb_build_object('where', 'ai_mark', 'sqlstate', sqlstate, 'message', left(sqlerrm, 300)));
  end if;
end;
$$;
revoke all on function public._ai_mark_safe(uuid) from public, anon, authenticated;

-- 2. The final temperature (research R30, decision 6). Server only.
create or replace function public._ai_points(p_grade text)
returns int
language sql
immutable
security definer
set search_path = ''
as $$
  select case p_grade when 'hot' then 90 when 'warm' then 60 when 'cold' then 20 end
$$;
revoke all on function public._ai_points(text) from public, anon, authenticated;

create or replace function public._temperature_join(p_contact uuid, p_org uuid, p_engagement text)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.engagement_settings := public._grow_settings(p_org);
  cv public.conversations;
  v_today date := (now() at time zone coalesce(nullif((select o.timezone from public.organizations o where o.id = p_org), ''),
                                               'Africa/Cairo'))::date;
  v_w int := coalesce(s.intent_weight, 0);
  v_intent int;
  v_final int;
begin
  -- What they did: a booking or an arrival in the last 7 days makes a person Ready.
  if exists (select 1 from public.appointments a
              where a.org_id = p_org and a.contact_id = p_contact and a.deleted_at is null
                and ((a.created_at > now() - interval '7 days' and a.status not in ('cancelled', 'no_show'))
                     or (a.status in ('arrived', 'in_room', 'done') and a.date between v_today - 7 and v_today))) then
    return 'hot';
  end if;
  if v_w = 0 then
    return p_engagement;
  end if;
  -- Intent: the latest AI or hand rating of the person's conversations; a low confidence one only once checked.
  select * into cv from public.conversations x
   where x.org_id = p_org and x.contact_id = p_contact and x.deleted_at is null
     and x.rating_source in ('ai', 'manual') and x.rating is not null
   order by x.rating_at desc nulls last
   limit 1;
  if cv.id is null or (cv.rating_source = 'ai' and cv.ai_confidence = 'low' and not cv.rating_checked) then
    return p_engagement;
  end if;
  v_intent := case when cv.rating_source = 'ai' then coalesce(cv.ai_score, public._ai_points(cv.rating))
                   else public._ai_points(cv.rating) end;
  v_final := round((public._ai_points(p_engagement) * (100 - v_w) + v_intent * v_w) / 100.0);
  return case when v_final >= coalesce(s.hot_min, 70) then 'hot'
              when v_final >= coalesce(s.warm_min, 40) then 'warm'
              else 'cold' end;
end;
$$;
revoke all on function public._temperature_join(uuid, uuid, text) from public, anon, authenticated;

-- 2b. Computed tags on the server (the same rules as the device's ComputedTagSql, plus station 5's). Server only.
create or replace function public._engine_computed_tag(p_contact uuid, p_key text)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  c public.contacts;
  cv public.conversations;
begin
  select * into c from public.contacts where id = p_contact;
  if c.id is null then
    return false;
  end if;
  if p_key in ('ai_hot', 'ai_warm', 'ai_cold') or p_key like 'ai\_concern\_%' then
    -- The latest conversation rated by the AI or by hand.
    select * into cv from public.conversations x
     where x.contact_id = p_contact and x.deleted_at is null and x.rating_source in ('ai', 'manual')
     order by x.last_message_at desc nulls last
     limit 1;
    if cv.id is null then
      return false;
    end if;
  end if;
  return case p_key
    when 'ai_hot' then cv.rating = 'hot'
    when 'ai_warm' then cv.rating = 'warm'
    when 'ai_cold' then cv.rating = 'cold'
    when 'ai_concern_price' then cv.ai_concerns & 1 > 0
    when 'ai_concern_clean' then cv.ai_concerns & 2 > 0
    when 'ai_concern_fear' then cv.ai_concerns & 4 > 0
    when 'ai_concern_place' then cv.ai_concerns & 8 > 0
    when 'ai_concern_doctor' then cv.ai_concerns & 16 > 0
    when 'ai_concern_length' then cv.ai_concerns & 32 > 0
    when 'ai_unrated' then exists (select 1 from public.conversations x where x.contact_id = p_contact
                                     and x.deleted_at is null and x.needs_rating)
    when 'ai_low_confidence' then exists (select 1 from public.conversations x where x.contact_id = p_contact
                                            and x.deleted_at is null and x.rating_source = 'ai'
                                            and x.ai_confidence = 'low' and not x.rating_checked)
    when 'in_any_flow' then exists (select 1 from public.flow_runs r where r.contact_id = p_contact and not r.is_test
                                      and r.status in ('active', 'waiting'))
    when 'in_care_flow' then exists (select 1 from public.flow_runs r where r.contact_id = p_contact and not r.is_test
                                       and r.status in ('active', 'waiting') and r.kind = 'care')
    when 'in_sales_flow' then exists (select 1 from public.flow_runs r where r.contact_id = p_contact and not r.is_test
                                        and r.status in ('active', 'waiting') and r.kind = 'sales')
    when 'service_no_next_step' then
      exists (select 1 from public.visit_items vi join public.visits v on v.id = vi.visit_id
               where v.contact_id = p_contact and v.deleted_at is null and vi.deleted_at is null and vi.kind = 'service'
                 and v.visited_at > now() - interval '90 days'
                 and not exists (select 1 from public.appointments a
                                  where a.contact_id = p_contact and a.deleted_at is null
                                    and a.status not in ('cancelled', 'no_show')
                                    and (a.date > (v.visited_at at time zone 'UTC')::date or a.created_at > v.visited_at)))
      and not exists (select 1 from public.flow_runs r where r.contact_id = p_contact and not r.is_test
                        and r.status in ('active', 'waiting'))
    -- 016's shipped computed tags.
    when 'is_lead' then c.lifecycle = 'lead'
    when 'is_patient' then coalesce(c.lifecycle, 'active') not in ('lead', 'merged')
    when 'temp_hot' then c.temperature = 'hot'
    when 'temp_warm' then c.temperature = 'warm'
    when 'temp_cold' then c.temperature = 'cold'
    when 'temp_unreachable' then c.temperature = 'unreachable'
    when 'temp_not_interested' then c.temperature = 'not_interested'
    when 'came_from_ad' then c.first_touch_id is not null
    when 'wrote_on_whatsapp' then exists (select 1 from public.channel_identities i where i.contact_id = p_contact
                                            and i.deleted_at is null and i.channel = 'whatsapp'
                                            and i.last_inbound_at is not null)
    when 'direct_message' then c.first_touch_id is null
                               and exists (select 1 from public.channel_identities i where i.contact_id = p_contact
                                             and i.deleted_at is null and i.channel = 'whatsapp'
                                             and i.last_inbound_at is not null)
    when 'eng_engaged' then exists (select 1 from public.channel_identities i where i.contact_id = p_contact
                                      and i.deleted_at is null and i.engagement = 'engaged')
    when 'eng_reads_no_reply' then exists (select 1 from public.channel_identities i where i.contact_id = p_contact
                                             and i.deleted_at is null and i.engagement = 'reads_no_reply')
    when 'eng_does_not_read' then exists (select 1 from public.channel_identities i where i.contact_id = p_contact
                                            and i.deleted_at is null and i.engagement = 'does_not_read')
    when 'has_whatsapp' then exists (select 1 from public.channel_identities i where i.contact_id = p_contact
                                       and i.deleted_at is null and i.wa_state = 'confirmed')
    when 'no_whatsapp' then exists (select 1 from public.channel_identities i where i.contact_id = p_contact
                                      and i.deleted_at is null and i.wa_state = 'none')
                            and not exists (select 1 from public.channel_identities i where i.contact_id = p_contact
                                              and i.deleted_at is null and i.wa_state = 'confirmed')
    when 'no_visit_6m' then exists (select 1 from public.visits v where v.contact_id = p_contact and v.deleted_at is null)
                            and not exists (select 1 from public.visits v where v.contact_id = p_contact
                                              and v.deleted_at is null and v.visited_at >= now() - interval '6 months')
    when 'no_visit_12m' then exists (select 1 from public.visits v where v.contact_id = p_contact and v.deleted_at is null)
                             and not exists (select 1 from public.visits v where v.contact_id = p_contact
                                               and v.deleted_at is null and v.visited_at >= now() - interval '12 months')
    when 'waiting_for_reply' then exists (select 1 from public.conversations x where x.contact_id = p_contact
                                            and x.deleted_at is null and x.waiting_since is not null)
    else false
  end;
end;
$$;
revoke all on function public._engine_computed_tag(uuid, text) from public, anon, authenticated;

-- 3. Anchor patches of live functions.
do $mig$
declare
  f record;
  v_def text;
  v_new text;
  pairs text[];
begin
  for f in
    select * from (values
      ('public._wa_message(public.channel_connections,jsonb,text,text)', array[
        array[$a$  perform public.set_engagement(i.id);
  perform public.set_temperature(v_contact);
  return 'stored';$a$,
              $a$  perform public.set_engagement(i.id);
  -- (engine_ai) the rating selection (FR-046/047) before the temperature reads it.
  perform public._ai_mark_safe(cv.id);
  perform public.set_temperature(v_contact);
  return 'stored';$a$]]),
      ('public.wa_outbound_result(uuid,text,text)', array[
        array[$a$  perform public.set_temperature((select contact_id from public.conversations where id = msg.conversation_id));
end;$a$,
              $a$  -- (engine_ai) the rating selection (FR-046/047) after the clinic's message.
  if p_provider is not null then
    perform public._ai_mark_safe(msg.conversation_id);
  end if;
  perform public.set_temperature((select contact_id from public.conversations where id = msg.conversation_id));
end;$a$]]),
      ('public.engine_send_result(uuid,text,text,jsonb)', array[
        array[$a$      perform public.set_temperature(cv.contact_id);
    end if;
    perform public._engine_send_done(p_send);$a$,
              $a$      -- (engine_ai) the rating selection (FR-046/047) after the engine's message.
      perform public._ai_mark_safe(cv.id);
      perform public.set_temperature(cv.contact_id);
    end if;
    perform public._engine_send_done(p_send);$a$]]),
      ('public.temperature_of(uuid)', array[
        array[$a$  v_msgs int;
begin$a$,
              $a$  v_msgs int;
  v_eng text;
begin$a$],
        array[$a$               and coalesce(i.median_reply_secs, 0) <= s.hot_reply_minutes * 60) then
    return 'hot';
  end if;
  if exists (select 1 from public.channel_identities i$a$,
              $a$               and coalesce(i.median_reply_secs, 0) <= s.hot_reply_minutes * 60) then
    v_eng := 'hot';
  end if;
  if v_eng is null and exists (select 1 from public.channel_identities i$a$],
        array[$a$                    or i.engagement = 'reads_no_reply')) then
    return 'warm';
  end if;
  return 'cold';
end;$a$,
              $a$                    or i.engagement = 'reads_no_reply')) then
    v_eng := 'warm';
  end if;
  -- (engine_ai) research R30: a booking or arrival in 7 days, then engagement joined with intent by the weight.
  return public._temperature_join(c.id, c.org_id, coalesce(v_eng, 'cold'));
end;$a$]]),
      ('public.set_temperature(uuid)', array[
        array[$a$  v text;
begin$a$,
              $a$  v text;
  v_old text;
  v_org uuid;
begin$a$],
        array[$a$  update public.contacts c set temperature = v, temperature_at = now()
  where c.id = p_contact and c.temperature is distinct from v;
end;$a$,
              $a$  select c.org_id, c.temperature into v_org, v_old from public.contacts c where c.id = p_contact;
  update public.contacts c set temperature = v, temperature_at = now()
  where c.id = p_contact and c.temperature is distinct from v;
  -- (engine_ai) a new word reaches the rules that listen to temperature_changed (only listened keys are queued).
  if v_org is not null and v_old is distinct from v then
    perform public.engine_enqueue(v_org, p_contact, 'temperature_changed', p_contact,
                                  jsonb_build_object('from', v_old, 'to', v));
  end if;
end;$a$]]),
      ('public.merge_row(text,uuid,text,jsonb,timestamp with time zone)', array[
        array[$a$    when 'engagement_settings' then array['hot_reply_minutes', 'hot_within_days', 'reads_no_reply_after',
      'does_not_read_after', 'cold_after_days', 'updated_at', 'device_id']$a$,
              $a$    when 'engagement_settings' then array['hot_reply_minutes', 'hot_within_days', 'reads_no_reply_after',
      'does_not_read_after', 'cold_after_days', 'intent_weight', 'hot_min', 'warm_min', 'updated_at', 'device_id']$a$],
        array[$a$    when 'conversations' then array['unread_count', 'updated_at', 'device_id']$a$,
              $a$    -- (engine_ai) a hand rating and "Looks right" (the trigger conversations_rating_by_hand).
    when 'conversations' then array['unread_count', 'rating', 'ai_item_id', 'ai_service_key', 'ai_concerns',
      'ai_reason', 'rating_checked', 'updated_at', 'device_id']$a$]]),
      ('public.engine_condition(uuid,jsonb,jsonb)', array[
        array[$a$    v_num := (select count(distinct t.tag_id) from public.contact_tags t
               where t.contact_id = p_contact and t.tag_id::text = any (v_list));$a$,
              $a$    v_num := (select count(distinct t.tag_id) from public.contact_tags t
               where t.contact_id = p_contact and t.tag_id::text = any (v_list))
           -- (engine_ai) a computed tag (rule:<key>) is worked out, as on the device.
           + (select count(distinct k) from unnest(v_list) k
               where k like 'rule:%' and public._engine_computed_tag(p_contact, substr(k, 6)));$a$]]),
      ('public._preset_tree(uuid,text,jsonb,jsonb)', array[
        array[$a$    if v_field = 'in_flow' and x in ('any', 'care', 'sales') or x like 'missing:%' then$a$,
              $a$    -- (engine_ai) a computed tag (rule:<key>) is the same in every clinic.
    if v_field = 'in_flow' and x in ('any', 'care', 'sales') or x like 'missing:%'
       or (v_field = 'tags' and x like 'rule:%') then$a$]])
    ) as t(fn, pairs)
  loop
    v_def := pg_get_functiondef(f.fn::regprocedure);
    if v_def like '%(engine_ai)%' then
      continue;
    end if;
    v_new := v_def;
    pairs := f.pairs;
    for i in 1 .. array_length(pairs, 1) loop
      if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
        raise exception '% anchor % not found exactly once (engine_ai)', f.fn, i;
      end if;
      v_new := replace(v_new, pairs[i][1], pairs[i][2]);
    end loop;
    execute v_new;
  end loop;
end;
$mig$;

-- 4. Hand ratings from a device (merge_row, inbox.view) and "Looks right". A device's write is told apart from the
--    server's by field_times, which only merge_row writes.
create or replace function public._ai_rating_by_hand_before()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_hand boolean := (new.field_times -> 'rating', new.field_times -> 'ai_item_id', new.field_times -> 'ai_service_key',
                     new.field_times -> 'ai_concerns', new.field_times -> 'ai_reason')
                    is distinct from
                    (old.field_times -> 'rating', old.field_times -> 'ai_item_id', old.field_times -> 'ai_service_key',
                     old.field_times -> 'ai_concerns', old.field_times -> 'ai_reason');
  v_check boolean := (new.field_times -> 'rating_checked') is distinct from (old.field_times -> 'rating_checked');
begin
  if v_hand then
    if new.rating is null or new.rating not in ('hot', 'warm', 'cold') then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if new.ai_item_id is not null then
      if not exists (select 1 from public.catalog_items ci where ci.id = new.ai_item_id and ci.org_id = new.org_id
                       and ci.kind = 'service' and ci.deleted_at is null) then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
      new.ai_service_key := 'item';
    else
      new.ai_service_key := case when new.ai_service_key in ('general_checkup', 'unclear') then new.ai_service_key end;
    end if;
    new.ai_concerns := coalesce(new.ai_concerns, 0);
    new.ai_reason := nullif(btrim(left(coalesce(new.ai_reason, ''), 200)), '');
    new.ai_score := null;
    new.ai_confidence := null;
    new.rating_source := 'manual';
    new.rating_at := now();
    new.rating_checked := true;
    new.needs_rating := false;
    new.rating_priority := 1;
    new.rating_claim_at := null;
    new.rated_upto_at := coalesce(old.last_message_at, now());
    new.new_since_rating := 0;
  elsif v_check then
    -- "Looks right": a low-confidence rating checked by reception; never unchecked from a device.
    new.rating_checked := old.rating_checked or coalesce(new.rating_checked, false);
  end if;
  return new;
end;
$$;
revoke all on function public._ai_rating_by_hand_before() from public, anon, authenticated;

create or replace function public._ai_rating_by_hand_after()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.rating_source = 'manual'
     and (new.field_times -> 'rating', new.field_times -> 'ai_item_id', new.field_times -> 'ai_service_key',
          new.field_times -> 'ai_concerns', new.field_times -> 'ai_reason')
         is distinct from
         (old.field_times -> 'rating', old.field_times -> 'ai_item_id', old.field_times -> 'ai_service_key',
          old.field_times -> 'ai_concerns', old.field_times -> 'ai_reason') then
    insert into public.conversation_ratings (org_id, conversation_id, contact_id, source, grade, item_id, service_key,
                                             concerns, reason, upto_at, by_member, at)
    values (new.org_id, new.id, new.contact_id, 'manual', new.rating, new.ai_item_id, new.ai_service_key,
            new.ai_concerns, new.ai_reason, new.rated_upto_at,
            (select m.id from public.members m where m.id = new.updated_by), now());
    perform public.set_temperature(new.contact_id);
    if new.contact_id is not null then
      perform public.engine_enqueue(new.org_id, new.contact_id, 'score_changed', new.id,
                                    jsonb_build_object('grade', new.rating, 'source', 'manual'));
    end if;
  elsif new.rating_checked and not old.rating_checked then
    perform public.set_temperature(new.contact_id);
  end if;
  return null;
end;
$$;
revoke all on function public._ai_rating_by_hand_after() from public, anon, authenticated;

create or replace trigger conversations_rating_by_hand before update on public.conversations
  for each row when (new.field_times is distinct from old.field_times)
  execute function public._ai_rating_by_hand_before();
create or replace trigger conversations_rating_by_hand_after after update on public.conversations
  for each row when (new.field_times is distinct from old.field_times)
  execute function public._ai_rating_by_hand_after();

-- The same change online, for a caller that is not a synced device (contract: set_rating_by_hand). Goes through
-- merge_row, so the permission (inbox.view), the licence and the trigger above are the same.
create or replace function public.set_rating_by_hand(p_conversation uuid, p_grade text, p_item uuid default null,
                                                     p_concerns int default 0, p_note text default null,
                                                     p_service_key text default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_grade is null or p_grade not in ('hot', 'warm', 'cold') or coalesce(p_concerns, 0) not between 0 and 63
     or (p_service_key is not null and p_service_key not in ('item', 'general_checkup', 'unclear')) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  perform public.merge_row('conversations', p_conversation, 'PATCH',
                           jsonb_build_object('rating', p_grade, 'ai_item_id', p_item,
                                              'ai_service_key', case when p_item is not null then 'item' else p_service_key end,
                                              'ai_concerns', coalesce(p_concerns, 0),
                                              'ai_reason', nullif(btrim(left(coalesce(p_note, ''), 200)), ''),
                                              'updated_at', now()),
                           now());
end;
$$;
revoke all on function public.set_rating_by_hand(uuid, text, uuid, int, text, text) from public, anon;
grant execute on function public.set_rating_by_hand(uuid, text, uuid, int, text, text) to authenticated;

-- 5. Settings › Temperature: a new weight or minimum recomputes the clinic's temperatures at once (016's job).
create or replace trigger engagement_settings_intent_recompute
  after update of intent_weight, hot_min, warm_min on public.engagement_settings
  for each row
  when ((old.intent_weight, old.hot_min, old.warm_min) is distinct from (new.intent_weight, new.hot_min, new.warm_min))
  execute function public._grow_settings_changed();

-- 6. A booking or a change of its status: the temperature (the 7-day rule) and the rating selection (booked people
--    are not rated) follow at once.
create or replace function public._ai_appointments_trigger()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  r record;
begin
  if new.contact_id is null then
    return null;
  end if;
  for r in select cv.id from public.conversations cv
            where cv.org_id = new.org_id and cv.contact_id = new.contact_id and cv.deleted_at is null
              and (cv.needs_rating or cv.rated_upto_at is null)
  loop
    perform public._ai_mark_safe(r.id);
  end loop;
  perform public.set_temperature(new.contact_id);
  return null;
exception when others then
  -- Never block a booking.
  return null;
end;
$$;
revoke all on function public._ai_appointments_trigger() from public, anon, authenticated;
create or replace trigger appointments_ai after insert or update of status, contact_id, deleted_at on public.appointments
  for each row execute function public._ai_appointments_trigger();

-- 7. ai-rate's database side. All server only (service role), except engine_rate_now (a member's Rate now).
create or replace function public.ai_key()
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select d.decrypted_secret from public.ai_settings a join vault.decrypted_secrets d on d.id = a.key_secret_id
   where a.id = 1
$$;
revoke all on function public.ai_key() from public, anon, authenticated;

-- The clinic's day has ended (research R27: organizations.settings -> cash -> day_change_hour in its time zone):
-- conversations that moved before today's change hour are rated once it has passed.
create or replace function public._ai_day_start(p_org uuid)
returns timestamptz
language sql
stable
security definer
set search_path = ''
as $$
  select (date_trunc('day', now() at time zone coalesce(nullif(o.timezone, ''), 'Africa/Cairo'))
          + make_interval(hours => least(greatest(coalesce((o.settings -> 'cash' ->> 'day_change_hour')::int, 0), 0), 6)))
         at time zone coalesce(nullif(o.timezone, ''), 'Africa/Cairo')
    from public.organizations o where o.id = p_org
$$;
revoke all on function public._ai_day_start(uuid) from public, anon, authenticated;

create or replace function public.ai_usage_add(p_org uuid, p_requests int default 0, p_conversations int default 0,
                                               p_tokens_in bigint default 0, p_tokens_out bigint default 0,
                                               p_errors int default 0, p_rate_now int default 0)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.ai_usage (org_id, day, requests, conversations, tokens_in, tokens_out, errors, rate_now)
  values (p_org, current_date, greatest(coalesce(p_requests, 0), 0), greatest(coalesce(p_conversations, 0), 0),
          greatest(coalesce(p_tokens_in, 0), 0), greatest(coalesce(p_tokens_out, 0), 0),
          greatest(coalesce(p_errors, 0), 0), greatest(coalesce(p_rate_now, 0), 0))
  on conflict (org_id, day) do update set
    requests = public.ai_usage.requests + excluded.requests,
    conversations = public.ai_usage.conversations + excluded.conversations,
    tokens_in = public.ai_usage.tokens_in + excluded.tokens_in,
    tokens_out = public.ai_usage.tokens_out + excluded.tokens_out,
    errors = public.ai_usage.errors + excluded.errors,
    rate_now = public.ai_usage.rate_now + excluded.rate_now
$$;
revoke all on function public.ai_usage_add(uuid, int, int, bigint, bigint, int, int) from public, anon, authenticated;

-- HTTP 429, or two failures in a row of the service: stop until the next midnight Pacific (when Google's free
-- quota resets) and tell the Synapse team once (research R26). The reason is a code, never a message text.
create or replace function public.ai_pause(p_reason text)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_until timestamptz := (date_trunc('day', now() at time zone 'America/Los_Angeles') + interval '1 day')
                         at time zone 'America/Los_Angeles';
begin
  update public.ai_settings set paused_until = greatest(coalesce(paused_until, v_until), v_until), updated_at = now()
   where id = 1;
  insert into public.platform_audit (admin_id, action, org_id, detail)
  values (null, 'ai_paused', null, jsonb_build_object('reason', left(coalesce(p_reason, 'unknown'), 40), 'until', v_until));
  return v_until;
end;
$$;
revoke all on function public.ai_pause(text) from public, anon, authenticated;

-- A conversation whose result was missing or refused goes back to the queue (its claim is freed).
create or replace function public.ai_release(p_conversations uuid[])
returns void
language sql
security definer
set search_path = ''
as $$
  update public.conversations set rating_claim_at = null where id = any (coalesce(p_conversations, '{}'::uuid[]))
$$;
revoke all on function public.ai_release(uuid[]) from public, anon, authenticated;

-- One batch of one clinic (p_org, or the clinic with the most urgent waiting work): up to batch_size conversations
-- (Rate now, then ad leads, then the latest) within batch_tokens, claimed for 5 minutes. Answers
-- {state: ok | off | no_key | paused | budget | empty, org_id, model, batch_size, rpm, services, names, items}.
-- Each item carries short batch labels only toward the AI; the conversation id stays on the server side of ai-rate.
-- p_rate_now: only the conversations raised by Rate now (any hour); otherwise only those of an ended clinic day.
create or replace function public.ai_claim_batch(p_org uuid default null, p_rate_now boolean default false)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.ai_settings;
  v_org uuid := p_org;
  v_share int;
  v_lang text;
  v_items jsonb := '[]'::jsonb;
  v_ids uuid[] := '{}';
  v_tokens int := 0;
  v_n int := 0;
  v_msgs jsonb;
  v_chars int;
  cv public.conversations;
begin
  select * into a from public.ai_settings where id = 1;
  if a.id is null or not a.enabled then
    return jsonb_build_object('state', 'off');
  end if;
  if a.key_secret_id is null or not exists (select 1 from vault.secrets v where v.id = a.key_secret_id) then
    return jsonb_build_object('state', 'no_key');
  end if;
  if a.paused_until is not null and a.paused_until > now() then
    return jsonb_build_object('state', 'paused', 'until', a.paused_until);
  end if;
  if coalesce((select sum(u.requests) from public.ai_usage u where u.day = current_date), 0) >= a.daily_requests
     or coalesce((select sum(u.conversations) from public.ai_usage u where u.day = current_date), 0) >= a.daily_conversations then
    return jsonb_build_object('state', 'budget');
  end if;
  v_share := greatest(ceil(a.daily_conversations * a.per_clinic_share / 100.0)::int, 1);

  if v_org is null then
    select cv2.org_id into v_org
      from public.conversations cv2
     where cv2.needs_rating and (cv2.rating_claim_at is null or cv2.rating_claim_at < now() - interval '5 minutes')
       and public._engine_switch_on(cv2.org_id, 'ai')
       and (case when p_rate_now then cv2.rating_priority = 3
                 else cv2.last_message_at < public._ai_day_start(cv2.org_id) and now() >= public._ai_day_start(cv2.org_id)
                      and coalesce((select u.conversations from public.ai_usage u
                                     where u.org_id = cv2.org_id and u.day = current_date), 0) < v_share end)
     order by cv2.rating_priority desc, cv2.last_message_at desc
     limit 1;
    if v_org is null then
      return jsonb_build_object('state', 'empty');
    end if;
  elsif not public._engine_switch_on(v_org, 'ai') then
    return jsonb_build_object('state', 'off');
  elsif not p_rate_now and coalesce((select u.conversations from public.ai_usage u
                                      where u.org_id = v_org and u.day = current_date), 0) >= v_share then
    return jsonb_build_object('state', 'budget');
  end if;

  v_lang := coalesce(nullif(split_part((select o.locale from public.organizations o where o.id = v_org), '-', 1), ''), 'ar');
  for cv in
    select * from public.conversations x
     where x.org_id = v_org and x.needs_rating and x.deleted_at is null
       and (x.rating_claim_at is null or x.rating_claim_at < now() - interval '5 minutes')
       and (case when p_rate_now then x.rating_priority = 3
                 else x.rating_priority = 3
                      or (x.last_message_at < public._ai_day_start(v_org) and now() >= public._ai_day_start(v_org)) end)
     order by x.rating_priority desc, x.last_message_at desc
     limit a.batch_size
     for update skip locked
  loop
    -- The last 50 messages; on a re-rating, only those after the last rating (its reason goes as the summary).
    select coalesce(jsonb_agg(jsonb_build_array(m.direction, coalesce(m.body, ''), m.kind) order by m.occurred_at), '[]'::jsonb),
           coalesce(sum(least(char_length(coalesce(m.body, '')), 400)), 0)
      into v_msgs, v_chars
      from (select * from public.messages y
             where y.conversation_id = cv.id and y.deleted_at is null and y.state <> 'failed'
               and (cv.rated_upto_at is null or cv.rating_source = 'automatic' or y.occurred_at > cv.rated_upto_at)
             order by y.occurred_at desc
             limit 50) m;
    if v_n > 0 and v_tokens + v_chars / 3 + 60 > a.batch_tokens then
      exit;
    end if;
    v_n := v_n + 1;
    v_tokens := v_tokens + v_chars / 3 + 60;
    v_ids := v_ids || cv.id;
    v_items := v_items || jsonb_build_object(
      'label', 'c' || v_n,
      'conversation_id', cv.id,
      'upto_at', cv.last_message_at,
      'previous', case when cv.rating_source in ('ai', 'manual') then cv.ai_reason end,
      'msgs', v_msgs);
  end loop;
  if v_n = 0 then
    return jsonb_build_object('state', 'empty', 'org_id', v_org);
  end if;
  update public.conversations set rating_claim_at = now() where id = any (v_ids);

  return jsonb_build_object(
    'state', 'ok',
    'org_id', v_org,
    'model', a.model,
    'rpm', a.rpm,
    'items', v_items,
    -- The clinic's services (research R25), at most 60, in its language, grouped by department; s1..s60 toward the AI.
    'services', coalesce((select jsonb_agg(jsonb_build_object('key', 's' || q.n, 'id', q.id, 'name', q.name,
                                                               'department', q.department) order by q.n)
                            from (select row_number() over (order by d.name nulls last, coalesce(ci.name_i18n ->> v_lang, ci.name)) n,
                                         ci.id, left(coalesce(ci.name_i18n ->> v_lang, ci.name), 80) as name,
                                         left(coalesce(d.name_i18n ->> v_lang, d.name), 60) as department
                                    from public.catalog_items ci
                                    left join public.departments d on d.id = ci.department_id
                                   where ci.org_id = v_org and ci.kind = 'service' and ci.deleted_at is null
                                     and ci.is_active
                                   order by d.name nulls last, coalesce(ci.name_i18n ->> v_lang, ci.name)
                                   limit 60) q), '[]'::jsonb),
    -- Names to remove before anything leaves (research R24): the people of the batch and the clinic's staff.
    'names', coalesce((select jsonb_agg(distinct n.name) from (
                         select c.full_name as name from public.contacts c
                          where c.id in (select x.contact_id from public.conversations x where x.id = any (v_ids))
                         union all
                         select i.profile_name from public.channel_identities i
                          where i.id in (select x.identity_id from public.conversations x where x.id = any (v_ids))
                         union all
                         select m.display_name from public.members m where m.org_id = v_org and m.is_active
                         union all
                         select d.name from public.doctors d where d.org_id = v_org and d.deleted_at is null) n
                       where char_length(btrim(coalesce(n.name, ''))) >= 2), '[]'::jsonb));
end;
$$;
revoke all on function public.ai_claim_batch(uuid, boolean) from public, anon, authenticated;

-- One result (research R26), checked again here whatever ai-rate checked: grade, score 0-100 (a whole number),
-- service (an active service of the clinic, general_checkup or unclear), concerns 0-63, confidence, a reason of at
-- most 200 characters. Answers saved | invalid | stale | gone. A refused or stale result frees the claim.
create or replace function public.ai_save_rating(p_conversation uuid, p_upto timestamptz, p_result jsonb, p_model text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  cv public.conversations;
  r jsonb := coalesce(p_result, '{}'::jsonb);
  v_grade text := r ->> 'grade';
  v_score numeric;
  v_key text := r ->> 'service_key';
  v_item uuid;
  v_concerns numeric;
  v_conf text := r ->> 'confidence';
  v_reason text := btrim(coalesce(r ->> 'reason', ''));
begin
  select * into cv from public.conversations where id = p_conversation for update;
  if cv.id is null or cv.deleted_at is not null then
    return 'gone';
  end if;
  begin
    v_score := (r ->> 'score')::numeric;
    v_concerns := coalesce((r ->> 'concerns')::numeric, 0);
    v_item := nullif(r ->> 'item_id', '')::uuid;
  exception when others then
    v_score := null;
  end;
  if jsonb_typeof(r) <> 'object' or v_grade is null or v_grade not in ('hot', 'warm', 'cold')
     or v_score is null or v_score <> trunc(v_score) or v_score not between 0 and 100
     or v_concerns is null or v_concerns <> trunc(v_concerns) or v_concerns not between 0 and 63
     or v_conf is null or v_conf not in ('high', 'medium', 'low')
     or char_length(v_reason) not between 1 and 200
     or v_key is null or v_key not in ('item', 'general_checkup', 'unclear')
     or (v_key = 'item') <> (v_item is not null)
     or (v_item is not null and not exists (select 1 from public.catalog_items ci where ci.id = v_item
                                              and ci.org_id = cv.org_id and ci.kind = 'service' and ci.deleted_at is null))
     or char_length(coalesce(p_model, '')) not between 3 and 80 then
    update public.conversations set rating_claim_at = null where id = cv.id;
    return 'invalid';
  end if;
  -- A hand rating made while the AI worked holds (FR-053); so does a conversation no longer waiting.
  if not cv.needs_rating or (cv.rating_source = 'manual' and cv.rating_at >= coalesce(cv.rating_claim_at, now())) then
    update public.conversations set rating_claim_at = null where id = cv.id;
    return 'stale';
  end if;

  update public.conversations set
    rating = v_grade, rating_source = 'ai', rating_at = now(), rating_checked = false,
    ai_score = v_score::smallint, ai_item_id = v_item, ai_service_key = v_key, ai_concerns = v_concerns::smallint,
    ai_confidence = v_conf, ai_reason = v_reason,
    rated_upto_at = coalesce(p_upto, cv.last_message_at),
    new_since_rating = (select count(*) from public.messages m where m.conversation_id = cv.id and m.deleted_at is null
                          and m.occurred_at > coalesce(p_upto, cv.last_message_at)),
    needs_rating = false, rating_priority = 1, rating_claim_at = null, updated_at = now()
   where id = cv.id;
  insert into public.conversation_ratings (org_id, conversation_id, contact_id, source, grade, score, item_id,
                                           service_key, concerns, confidence, reason, model, upto_at, at)
  values (cv.org_id, cv.id, cv.contact_id, 'ai', v_grade, v_score::smallint, v_item, v_key, v_concerns::smallint,
          v_conf, v_reason, p_model, coalesce(p_upto, cv.last_message_at), now());
  -- Messages that arrived while the AI worked may already ask for the next rating.
  perform public.ai_mark(cv.id);
  perform public.set_temperature(cv.contact_id);
  if cv.contact_id is not null then
    perform public.engine_enqueue(cv.org_id, cv.contact_id, 'score_changed', cv.id,
                                  jsonb_build_object('grade', v_grade, 'score', v_score::int, 'source', 'ai',
                                                     'confidence', v_conf));
  end if;
  return 'saved';
end;
$$;
revoke all on function public.ai_save_rating(uuid, timestamptz, jsonb, text) from public, anon, authenticated;

-- Rate now (FR-049): a member with inbox.view, online. One conversation or all the clinic's waiting ones go first
-- (priority 3); one use of the clinic's daily limit (ai_settings.rate_now_daily, counted in
-- messaging_settings.rate_now_used for the clinic's day, so devices see it). Errors: not_allowed, ai_off,
-- limit_reached, nothing_to_rate. Answers {queued, used, limit}.
create or replace function public.engine_rate_now(p_org uuid default null, p_conversation uuid default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  a public.ai_settings;
  v_org uuid := p_org;
  v_today date;
  v_used int;
  v_n int;
begin
  if p_conversation is not null then
    select cv.org_id into v_org from public.conversations cv where cv.id = p_conversation and cv.deleted_at is null;
    if v_org is null or (p_org is not null and p_org <> v_org) then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
  end if;
  if v_org is null or public.my_member_id(v_org) is null or not public.has_permission(v_org, 'inbox.view') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  select * into a from public.ai_settings where id = 1;
  if a.id is null or not a.enabled or a.key_secret_id is null or not public._engine_switch_on(v_org, 'ai')
     or (a.paused_until is not null and a.paused_until > now()) then
    raise exception 'ai_off' using errcode = 'P0001';
  end if;
  v_today := (now() at time zone coalesce(nullif((select o.timezone from public.organizations o where o.id = v_org), ''),
                                         'Africa/Cairo'))::date;
  select case when ms.rate_now_day = v_today then ms.rate_now_used else 0 end into v_used
    from public.messaging_settings ms where ms.org_id = v_org and ms.deleted_at is null
   for update;
  v_used := coalesce(v_used, 0);
  if v_used >= a.rate_now_daily then
    raise exception 'limit_reached' using errcode = 'P0001';
  end if;
  update public.conversations set rating_priority = 3, updated_at = now()
   where org_id = v_org and needs_rating and deleted_at is null
     and (p_conversation is null or id = p_conversation);
  get diagnostics v_n = row_count;
  if v_n = 0 then
    raise exception 'nothing_to_rate' using errcode = 'P0001';
  end if;
  update public.messaging_settings set rate_now_used = v_used + 1, rate_now_day = v_today, updated_at = now()
   where org_id = v_org and deleted_at is null;
  perform public.ai_usage_add(v_org, 0, 0, 0, 0, 0, 1);
  return jsonb_build_object('org_id', v_org, 'queued', v_n, 'used', v_used + 1, 'limit', a.rate_now_daily);
end;
$$;
revoke all on function public.engine_rate_now(uuid, uuid) from public, anon;
grant execute on function public.engine_rate_now(uuid, uuid) to authenticated;

-- 8. Conversations that already wait in the right state: one pass of the selection over the recent ones, so the
--    first end of day after this migration finds them (bounded; the writers keep it right from now on).
do $mig$
declare
  r record;
begin
  for r in select cv.id from public.conversations cv
            where cv.deleted_at is null and cv.is_recent and cv.last_message_at > now() - interval '30 days'
            order by cv.last_message_at desc
            limit 20000
  loop
    perform public._ai_mark_safe(r.id);
  end loop;
end;
$mig$;
