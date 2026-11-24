-- Growth engine part 2 (specs/017, M2): the core of the server contract. The queue of engine events and its
-- writers, rule evaluation, entering flows (decision 3: care before sales, one live run per kind, higher priority
-- replaces, a tie keeps the earlier run), the run executor, the sending guards (research R13), rendering, send
-- results with spend tracking (decision 2), replies (decision 4), task outcomes, the coach's blocking checks,
-- activation, versions, previews, and the merge_row and merge_contacts patches.
--
-- All functions: security definer, empty search_path, revoked from public and anon; server-only ones also from
-- authenticated (called by Edge Functions with the service role, by triggers or by other functions).
-- Engine times are the clinic's time zone (organizations.timezone).

-- 1. Helpers.
create or replace function public._engine_settings(p_org uuid)
returns public.messaging_settings
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v public.messaging_settings;
begin
  select * into v from public.messaging_settings s where s.org_id = p_org;
  if v.id is null then
    v.org_id := p_org; v.quiet_from := 1320; v.quiet_to := 540; v.weekly_cap := 4; v.weekly_marketing_cap := 2;
    v.daily_spend_cap_usd_micro := 5000000; v.test_numbers := ''; v.engine_paused := false;
  end if;
  return v;
end;
$$;

create or replace function public._engine_tz(p_org uuid)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select nullif(o.timezone, '') from public.organizations o where o.id = p_org), 'Africa/Cairo')
$$;

-- The clinic's calendar day now.
create or replace function public._engine_day(p_org uuid)
returns date
language sql
stable
security definer
set search_path = ''
as $$
  select (now() at time zone public._engine_tz(p_org))::date
$$;

-- The first moment at or after p_from when the clinic's clock shows p_minute (minutes of the day).
create or replace function public._engine_next_local(p_org uuid, p_minute int, p_from timestamptz default now())
returns timestamptz
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_tz text := public._engine_tz(p_org);
  v_local timestamp := p_from at time zone v_tz;
  v_at timestamp := date_trunc('day', v_local) + make_interval(mins => p_minute);
begin
  if v_at < v_local then
    v_at := v_at + interval '1 day';
  end if;
  return v_at at time zone v_tz;
end;
$$;

-- A remote switch of 016's app_config ("engine", "ai"): a clinic row wins over the global row; on by default.
create or replace function public._engine_switch_on(p_org uuid, p_name text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select (c.switches ->> p_name)::boolean from public.app_config c where c.org_id = p_org and c.switches ? p_name),
    (select (c.switches ->> p_name)::boolean from public.app_config c where c.org_id is null and c.switches ? p_name),
    true)
$$;

-- The clinic's test numbers (comma-separated E.164 in messaging_settings.test_numbers), at most five.
create or replace function public._engine_test_numbers(p_org uuid)
returns text[]
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(array_agg(n) filter (where n ~ '^\+[0-9]{8,15}$'), '{}'::text[])
  from (select btrim(x) as n
          from unnest(string_to_array((public._engine_settings(p_org)).test_numbers, ',')) with ordinality as u(x, i)
         where i <= 5) s
$$;

-- The recipient's country from the E.164 prefix, else the clinic's country.
create or replace function public._engine_country(p_org uuid, p_address text)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when p_address like '+20%' then 'EG'
    when p_address like '+966%' then 'SA'
    when p_address like '+971%' then 'AE'
    when p_address like '+965%' then 'KW'
    when p_address like '+974%' then 'QA'
    when p_address like '+973%' then 'BH'
    when p_address like '+968%' then 'OM'
    else coalesce((select nullif(o.settings ->> 'country', '') from public.organizations o where o.id = p_org), 'EG')
  end
$$;

-- Meta's price of one message (research R15): the latest price_table row valid today.
create or replace function public._engine_price(p_country text, p_category text)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select p.usd_micro from public.price_table p
                    where p.country = p_country and p.category = p_category and p.valid_from <= current_date
                    order by p.valid_from desc limit 1), 0)
$$;

-- The estimated cost of one send: free inside the free entry window; a conversation message is free while the
-- number's 1,000 free service messages of the month last, else the utility rate; a template costs its category.
create or replace function public._engine_cost(p_org uuid, p_address text, p_category text, p_conversation uuid)
returns integer
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  cv public.conversations;
  v_used int;
begin
  if p_category is null then
    return 0;
  end if;
  select * into cv from public.conversations where id = p_conversation;
  if cv.free_ends_at is not null and cv.free_ends_at > now() then
    return 0;
  end if;
  if p_category = 'service' then
    select coalesce(max(c.free_service_used), 0) into v_used from public.channel_connections c
     where c.org_id = p_org and c.deleted_at is null;
    if v_used < 1000 then
      return 0;
    end if;
    return public._engine_price(public._engine_country(p_org, p_address), 'utility');
  end if;
  return public._engine_price(public._engine_country(p_org, p_address), p_category);
end;
$$;

-- contacts.live_flows: how many live (non-test) runs a person has, so members without automation.view see it.
create or replace function public._engine_live_flows(p_contact uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.contacts c set live_flows = x.n
    from (select count(*)::smallint as n from public.flow_runs r
           where r.contact_id = p_contact and r.status in ('active', 'waiting') and not r.is_test) x
   where c.id = p_contact and c.live_flows is distinct from x.n
$$;

-- One number on the flow screen (flow_step_stats); test runs are never counted.
create or replace function public._engine_stat(p_run uuid, p_step uuid, p_col text, p_n bigint default 1,
                                               p_reason text default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.flow_runs;
  v_day date;
  v_id uuid;
begin
  if p_step is null then
    return;
  end if;
  select * into r from public.flow_runs where id = p_run;
  if r.id is null or r.is_test then
    return;
  end if;
  if p_col not in ('entered', 'sent', 'delivered', 'read', 'replied', 'failed', 'expired', 'booked', 'paid_minor',
                   'cost_usd_micro', 'free_count', 'skipped') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  -- Bookings and money "after the flow" count on the day the person entered (decision 9).
  v_day := case when p_col in ('booked', 'paid_minor') then (r.entered_at at time zone public._engine_tz(r.org_id))::date
                else public._engine_day(r.org_id) end;
  v_id := public._uuid_v5(p_step::text || '|' || v_day || '|' || coalesce(r.split_side, ''));
  insert into public.flow_step_stats (id, org_id, flow_id, version_id, step_id, day, split_side)
  select v_id, r.org_id, s_v.flow_id, s.version_id, s.id, v_day, coalesce(r.split_side, '')
    from public.flow_steps s join public.flow_versions s_v on s_v.id = s.version_id
   where s.id = p_step
  on conflict (step_id, day, split_side) do nothing;
  if p_col = 'skipped' then
    update public.flow_step_stats
       set skipped = skipped || jsonb_build_object(coalesce(p_reason, 'other'),
                                                   coalesce((skipped ->> coalesce(p_reason, 'other'))::int, 0) + p_n),
           updated_at = now()
     where step_id = p_step and day = v_day and split_side = coalesce(r.split_side, '');
  else
    execute format('update public.flow_step_stats set %1$I = %1$I + $1, updated_at = now()
                     where step_id = $2 and day = $3 and split_side = $4', p_col)
      using p_n, p_step, v_day, coalesce(r.split_side, '');
  end if;
end;
$$;

-- 2. Engine event keys (FR-001). Device events of `events` map to them; unknown keys are not engine events.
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
               'flow_ended', 'goal_reached', 'every_night', 'birthday', 'fixed_date', 'by_hand']
$$;

create or replace function public._engine_event_key(p_type text)
returns text
language sql
immutable
security definer
set search_path = ''
as $$
  select case
    when p_type = 'appointment_no_show' then 'no_show'
    when p_type = 'appointment_rescheduled' then 'appointment_moved'
    -- The device's diagnosis event stays for the timeline; the engine's comes from visit_items (research R18).
    when p_type = 'diagnosis_recorded' then null
    when p_type = any (public._engine_event_keys()) then p_type
    else null
  end
$$;

-- 3. Who listens: active rules by event, and active flows by goal and by "wait until something happens".
create or replace function public._engine_listeners_rebuild(p_org uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.engine_listeners where org_id = p_org;
  insert into public.engine_listeners (org_id, event_key, rules, flows)
  select p_org, k, sum(r)::int, sum(f)::int from (
    select r.event_key as k, 1 as r, 0 as f from public.rules r
     where r.org_id = p_org and r.state = 'active' and r.deleted_at is null
    union all
    select f.goal_event, 0, 1 from public.flows f
     where f.org_id = p_org and f.state = 'active' and f.deleted_at is null and f.goal_event is not null
    union all
    select s.wait_event, 0, 1 from public.flow_steps s
     where s.org_id = p_org and s.wait_event is not null and s.deleted_at is null
       and s.version_id in (select f.current_version_id from public.flows f
                             where f.org_id = p_org and f.state in ('active', 'paused') and f.deleted_at is null
                            union
                            select distinct r.version_id from public.flow_runs r
                             where r.org_id = p_org and r.status in ('active', 'waiting'))
  ) x
  group by k;
end;
$$;

create or replace function public._engine_listeners_changed()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public._engine_listeners_rebuild(coalesce(new.org_id, old.org_id));
  return null;
end;
$$;

drop trigger if exists rules_engine_listeners on public.rules;
create trigger rules_engine_listeners after insert or update of state, event_key, deleted_at or delete on public.rules
  for each row execute function public._engine_listeners_changed();
drop trigger if exists flows_engine_listeners on public.flows;
create trigger flows_engine_listeners after insert or update of state, goal_event, current_version_id, deleted_at or delete
  on public.flows for each row execute function public._engine_listeners_changed();

-- 4. The queue. A row is written only when someone listens (or for a delayed flow entry, key `_enter`). Nested
--    writes (a rule's action raising a new event) carry the depth and the rule of the event being processed.
create or replace function public.engine_enqueue(p_org uuid, p_contact uuid, p_key text, p_ref uuid, p_data jsonb,
                                                 p_occurred_at timestamptz default now(), p_depth int default null,
                                                 p_rule uuid default null)
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id bigint;
  v_depth int := coalesce(p_depth, nullif(current_setting('engine.depth', true), '')::int + 1, 0);
begin
  if p_org is null or p_key is null then
    return null;
  end if;
  if p_key <> '_enter' and not exists (select 1 from public.engine_listeners l
                                        where l.org_id = p_org and l.event_key = p_key) then
    return null;
  end if;
  insert into public.engine_queue (org_id, contact_id, event_key, event_ref, data, occurred_at, depth, caused_by_rule)
  values (p_org, p_contact, p_key, p_ref, coalesce(p_data, '{}'::jsonb), coalesce(p_occurred_at, now()), least(v_depth, 3),
          coalesce(p_rule, nullif(current_setting('engine.rule', true), '')::uuid))
  returning id into v_id;
  return v_id;
end;
$$;

create or replace function public._engine_events_trigger()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_key text := public._engine_event_key(new.event_type_key);
begin
  if v_key is not null and new.contact_id is not null then
    perform public.engine_enqueue(new.org_id, new.contact_id, v_key, new.id,
                                  coalesce(new.data, '{}'::jsonb) || jsonb_build_object('branch_id', new.branch_id),
                                  new.occurred_at);
  end if;
  return null;
end;
$$;
drop trigger if exists events_engine on public.events;
create trigger events_engine after insert on public.events for each row execute function public._engine_events_trigger();

-- Confirmations have no device event; bookings, moves, cancellations and no-shows come through `events`.
create or replace function public._engine_appointments_trigger()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.contact_id is not null
     and ((new.confirm_state = 'confirmed' and old.confirm_state is distinct from 'confirmed')
          or (new.status = 'confirmed' and old.status is distinct from 'confirmed')) then
    perform public.engine_enqueue(new.org_id, new.contact_id, 'appointment_confirmed', new.id,
                                  jsonb_build_object('appointment_id', new.id, 'branch_id', new.branch_id,
                                                     'doctor_id', new.doctor_id, 'item_id', new.item_id, 'date', new.date,
                                                     'starts', new.starts));
  end if;
  return null;
end;
$$;
drop trigger if exists appointments_engine on public.appointments;
create trigger appointments_engine after update of status, confirm_state on public.appointments
  for each row execute function public._engine_appointments_trigger();

create or replace function public._engine_contact_tags_trigger()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    perform public.engine_enqueue(new.org_id, new.contact_id, 'tag_added', new.id, jsonb_build_object('tag_id', new.tag_id));
  else
    perform public.engine_enqueue(old.org_id, old.contact_id, 'tag_removed', old.id, jsonb_build_object('tag_id', old.tag_id));
  end if;
  return null;
end;
$$;
drop trigger if exists contact_tags_engine on public.contact_tags;
create trigger contact_tags_engine after insert or delete on public.contact_tags
  for each row execute function public._engine_contact_tags_trigger();

-- 5. Conditions (FR-004): a tree {"all": [...]} / {"any": [...]} of leaves {"field", "op", "value"}.
--    Branch conditions read the run through p_ctx: {"run_id", "since", "item_id", "department_id"}.
create or replace function public._engine_condition_fields()
returns text[]
language sql
immutable
security definer
set search_path = ''
as $$
  select array['tags', 'lifecycle', 'department', 'source', 'first_ad', 'event_item', 'event_tag', 'visits', 'days_since_visit',
               'temperature', 'ai_grade', 'ai_score', 'wa_state', 'permission', 'in_flow', 'replied', 'button', 'read',
               'booked']
$$;

create or replace function public._engine_tree_ok(p_tree jsonb, p_depth int default 0)
returns boolean
language plpgsql
immutable
security definer
set search_path = ''
as $$
declare
  v_list jsonb;
  e jsonb;
begin
  if p_tree is null or jsonb_typeof(p_tree) <> 'object' or p_depth > 4 then
    return false;
  end if;
  if p_tree ? 'all' or p_tree ? 'any' then
    v_list := coalesce(p_tree -> 'all', p_tree -> 'any');
    if jsonb_typeof(v_list) <> 'array' or jsonb_array_length(v_list) > 20 then
      return false;
    end if;
    for e in select * from jsonb_array_elements(v_list) loop
      if not public._engine_tree_ok(e, p_depth + 1) then
        return false;
      end if;
    end loop;
    return true;
  end if;
  return (p_tree ->> 'field') = any (public._engine_condition_fields())
     and (p_tree ->> 'op') in ('in', 'not_in', 'is', 'is_not', 'gte', 'lte', 'eq', 'has_any', 'has_all', 'has_none')
     and p_tree ? 'value';
end;
$$;

create or replace function public.engine_condition(p_contact uuid, p_tree jsonb, p_ctx jsonb default '{}'::jsonb)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  c public.contacts;
  e jsonb;
  v_any boolean;
  v_field text := p_tree ->> 'field';
  v_op text := p_tree ->> 'op';
  v_val jsonb := p_tree -> 'value';
  v_list text[];
  v_num numeric;
  v_got numeric;
  v_text text;
  v_bool boolean;
  v_since timestamptz := coalesce(nullif(p_ctx ->> 'since', '')::timestamptz, now() - interval '30 days');
  v_run uuid := nullif(p_ctx ->> 'run_id', '')::uuid;
begin
  if p_tree is null or p_tree = '{}'::jsonb then
    return true;
  end if;
  if p_tree ? 'all' or p_tree ? 'any' then
    v_any := p_tree ? 'any';
    for e in select * from jsonb_array_elements(coalesce(p_tree -> 'all', p_tree -> 'any')) loop
      if public.engine_condition(p_contact, e, p_ctx) then
        if v_any then return true; end if;
      elsif not v_any then
        return false;
      end if;
    end loop;
    return not v_any or jsonb_array_length(coalesce(p_tree -> 'any', '[]'::jsonb)) = 0;
  end if;

  select * into c from public.contacts where id = p_contact;
  if c.id is null then
    return false;
  end if;
  if jsonb_typeof(v_val) = 'array' then
    select coalesce(array_agg(x), '{}'::text[]) into v_list from jsonb_array_elements_text(v_val) x;
  elsif jsonb_typeof(v_val) in ('string', 'number', 'boolean') then
    v_list := array[v_val #>> '{}'];
  else
    v_list := '{}'::text[];
  end if;

  if v_field = 'tags' then
    v_num := (select count(distinct t.tag_id) from public.contact_tags t
               where t.contact_id = p_contact and t.tag_id::text = any (v_list));
    return case v_op when 'has_any' then v_num > 0 when 'has_all' then v_num = cardinality(v_list)
                     when 'has_none' then v_num = 0 else false end;
  elsif v_field in ('lifecycle', 'source', 'temperature', 'department', 'event_item', 'event_tag', 'ai_grade', 'wa_state',
                    'permission') then
    v_text := case v_field
      when 'lifecycle' then c.lifecycle
      when 'source' then c.source
      when 'temperature' then c.temperature
      when 'department' then coalesce(p_ctx ->> 'department_id',
        (select v.department_id::text from public.visits v where v.contact_id = p_contact and v.deleted_at is null
          order by v.visited_at desc limit 1))
      when 'event_item' then p_ctx ->> 'item_id'
      when 'event_tag' then p_ctx ->> 'tag_id'
      when 'ai_grade' then (select cv.rating from public.conversations cv where cv.contact_id = p_contact
                              and cv.deleted_at is null order by cv.last_message_at desc nulls last limit 1)
      when 'wa_state' then (select i.wa_state from public.channel_identities i where i.contact_id = p_contact
                              and i.deleted_at is null order by (i.wa_state = 'confirmed') desc limit 1)
      when 'permission' then (select i.permission from public.channel_identities i where i.contact_id = p_contact
                                and i.deleted_at is null order by (i.permission = 'withdrawn') desc limit 1)
    end;
    if v_op in ('in', 'is', 'eq') then
      return v_text = any (v_list);
    elsif v_op in ('not_in', 'is_not') then
      return v_text is null or not (v_text = any (v_list));
    end if;
    return false;
  elsif v_field in ('visits', 'days_since_visit', 'ai_score') then
    v_num := nullif(v_list[1], '')::numeric;
    v_got := case v_field
      when 'visits' then (select count(*) from public.visits v where v.contact_id = p_contact and v.deleted_at is null)
      when 'days_since_visit' then (select extract(epoch from now() - max(v.visited_at)) / 86400 from public.visits v
                                     where v.contact_id = p_contact and v.deleted_at is null)
      when 'ai_score' then (select cv.ai_score from public.conversations cv where cv.contact_id = p_contact
                              and cv.deleted_at is null order by cv.last_message_at desc nulls last limit 1)
    end;
    if v_got is null or v_num is null then
      return false;
    end if;
    return case v_op when 'gte' then v_got >= v_num when 'lte' then v_got <= v_num when 'eq' then v_got = v_num else false end;
  end if;

  -- Facts that are true or false; the value says which one is wanted.
  v_bool := case v_field
    when 'first_ad' then exists (select 1 from public.ad_touches t where t.id = c.first_touch_id and t.ad_id is not null)
    when 'in_flow' then exists (select 1 from public.flow_runs r where r.contact_id = p_contact and not r.is_test
                                  and r.status in ('active', 'waiting') and (r.id is distinct from v_run)
                                  and (v_list[1] = 'any' or r.kind = v_list[1] or r.flow_id::text = v_list[1]))
    when 'replied' then exists (select 1 from public.messages m join public.conversations cv on cv.id = m.conversation_id
                                 where cv.contact_id = p_contact and m.direction = 'in' and m.occurred_at >= v_since)
    -- A button of this run's own message (its payload names the run), else any button since the last message.
    when 'button' then exists (select 1 from public.messages m join public.conversations cv on cv.id = m.conversation_id
                                where cv.contact_id = p_contact and m.direction = 'in' and m.reply_payload is not null
                                  and split_part(m.reply_payload, ':', 3) = any (v_list)
                                  and case when v_run is not null and m.reply_payload like 'run:%'
                                           then split_part(m.reply_payload, ':', 2) = v_run::text
                                           else m.occurred_at >= v_since end)
    when 'read' then exists (select 1 from public.messages m where m.run_id = v_run and m.read_at is not null)
    when 'booked' then exists (select 1 from public.appointments a where a.contact_id = p_contact
                                 and a.created_at > v_since and a.status <> 'cancelled' and a.deleted_at is null)
    else null
  end;
  if v_bool is null then
    return false;
  end if;
  if v_field = 'button' then
    return case when v_op in ('is_not', 'not_in') then not v_bool else v_bool end;
  end if;
  return case when v_op in ('is', 'eq', 'in') then v_bool = coalesce((v_list[1])::boolean, true)
              when v_op in ('is_not', 'not_in') then v_bool <> coalesce((v_list[1])::boolean, true)
              else false end;
end;
$$;

-- 6. Ending a run: queued sends are skipped, open tasks cancelled, the end event raised.
create or replace function public._engine_end_run(p_run uuid, p_status text, p_reason text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.flow_runs;
begin
  update public.flow_runs set status = p_status, end_reason = left(p_reason, 80), ended_at = now(), next_at = null,
         waiting_for = null, updated_at = now()
   where id = p_run and status in ('active', 'waiting')
  returning * into r;
  if r.id is null then
    return;
  end if;
  update public.flow_sends set state = 'skipped', reason = 'run_ended', updated_at = now()
   where run_id = p_run and state in ('queued', 'claimed');
  update public.flow_tasks set status = 'cancelled', updated_at = now()
   where run_id = p_run and status = 'open';
  perform public._engine_live_flows(r.contact_id);
  if not r.is_test then
    perform public.engine_enqueue(r.org_id, r.contact_id, case when p_status = 'goal' then 'goal_reached' else 'flow_ended' end,
                                  r.id, jsonb_build_object('flow_id', r.flow_id, 'status', p_status, 'reason', p_reason));
  end if;
end;
$$;

-- 7. Entering a flow (decision 3, R13b). Returns {result: entered | skipped | waiting, reason, run_id}.
--    Members may call it (automation.manage, or inbox.reply for "enter by hand"); the server calls it for rules,
--    backfills, "go to flow" steps and test runs.
create or replace function public.engine_enter(p_flow uuid, p_contact uuid, p_by text, p_ref uuid,
                                               p_subject jsonb default '{}'::jsonb, p_is_test boolean default false)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  f public.flows;
  c public.contacts;
  v_version uuid;
  v_first uuid;
  v_live public.flow_runs;
  v_run uuid := gen_random_uuid();
  v_identity uuid;
  v_member boolean := coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '') = 'authenticated';
  v_today int;
  v_skip text;
begin
  select * into f from public.flows where id = p_flow and deleted_at is null;
  select * into c from public.contacts where id = p_contact and org_id = f.org_id and deleted_at is null;
  if f.id is null or c.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if v_member then
    if p_is_test or p_by <> 'member' or public.my_member_id(f.org_id) is null
       or not (public.has_permission(f.org_id, 'automation.manage') or public.has_permission(f.org_id, 'inbox.reply')) then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
  end if;
  if p_by not in ('rule', 'member', 'preset_backfill', 'flow') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  if c.lifecycle = 'merged' then
    return jsonb_build_object('result', 'skipped', 'reason', 'merged');
  end if;
  if not p_is_test and f.state <> 'active' then
    return jsonb_build_object('result', 'skipped', 'reason', 'flow_not_active');
  end if;
  v_version := case when p_is_test then coalesce(nullif(p_subject ->> 'version_id', '')::uuid, f.draft_version_id,
                                                f.current_version_id)
                    else f.current_version_id end;
  select v.first_step_id into v_first from public.flow_versions v where v.id = v_version and v.flow_id = f.id;
  if v_first is null then
    return jsonb_build_object('result', 'skipped', 'reason', 'no_version');
  end if;

  if not p_is_test then
    if exists (select 1 from public.flow_runs r where r.flow_id = f.id and r.contact_id = c.id
               and r.status in ('active', 'waiting')) then
      return jsonb_build_object('result', 'skipped', 'reason', 'already_inside');
    end if;
    if f.reentry <> 'always' and exists (
        select 1 from public.flow_runs r where r.flow_id = f.id and r.contact_id = c.id and not r.is_test
           and coalesce(r.end_reason, '') not in ('care_first', 'lower_priority')
           and (f.reentry = 'never' or r.entered_at > now() - make_interval(days => f.reentry_days))) then
      return jsonb_build_object('result', 'skipped', 'reason', 'reentry');
    end if;
    -- The daily entry limit: the rest enter on the next clinic day (spill-over, in arrival order).
    select count(*) into v_today from public.flow_runs r
     where r.flow_id = f.id and not r.is_test and coalesce(r.end_reason, '') not in ('care_first', 'lower_priority')
       and (r.entered_at at time zone public._engine_tz(f.org_id))::date = public._engine_day(f.org_id);
    if v_today >= f.daily_entry_cap then
      insert into public.engine_queue (org_id, contact_id, event_key, event_ref, data, not_before, depth)
      values (f.org_id, c.id, '_enter', p_ref,
              jsonb_build_object('flow_id', f.id, 'by', p_by, 'subject', coalesce(p_subject, '{}'::jsonb)),
              public._engine_next_local(f.org_id, 0, now() + interval '1 minute'), 0);
      return jsonb_build_object('result', 'waiting', 'reason', 'daily_cap');
    end if;
    -- Care before sales; one live run per kind; the higher priority replaces; a tie keeps the earlier run.
    if f.kind = 'sales' and exists (select 1 from public.flow_runs r where r.contact_id = c.id and r.kind = 'care'
                                    and r.status in ('active', 'waiting') and not r.is_test) then
      v_skip := 'care_first';
    else
      select * into v_live from public.flow_runs r
       where r.org_id = f.org_id and r.contact_id = c.id and r.kind = f.kind and r.status in ('active', 'waiting')
         and not r.is_test
       for update;
      if v_live.id is not null then
        if f.priority > v_live.priority then
          perform public._engine_end_run(v_live.id, 'replaced', 'replaced_by:' || f.key);
        else
          v_skip := 'lower_priority';
        end if;
      end if;
    end if;
  end if;

  select i.id into v_identity from public.channel_identities i
   where i.org_id = f.org_id and i.contact_id = c.id and i.channel = 'whatsapp' and i.deleted_at is null
   order by (i.wa_state = 'none'), i.last_inbound_at desc nulls last, i.created_at limit 1;

  -- A skipped entry is kept as an ended run with its reason (shown on the profile and the flow screen).
  insert into public.flow_runs (id, org_id, flow_id, version_id, contact_id, identity_id, status, kind, priority,
                                current_step_id, next_at, subject_kind, subject_id, subject_at, is_test, entered_by,
                                entered_by_ref, ended_at, end_reason)
  values (v_run, f.org_id, f.id, v_version, c.id, v_identity,
          case when v_skip is null then 'active' else 'ended' end, f.kind, f.priority,
          v_first, case when v_skip is null then now() end,
          nullif(p_subject ->> 'kind', ''), nullif(p_subject ->> 'id', '')::uuid, nullif(p_subject ->> 'at', '')::timestamptz,
          p_is_test, p_by, p_ref, case when v_skip is not null then now() end, v_skip);
  if v_skip is not null then
    perform public._engine_stat(v_run, v_first, 'skipped', 1, v_skip);
    return jsonb_build_object('result', 'skipped', 'reason', v_skip, 'run_id', v_run);
  end if;
  if not p_is_test then
    perform public._engine_live_flows(c.id);
    perform public.engine_enqueue(f.org_id, c.id, 'flow_entered', v_run, jsonb_build_object('flow_id', f.id));
  end if;
  return jsonb_build_object('result', 'entered', 'run_id', v_run);
end;
$$;

-- 8. Sending guards (research R13), used when a send is queued and again when it leaves.
--    Returns {result: ok | wait | skip | expire | fallback, reason, until, category, cost, template_id, session}.
create or replace function public.engine_send_check(p_send uuid, p_phase text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.flow_sends;
  r public.flow_runs;
  f public.flows;
  st public.flow_steps;
  c public.contacts;
  i public.channel_identities;
  cv public.conversations;
  ms public.messaging_settings;
  t public.message_templates;
  v_session boolean := false;
  v_category text;
  v_cost int := 0;
  v_address text;
  v_local int;
  v_quiet boolean;
  v_week int;
  v_week_mkt int;
  v_spent bigint;
  v_tz text;
begin
  if p_phase not in ('queue', 'send') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  select * into s from public.flow_sends where id = p_send;
  if s.id is null or s.state not in ('queued', 'claimed') then
    return jsonb_build_object('result', 'skip', 'reason', 'not_queued');
  end if;
  select * into r from public.flow_runs where id = s.run_id;
  select * into f from public.flows where id = r.flow_id;
  select * into st from public.flow_steps where id = s.step_id;
  select * into c from public.contacts where id = s.contact_id;
  ms := public._engine_settings(s.org_id);
  v_tz := public._engine_tz(s.org_id);

  if r.status not in ('active', 'waiting') then
    return jsonb_build_object('result', 'skip', 'reason', 'stopped');
  end if;
  -- Lateness always wins: never more than 24 hours after the first due time, never after "not after".
  if now() > s.first_due_at + interval '24 hours' then
    return jsonb_build_object('result', 'expire', 'reason', 'expired_24h');
  end if;
  if s.not_after is not null and now() > s.not_after then
    return jsonb_build_object('result', 'expire', 'reason', 'not_after');
  end if;
  -- "Do not message", "stop" and "not interested" (FR-026), also for test runs (the real person is never touched).
  if c.do_not_message then
    return jsonb_build_object('result', 'skip', 'reason', 'do_not_message');
  end if;
  if exists (select 1 from public.channel_identities x where x.contact_id = c.id and x.deleted_at is null
             and x.permission = 'withdrawn') then
    return jsonb_build_object('result', 'skip', 'reason', 'stopped');
  end if;
  -- Emergency stops: the clinic's, the flow's, the platform's (016's switch "engine").
  if ms.engine_paused or f.state <> 'active' and not r.is_test or not public._engine_switch_on(s.org_id, 'engine') then
    return jsonb_build_object('result', 'wait', 'reason', 'paused', 'until', now() + interval '10 minutes');
  end if;

  if s.method in ('sms', 'email') then
    return jsonb_build_object('result', 'fallback', 'reason', 'not_ready');
  end if;
  if s.method = 'call_task' then
    return jsonb_build_object('result', 'ok', 'reason', null);
  end if;

  -- The address: a test run goes only to the clinic's test numbers (decision 5, R16).
  if r.is_test then
    v_address := (public._engine_test_numbers(s.org_id))[1];
    if v_address is null then
      return jsonb_build_object('result', 'skip', 'reason', 'test_only');
    end if;
    select * into i from public.channel_identities x
     where x.org_id = s.org_id and x.channel = 'whatsapp' and x.address = v_address and x.deleted_at is null;
  else
    select * into i from public.channel_identities where id = coalesce(s.identity_id, r.identity_id);
    v_address := coalesce(i.address, c.phone_e164);
    if i.id is null then
      select * into i from public.channel_identities x
       where x.org_id = s.org_id and x.channel = 'whatsapp' and x.address = c.phone_e164 and x.deleted_at is null;
    end if;
  end if;
  if v_address is null then
    return jsonb_build_object('result', 'fallback', 'reason', 'no_phone');
  end if;
  if i.wa_state = 'none' and not r.is_test then
    return jsonb_build_object('result', 'fallback', 'reason', 'no_whatsapp');
  end if;
  if s.method = 'wa_manual' then
    return jsonb_build_object('result', 'ok', 'reason', null, 'address', v_address, 'identity_id', i.id);
  end if;

  -- wa_auto: a connected number, and an approved template (or a conversation message while the window is open).
  if not exists (select 1 from public.channel_connections x where x.org_id = s.org_id and x.channel = 'whatsapp'
                 and x.status = 'connected' and x.deleted_at is null) then
    return jsonb_build_object('result', 'fallback', 'reason', 'not_ready');
  end if;
  select * into cv from public.conversations x where x.identity_id = i.id and x.deleted_at is null;
  if st.session_template_id is not null and cv.window_ends_at is not null and cv.window_ends_at > now() + interval '1 minute'
     and exists (select 1 from public.message_templates x where x.id = st.session_template_id and x.kind = 'session'
                 and x.deleted_at is null and x.status <> 'archived') then
    v_session := true;
    v_category := 'service';
    select * into t from public.message_templates where id = st.session_template_id;
  else
    t := public._engine_sendable_template(coalesce(s.template_id, st.template_id));
    if t.id is null then
      return jsonb_build_object('result', 'fallback', 'reason', 'not_ready');
    end if;
    v_category := case when t.kind = 'session' then 'service' else t.category end;
    if t.kind = 'session' and (cv.window_ends_at is null or cv.window_ends_at <= now()) then
      return jsonb_build_object('result', 'fallback', 'reason', 'window_closed');
    end if;
  end if;
  -- Meta's marketing opt-out (131050) and per-person marketing limit (131049) block marketing only.
  if v_category = 'marketing' and not r.is_test then
    if i.permission_source = 'meta_opt_out' then
      return jsonb_build_object('result', 'fallback', 'reason', 'meta_opt_out');
    end if;
    if i.marketing_held_until is not null and i.marketing_held_until > now() then
      return jsonb_build_object('result', 'fallback', 'reason', 'marketing_limit');
    end if;
  end if;
  v_cost := case when r.is_test then 0 else public._engine_cost(s.org_id, v_address, v_category, cv.id) end;

  if not r.is_test then
    -- A sales run waits while the person is in a care flow (decision 3).
    if r.kind = 'sales' and exists (select 1 from public.flow_runs x where x.contact_id = c.id and x.kind = 'care'
                                     and x.status in ('active', 'waiting') and not x.is_test) then
      return jsonb_build_object('result', 'wait', 'reason', 'care_first', 'until', now() + interval '1 hour');
    end if;
    -- Quiet hours (decision 1), clinic time.
    v_local := extract(hour from now() at time zone v_tz)::int * 60 + extract(minute from now() at time zone v_tz)::int;
    v_quiet := case when ms.quiet_from = ms.quiet_to then false
                    when ms.quiet_from > ms.quiet_to then v_local >= ms.quiet_from or v_local < ms.quiet_to
                    else v_local >= ms.quiet_from and v_local < ms.quiet_to end;
    if v_quiet then
      return jsonb_build_object('result', 'wait', 'reason', 'quiet_hours',
                                'until', public._engine_next_local(s.org_id, ms.quiet_to));
    end if;
    -- Weekly limits per number: all automatic messages, and marketing ones (decision 1).
    select count(*), count(*) filter (where m.pricing_category = 'marketing') into v_week, v_week_mkt
      from public.messages m join public.conversations x on x.id = m.conversation_id
     where x.identity_id = i.id and m.run_id is not null and m.direction = 'out'
       and m.state not in ('queued', 'failed') and m.occurred_at > now() - interval '7 days';
    if v_week >= ms.weekly_cap or (v_category = 'marketing' and v_week_mkt >= ms.weekly_marketing_cap) then
      return jsonb_build_object('result', 'wait', 'reason', 'weekly_cap', 'until', now() + interval '6 hours');
    end if;
    -- The daily spending cap (decision 2): paid sends wait for the next clinic day; free sends go.
    if v_cost > 0 then
      select coalesce(sum(d.estimated_usd_micro - d.confirmed_est_usd_micro + d.confirmed_usd_micro), 0) into v_spent
        from public.spend_days d where d.org_id = s.org_id and d.day = public._engine_day(s.org_id);
      if v_spent + v_cost > ms.daily_spend_cap_usd_micro then
        if p_phase = 'send' then
          insert into public.spend_days (org_id, day, held_sends) values (s.org_id, public._engine_day(s.org_id), 1)
          on conflict (org_id, day) do update set held_sends = public.spend_days.held_sends + 1, updated_at = now();
        end if;
        return jsonb_build_object('result', 'wait', 'reason', 'spend_cap',
                                  'until', public._engine_next_local(s.org_id, 0, now() + interval '1 minute'));
      end if;
    end if;
  end if;
  return jsonb_build_object('result', 'ok', 'reason', null, 'category', v_category, 'cost', v_cost,
                            'template_id', t.id, 'session', v_session, 'address', v_address, 'identity_id', i.id);
end;
$$;

-- The template a step can send now: the one named if approved, else the latest approved earlier version of the same
-- key (an edited template keeps sending v<n> until v<n+1> is approved, research R2).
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
   where x.org_id = t.org_id and x.key = t.key and x.version < t.version and x.status = 'approved'
     and x.deleted_at is null
   order by x.version desc limit 1;
  return v;
end;
$$;

-- 9. Sending.
-- The person's WhatsApp identity and conversation (made when missing, like 016's record_manual_message).
create or replace function public._engine_conversation(p_org uuid, p_contact uuid, p_address text)
returns public.conversations
language plpgsql
security definer
set search_path = ''
as $$
declare
  i public.channel_identities;
  cv public.conversations;
begin
  select * into i from public.channel_identities
   where org_id = p_org and channel = 'whatsapp' and address = p_address and deleted_at is null;
  if i.id is null then
    insert into public.channel_identities (id, org_id, channel, address, contact_id)
    values (gen_random_uuid(), p_org, 'whatsapp', p_address, p_contact) returning * into i;
  end if;
  select * into cv from public.conversations where identity_id = i.id and deleted_at is null;
  if cv.id is null then
    insert into public.conversations (id, org_id, identity_id, contact_id, connection_id)
    values (gen_random_uuid(), p_org, i.id, coalesce(i.contact_id, p_contact),
            (select x.id from public.channel_connections x where x.org_id = p_org and x.channel = 'whatsapp'
                and x.deleted_at is null limit 1))
    returning * into cv;
  end if;
  return cv;
end;
$$;

-- The next attempt of a send (method, then fallback1, then fallback2), or null when none is left.
create or replace function public._engine_fallback(p_send uuid, p_reason text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.flow_sends;
  st public.flow_steps;
  v_method text;
  v_new uuid;
begin
  select * into s from public.flow_sends where id = p_send;
  select * into st from public.flow_steps where id = s.step_id;
  update public.flow_sends set state = 'fell_back', reason = left(p_reason, 60), updated_at = now() where id = p_send;
  if s.attempt >= 3 then
    return null;
  end if;
  v_method := case s.attempt when 1 then st.fallback1 when 2 then st.fallback2 end;
  if v_method is null then
    return null;
  end if;
  insert into public.flow_sends (org_id, run_id, step_id, contact_id, identity_id, is_test, method, attempt, template_id,
                                 due_at, first_due_at, not_after)
  values (s.org_id, s.run_id, s.step_id, s.contact_id, s.identity_id, s.is_test, v_method, s.attempt + 1, s.template_id,
          now(), s.first_due_at, s.not_after)
  on conflict (run_id, step_id, attempt) do nothing
  returning id into v_new;
  return v_new;
end;
$$;

-- A send reached its end: the run moves on from its message step (unless it is waiting on something else).
create or replace function public._engine_send_done(p_send uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.flow_sends;
begin
  select * into s from public.flow_sends where id = p_send;
  update public.flow_runs x set status = 'active', waiting_for = null, next_at = now(), updated_at = now(),
         current_step_id = (select st.next_step_id from public.flow_steps st where st.id = s.step_id)
   where x.id = s.run_id and x.status = 'waiting'
     and x.waiting_for in ('send:' || s.id, 'task:' || coalesce(s.task_id::text, '-'));
end;
$$;

-- Apply the guards to one send and route it: wait (move due_at), skip, expire, fall back, or go on by its method.
-- wa_auto sends stay queued for flow-send; manual sends become a "Send by hand" line; call tasks a Do now line.
create or replace function public._engine_dispatch(p_send uuid, p_phase text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.flow_sends;
  r public.flow_runs;
  st public.flow_steps;
  k jsonb;
  v_next uuid;
  v_msg uuid;
  v_task uuid;
  cv public.conversations;
  t public.message_templates;
  v_hops int := 0;
begin
  loop
    v_hops := v_hops + 1;
    select * into s from public.flow_sends where id = p_send;
    select * into r from public.flow_runs where id = s.run_id;
    select * into st from public.flow_steps where id = s.step_id;
    k := public.engine_send_check(p_send, p_phase);
    case k ->> 'result'
      when 'wait' then
        update public.flow_sends set state = 'queued', claimed_at = null,
               due_at = greatest(coalesce((k ->> 'until')::timestamptz, now() + interval '10 minutes'), now()),
               reason = k ->> 'reason', updated_at = now()
         where id = p_send;
        return 'wait';
      when 'skip', 'expire' then
        update public.flow_sends set state = case when k ->> 'result' = 'skip' then 'skipped' else 'expired' end,
               reason = k ->> 'reason', updated_at = now()
         where id = p_send;
        perform public._engine_stat(s.run_id, s.step_id, case when k ->> 'result' = 'skip' then 'skipped' else 'expired' end,
                                    1, k ->> 'reason');
        perform public._engine_send_done(p_send);
        return k ->> 'result';
      when 'fallback' then
        v_next := public._engine_fallback(p_send, k ->> 'reason');
        if v_next is null or v_hops > 3 then
          -- No method left: the send ends with its reason ("needs review" on the flow screen), the run goes on.
          update public.flow_sends set state = 'failed', reason = k ->> 'reason', updated_at = now()
           where id = coalesce(v_next, p_send);
          perform public._engine_stat(s.run_id, s.step_id, 'skipped', 1, k ->> 'reason');
          perform public._engine_send_done(coalesce(v_next, p_send));
          return 'failed';
        end if;
        update public.flow_runs set waiting_for = 'send:' || v_next, updated_at = now()
         where id = s.run_id and waiting_for = 'send:' || p_send;
        p_send := v_next;
        continue;
      else
        null;
    end case;
    -- ok
    if s.method = 'wa_auto' then
      update public.flow_sends set category = k ->> 'category', estimated_usd_micro = coalesce((k ->> 'cost')::int, 0),
             identity_id = coalesce(nullif(k ->> 'identity_id', '')::uuid, identity_id),
             template_id = coalesce(nullif(k ->> 'template_id', '')::uuid, template_id), reason = null, updated_at = now()
       where id = p_send;
      return 'queued';
    elsif s.method = 'wa_manual' then
      if r.is_test then
        update public.flow_runs set test_log = test_log || jsonb_build_array(jsonb_build_object(
                 'at', now(), 'step_id', s.step_id, 'would', 'manual_message')) where id = r.id;
        update public.flow_sends set state = 'done', reason = 'test', updated_at = now() where id = p_send;
        perform public._engine_send_done(p_send);
        return 'done';
      end if;
      -- 016's manual send: a "Send by hand" line (state manual_pending); its outcome moves the run on.
      cv := public._engine_conversation(s.org_id, s.contact_id, k ->> 'address');
      t := public._engine_sendable_template(coalesce(s.template_id, st.template_id));
      v_msg := gen_random_uuid();
      insert into public.messages (id, org_id, conversation_id, direction, kind, body, sent_via, state, occurred_at,
                                   template_id, run_id, send_id)
      values (v_msg, s.org_id, cv.id, 'out', 'text', left(coalesce(public._engine_text(p_send, t.id), t.body, ''), 4096),
              'manual', 'manual_pending', now(), t.id, s.run_id, s.id);
      update public.flow_sends set state = 'manual_pending', message_id = v_msg, reason = null, updated_at = now()
       where id = p_send;
      return 'manual_pending';
    else
      if r.is_test then
        update public.flow_runs set test_log = test_log || jsonb_build_array(jsonb_build_object(
                 'at', now(), 'step_id', s.step_id, 'would', 'call_task')) where id = r.id;
        update public.flow_sends set state = 'done', reason = 'test', updated_at = now() where id = p_send;
        perform public._engine_send_done(p_send);
        return 'done';
      end if;
      v_task := gen_random_uuid();
      insert into public.flow_tasks (id, org_id, run_id, send_id, contact_id, kind, title_en, title_ar, role_id, due_at)
      values (v_task, s.org_id, s.run_id, s.id, s.contact_id, 'call', st.task_title_en, st.task_title_ar, st.task_role_id, now());
      update public.flow_sends set state = 'task_open', task_id = v_task, reason = null, updated_at = now() where id = p_send;
      update public.flow_runs set waiting_for = 'task:' || v_task, updated_at = now()
       where id = s.run_id and waiting_for = 'send:' || p_send;
      return 'task_open';
    end if;
  end loop;
end;
$$;

-- The values of a send's variables (FR-017), from the real person (test runs too, R16) and the run's subject.
create or replace function public._engine_values(p_send uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  s public.flow_sends;
  r public.flow_runs;
  c public.contacts;
  a public.appointments;
  o public.organizations;
  v_lang text;
  v_branch uuid;
  v_doctor uuid;
  v_item uuid;
begin
  select * into s from public.flow_sends where id = p_send;
  select * into r from public.flow_runs where id = s.run_id;
  select * into c from public.contacts where id = s.contact_id;
  select * into o from public.organizations where id = s.org_id;
  v_lang := case when coalesce(o.locale, 'ar') like 'en%' then 'en' else 'ar' end;
  if r.subject_kind = 'appointment' then
    select * into a from public.appointments where id = r.subject_id;
    v_branch := a.branch_id; v_doctor := a.doctor_id; v_item := a.item_id;
  elsif r.subject_kind = 'visit' then
    select v.branch_id, v.doctor_id into v_branch, v_doctor from public.visits v where v.id = r.subject_id;
  elsif r.subject_kind in ('visit_item', 'item') then
    v_item := case when r.subject_kind = 'item' then r.subject_id
                   else (select vi.item_id from public.visit_items vi where vi.id = r.subject_id) end;
    select v.branch_id, v.doctor_id into v_branch, v_doctor from public.visits v
     where v.id = (select vi.visit_id from public.visit_items vi where vi.id = r.subject_id);
  end if;
  v_branch := coalesce(v_branch, c.first_branch_id);
  return jsonb_strip_nulls(jsonb_build_object(
    'patient_name', nullif(btrim(c.full_name), ''),
    'first_name', nullif(split_part(btrim(c.full_name), ' ', 1), ''),
    'clinic_name', o.name,
    'clinic_phone', (select b.phone from public.branches b where b.org_id = s.org_id and b.phone is not null
                      order by (b.id = v_branch) desc limit 1),
    'branch_name', (select b.name from public.branches b where b.id = v_branch),
    'doctor_name', (select d.name from public.doctors d where d.id = v_doctor),
    'appointment_date', case when a.id is not null then to_char(a.date, 'DD/MM/YYYY') end,
    'appointment_time', a.starts,
    'service_name', (select coalesce(i.name_i18n ->> v_lang, i.name) from public.catalog_items i where i.id = v_item),
    'booking_code', case when a.booking_no is not null then a.booking_no::text end));
end;
$$;

-- One template's text with its values (for a manual send and for the message row's preview).
create or replace function public._engine_text(p_send uuid, p_template uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  t public.message_templates;
  v jsonb := public._engine_values(p_send);
  v_out text;
  m text;
begin
  select * into t from public.message_templates where id = p_template;
  if t.id is null then
    return null;
  end if;
  v_out := concat_ws(E'\n', nullif(t.header_text, ''), t.body, nullif(t.footer, ''));
  for m in select distinct (regexp_matches(v_out, '\{\{([a-z_]+)\}\}', 'g'))[1] loop
    v_out := replace(v_out, '{{' || m || '}}', coalesce(v ->> m, t.variable_fallbacks ->> m, ''));
  end loop;
  return v_out;
end;
$$;

-- For flow-send: what to send to Meta. Named parameters (research R1, R4); quick replies carry run:<run>:<choice>.
create or replace function public.engine_render(p_send uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.flow_sends;
  st public.flow_steps;
  t public.message_templates;
  k jsonb;
  v jsonb;
  v_params jsonb := '[]'::jsonb;
  v_header jsonb := '[]'::jsonb;
  v_buttons jsonb := '[]'::jsonb;
  m text;
  b jsonb;
  n int := 0;
begin
  select * into s from public.flow_sends where id = p_send;
  select * into st from public.flow_steps where id = s.step_id;
  k := public.engine_send_check(p_send, 'send');
  if k ->> 'result' <> 'ok' then
    return jsonb_build_object('ok', false, 'check', k);
  end if;
  select * into t from public.message_templates where id = (k ->> 'template_id')::uuid;
  v := public._engine_values(p_send);
  for m in select distinct (regexp_matches(coalesce(t.body, ''), '\{\{([a-z_]+)\}\}', 'g'))[1] loop
    v_params := v_params || jsonb_build_array(jsonb_build_object('name', m,
                  'value', coalesce(v ->> m, t.variable_fallbacks ->> m, '-')));
  end loop;
  for m in select distinct (regexp_matches(coalesce(t.header_text, ''), '\{\{([a-z_]+)\}\}', 'g'))[1] loop
    v_header := v_header || jsonb_build_array(jsonb_build_object('name', m,
                  'value', coalesce(v ->> m, t.variable_fallbacks ->> m, '-')));
  end loop;
  for b in select * from jsonb_array_elements(t.buttons) loop
    if b ->> 'type' = 'quick_reply' then
      v_buttons := v_buttons || jsonb_build_array(jsonb_build_object('index', n,
                     'id', 'run:' || s.run_id || ':' || coalesce(b ->> 'key', n::text),
                     'title', left(coalesce(b ->> 'text', ''), 20)));
    end if;
    n := n + 1;
  end loop;
  update public.flow_sends set variables = v, updated_at = now() where id = p_send;
  return jsonb_build_object(
    'ok', true, 'send_id', s.id, 'org_id', s.org_id, 'to', regexp_replace(k ->> 'address', '\D', '', 'g'),
    'connection_id', (select x.id from public.channel_connections x where x.org_id = s.org_id and x.channel = 'whatsapp'
                       and x.deleted_at is null limit 1),
    'type', case when t.kind = 'template' then 'template' when jsonb_array_length(v_buttons) > 0 then 'interactive' else 'text' end,
    'template', case when t.kind = 'template' then jsonb_build_object('name', t.key || '_v' || t.version,
                     'language', t.language, 'body', v_params, 'header', v_header) end,
    'text', public._engine_text(p_send, t.id),
    'buttons', v_buttons,
    'category', k ->> 'category', 'cost', (k ->> 'cost')::int);
end;
$$;

-- For flow-send: due automatic sends, oldest first, claimed for 3 minutes.
create or replace function public.engine_claim_sends(p_org uuid default null, p_limit int default 200)
returns setof public.flow_sends
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.flow_sends set state = 'queued', claimed_at = null, updated_at = now()
   where state = 'claimed' and claimed_at < now() - interval '3 minutes' and (p_org is null or org_id = p_org);
  return query
  update public.flow_sends s set state = 'claimed', claimed_at = now(), updated_at = now()
   where s.id in (select x.id from public.flow_sends x
                   where x.state = 'queued' and x.method = 'wa_auto' and x.due_at <= now()
                     and (p_org is null or x.org_id = p_org)
                   order by x.due_at
                   for update skip locked
                   limit least(greatest(coalesce(p_limit, 200), 1), 500))
  returning s.*;
end;
$$;

-- Decision 2: add (estimate) or correct (Meta's price in a status notice) one paid message on the clinic's day;
-- one platform_audit row at 80% and one at 100% of the cap per clinic day; the owner's line in messaging_settings.
create or replace function public.spend_add(p_org uuid, p_message uuid, p_usd_micro int, p_confirmed boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  msg public.messages;
  d public.spend_days;
  v_day date := public._engine_day(p_org);
  v_cap bigint := (public._engine_settings(p_org)).daily_spend_cap_usd_micro;
  v_total bigint;
begin
  select * into msg from public.messages where id = p_message and org_id = p_org;
  if msg.id is null then
    return;
  end if;
  v_day := (msg.occurred_at at time zone public._engine_tz(p_org))::date;
  insert into public.spend_days (org_id, day) values (p_org, v_day) on conflict (org_id, day) do nothing;
  if not p_confirmed then
    if msg.cost_usd_micro is not null then
      return;
    end if;
    update public.messages set cost_usd_micro = greatest(coalesce(p_usd_micro, 0), 0), cost_confirmed = false,
           updated_at = now() where id = p_message;
    update public.spend_days set estimated_usd_micro = estimated_usd_micro + greatest(coalesce(p_usd_micro, 0), 0),
           paid_sends = paid_sends + case when coalesce(p_usd_micro, 0) > 0 then 1 else 0 end,
           free_sends = free_sends + case when coalesce(p_usd_micro, 0) > 0 then 0 else 1 end, updated_at = now()
     where org_id = p_org and day = v_day;
  else
    if msg.cost_confirmed then
      update public.spend_days set confirmed_usd_micro = confirmed_usd_micro - coalesce(msg.cost_usd_micro, 0)
                                                          + greatest(coalesce(p_usd_micro, 0), 0), updated_at = now()
       where org_id = p_org and day = v_day;
    else
      update public.spend_days set confirmed_usd_micro = confirmed_usd_micro + greatest(coalesce(p_usd_micro, 0), 0),
             confirmed_est_usd_micro = confirmed_est_usd_micro + coalesce(msg.cost_usd_micro, 0), updated_at = now()
       where org_id = p_org and day = v_day;
    end if;
    update public.messages set cost_usd_micro = greatest(coalesce(p_usd_micro, 0), 0), cost_confirmed = true,
           updated_at = now() where id = p_message;
  end if;
  select * into d from public.spend_days where org_id = p_org and day = v_day;
  v_total := d.estimated_usd_micro - d.confirmed_est_usd_micro + d.confirmed_usd_micro;
  if v_cap > 0 and v_total * 100 >= v_cap * 80 and d.alert80_at is null then
    update public.spend_days set alert80_at = now() where org_id = p_org and day = v_day;
    insert into public.platform_audit (admin_id, action, org_id, detail)
    values (null, 'spend_80', p_org, jsonb_build_object('day', v_day, 'spent_usd_micro', v_total, 'cap_usd_micro', v_cap));
  end if;
  if v_cap > 0 and v_total >= v_cap and d.alert100_at is null then
    update public.spend_days set alert100_at = now() where org_id = p_org and day = v_day;
    insert into public.platform_audit (admin_id, action, org_id, detail)
    values (null, 'spend_100', p_org, jsonb_build_object('day', v_day, 'spent_usd_micro', v_total, 'cap_usd_micro', v_cap));
  end if;
  update public.messaging_settings ms set
    spend_day = public._engine_day(p_org),
    spend_today_usd_micro = coalesce((select x.estimated_usd_micro - x.confirmed_est_usd_micro + x.confirmed_usd_micro
                                        from public.spend_days x where x.org_id = p_org and x.day = public._engine_day(p_org)), 0),
    spend_month_usd_micro = coalesce((select sum(x.estimated_usd_micro - x.confirmed_est_usd_micro + x.confirmed_usd_micro)
                                        from public.spend_days x where x.org_id = p_org
                                         and x.day >= date_trunc('month', public._engine_day(p_org))::date), 0),
    updated_at = now()
   where ms.org_id = p_org;
end;
$$;

-- For flow-send: the result of one Meta call. Success writes the message row, the conversation and the stats in one
-- transaction (so a status notice that arrives next finds the row); an error applies research R7.
create or replace function public.engine_send_result(p_send uuid, p_provider text, p_error text, p_pricing jsonb default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  s public.flow_sends;
  r public.flow_runs;
  t public.message_templates;
  cv public.conversations;
  i public.channel_identities;
  v_msg uuid := gen_random_uuid();
  v_address text;
  v_text text;
  v_code int := nullif(regexp_replace(coalesce(p_error, ''), '\D', '', 'g'), '')::int;
  v_next uuid;
begin
  select * into s from public.flow_sends where id = p_send;
  if s.id is null or s.state not in ('claimed', 'queued') then
    return jsonb_build_object('result', 'ignored');
  end if;
  select * into r from public.flow_runs where id = s.run_id;
  if p_provider is not null then
    select * into t from public.message_templates where id = s.template_id;
    v_address := case when s.is_test then (public._engine_test_numbers(s.org_id))[1]
                      else coalesce((select x.address from public.channel_identities x where x.id = s.identity_id),
                                    (select c.phone_e164 from public.contacts c where c.id = s.contact_id)) end;
    cv := public._engine_conversation(s.org_id, s.contact_id, v_address);
    v_text := left(coalesce(public._engine_text(p_send, t.id), ''), 4096);
    insert into public.messages (id, org_id, conversation_id, direction, kind, body, provider_id, sent_via, state, sent_at,
                                 occurred_at, template_id, run_id, send_id, pricing_category, billable)
    values (v_msg, s.org_id, cv.id, 'out',
            case when t.kind = 'template' then 'template' when jsonb_array_length(t.buttons) > 0 then 'interactive' else 'text' end,
            v_text, p_provider, 'api', 'sent', now(), now(), t.id, s.run_id, s.id, s.category,
            nullif(p_pricing ->> 'billable', '')::boolean)
    on conflict do nothing;
    update public.flow_sends set state = 'sent', message_id = v_msg, reason = null, updated_at = now() where id = p_send;
    update public.conversations set last_message_at = now(), last_message_preview = left(v_text, 120),
           last_direction = 'out', waiting_since = null, message_count = message_count + 1, is_recent = true,
           new_since_rating = new_since_rating + 1,
           rating = case when rating_source = 'automatic' then null else rating end,
           rating_source = case when rating_source = 'automatic' then null else rating_source end,
           updated_at = now()
     where id = cv.id;
    update public.channel_identities set sent_90 = sent_90 + 1 where id = cv.identity_id;
    update public.channel_connections set status = 'connected', broken_reason = null, updated_at = now()
     where org_id = s.org_id and channel = 'whatsapp' and deleted_at is null and status <> 'connected';
    if s.category = 'service' and coalesce(s.estimated_usd_micro, 0) = 0 then
      update public.channel_connections set free_service_used = free_service_used + 1
       where org_id = s.org_id and channel = 'whatsapp' and deleted_at is null;
    end if;
    if not s.is_test then
      perform public.spend_add(s.org_id, v_msg, s.estimated_usd_micro, false);
      perform public._engine_stat(s.run_id, s.step_id, 'sent');
      perform public._engine_stat(s.run_id, s.step_id, case when s.estimated_usd_micro > 0 then 'cost_usd_micro' else 'free_count' end,
                                  greatest(s.estimated_usd_micro, 1));
      perform public.set_temperature(cv.contact_id);
    end if;
    perform public._engine_send_done(p_send);
    return jsonb_build_object('result', 'sent', 'message_id', v_msg);
  end if;

  -- Errors (research R7).
  if v_code in (130429, 131056) and s.retries < 5 then
    update public.flow_sends set state = 'queued', claimed_at = null, retries = retries + 1, reason = 'rate_limit',
           due_at = now() + make_interval(mins => 2 * (retries + 1)), updated_at = now()
     where id = p_send;
    return jsonb_build_object('result', 'retry');
  end if;
  select * into i from public.channel_identities where id = s.identity_id;
  if v_code = 131049 then
    update public.channel_identities set marketing_held_until = now() + interval '24 hours', updated_at = now()
     where id = s.identity_id;
  elsif v_code = 131050 then
    update public.channel_identities set permission_source = 'meta_opt_out', permission_at = now(), updated_at = now()
     where id = s.identity_id;
  elsif v_code = 131026 then
    update public.channel_identities set undeliverable_count = undeliverable_count + 1,
           wa_state = case when undeliverable_count + 1 >= 2 then 'none' else wa_state end,
           wa_state_by = case when undeliverable_count + 1 >= 2 then 'failures' else wa_state_by end, updated_at = now()
     where id = s.identity_id;
  elsif v_code between 132000 and 132016 then
    update public.message_templates set status = case when v_code in (132015, 132016) then 'paused' else status end,
           status_reason = 'meta_' || v_code, status_at = now(), updated_at = now()
     where id = s.template_id;
  elsif v_code = 190 then
    update public.channel_connections set status = 'broken', broken_reason = 'token_expired', updated_at = now()
     where org_id = s.org_id and channel = 'whatsapp' and deleted_at is null;
  end if;
  perform public._engine_stat(s.run_id, s.step_id, 'failed');
  update public.flow_sends set state = 'claimed', updated_at = now() where id = p_send;
  v_next := public._engine_fallback(p_send, coalesce('meta_' || v_code, 'failed'));
  if v_next is null then
    update public.flow_sends set state = 'failed', updated_at = now() where id = p_send;
    perform public._engine_send_done(p_send);
    return jsonb_build_object('result', 'failed');
  end if;
  update public.flow_runs set waiting_for = 'send:' || v_next, updated_at = now()
   where id = s.run_id and waiting_for = 'send:' || p_send;
  perform public._engine_dispatch(v_next, 'queue');
  return jsonb_build_object('result', 'fell_back', 'send_id', v_next);
end;
$$;

-- A message of the engine changed state (Meta's status notice, or reception marking a manual send): the numbers,
-- and for a manual send its outcome moves the run on or takes the next fallback. Fired by a trigger, so 016's
-- _wa_status and mark_manual_message need no change.
create or replace function public.engine_on_status(p_message uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  m public.messages;
  s public.flow_sends;
  v_next uuid;
begin
  select * into m from public.messages where id = p_message;
  select * into s from public.flow_sends where id = m.send_id;
  if s.id is null then
    return;
  end if;
  if m.sent_via = 'manual' then
    if m.state = 'manual_sent' and s.state = 'manual_pending' then
      update public.flow_sends set state = 'done', updated_at = now() where id = s.id;
      perform public._engine_stat(s.run_id, s.step_id, 'sent');
      perform public._engine_send_done(s.id);
    elsif m.state = 'failed' and s.state = 'manual_pending' then
      v_next := public._engine_fallback(s.id, 'no_whatsapp');
      if v_next is null then
        update public.flow_sends set state = 'failed', updated_at = now() where id = s.id;
        perform public._engine_send_done(s.id);
      else
        update public.flow_runs set waiting_for = 'send:' || v_next, updated_at = now()
         where id = s.run_id and waiting_for = 'send:' || s.id;
        perform public._engine_dispatch(v_next, 'queue');
      end if;
    end if;
    return;
  end if;
  if m.state = 'delivered' then
    perform public._engine_stat(s.run_id, s.step_id, 'delivered');
  elsif m.state = 'read' then
    perform public._engine_stat(s.run_id, s.step_id, 'read');
  elsif m.state = 'failed' and s.state = 'sent' then
    -- Failed after Meta accepted it: the fallback still runs (FR-031), the run has already moved on.
    perform public._engine_stat(s.run_id, s.step_id, 'failed');
    v_next := public._engine_fallback(s.id, coalesce('meta_' || m.failure_code, 'failed'));
    if v_next is not null then
      perform public._engine_dispatch(v_next, 'queue');
    end if;
  end if;
end;
$$;

create or replace function public._engine_messages_trigger()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.send_id is not null and new.state is distinct from old.state then
    perform public.engine_on_status(new.id);
  end if;
  return null;
end;
$$;
drop trigger if exists messages_engine on public.messages;
create trigger messages_engine after update of state on public.messages
  for each row execute function public._engine_messages_trigger();

-- A reply in a conversation (decision 4; called by wa_ingest from M4). A button payload run:<id>:<choice> resumes
-- that run's branch and never stops it; free text, or the choice talk_to_someone, hands over the person's
-- "reply stops it" runs that are not waiting for that reply.
create or replace function public.engine_on_reply(p_conversation uuid, p_message uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  cv public.conversations;
  m public.messages;
  r record;
  v_run uuid;
  v_choice text;
begin
  select * into cv from public.conversations where id = p_conversation;
  select * into m from public.messages where id = p_message and conversation_id = p_conversation;
  if cv.id is null or m.id is null or m.direction <> 'in' or cv.contact_id is null then
    return;
  end if;
  if m.reply_payload ~ '^run:[0-9a-f-]{36}:' then
    v_run := split_part(m.reply_payload, ':', 2)::uuid;
    v_choice := split_part(m.reply_payload, ':', 3);
  end if;
  for r in
    select x.*, f.reply_stops from public.flow_runs x join public.flows f on f.id = x.flow_id
     where x.contact_id = cv.contact_id and x.status in ('active', 'waiting')
  loop
    perform public._engine_stat(r.id, r.current_step_id, 'replied');
    if v_run is not null and v_choice <> 'talk_to_someone' then
      if r.id = v_run and r.status = 'waiting' and r.waiting_for in ('replied', 'button', 'message_received') then
        update public.flow_runs set next_at = now(), waiting_for = 'event:' || r.waiting_for, updated_at = now() where id = r.id;
      end if;
      continue;
    end if;
    if r.status = 'waiting' and r.waiting_for in ('replied', 'message_received') then
      update public.flow_runs set next_at = now(), waiting_for = 'event:' || r.waiting_for, updated_at = now() where id = r.id;
    elsif r.reply_stops then
      perform public._engine_end_run(r.id, 'handed_over', case when v_choice = 'talk_to_someone' then 'talk_to_someone'
                                                                else 'replied' end);
    end if;
  end loop;
  perform public.engine_enqueue(cv.org_id, cv.contact_id, 'replied', p_message,
                                jsonb_build_object('conversation_id', cv.id, 'choice', v_choice, 'run_id', v_run));
end;
$$;

-- A reception call ended (flow_tasks.outcome written through merge_row): the event task_outcome, and the run moves
-- on: "booked" takes the step's next, any other outcome its else (data-model.md).
create or replace function public.engine_task_outcome(p_task uuid, p_outcome text, p_note text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  tk public.flow_tasks;
  r public.flow_runs;
  st public.flow_steps;
  s public.flow_sends;
begin
  select * into tk from public.flow_tasks where id = p_task;
  if tk.id is null then
    return;
  end if;
  if p_outcome not in ('booked', 'reached', 'no_answer', 'not_interested', 'wrong_number') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  update public.flow_tasks set status = 'done', outcome = p_outcome, outcome_note = coalesce(left(p_note, 500), outcome_note),
         done_at = coalesce(done_at, now()), updated_at = now()
   where id = p_task and (status <> 'done' or outcome is distinct from p_outcome);
  insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, data, source)
  values (gen_random_uuid(), tk.org_id, tk.contact_id, 'task_outcome', now(),
          jsonb_build_object('task_id', tk.id, 'outcome', p_outcome, 'run_id', tk.run_id), 'server');
  if p_outcome = 'booked' then
    perform public._engine_stat(tk.run_id, (select x.current_step_id from public.flow_runs x where x.id = tk.run_id), 'booked');
  end if;
  select * into s from public.flow_sends where id = tk.send_id;
  if s.id is not null then
    update public.flow_sends set state = 'done', updated_at = now() where id = s.id and state = 'task_open';
  end if;
  select * into r from public.flow_runs where id = tk.run_id;
  if r.id is null or r.status <> 'waiting' or r.waiting_for is distinct from 'task:' || tk.id then
    return;
  end if;
  select * into st from public.flow_steps where id = r.current_step_id;
  if st.kind = 'task' then
    update public.flow_runs set status = 'active', waiting_for = null, next_at = now(),
           current_step_id = case when p_outcome = 'booked' then st.next_step_id else coalesce(st.else_step_id, st.next_step_id) end,
           updated_at = now()
     where id = r.id;
    if (select current_step_id from public.flow_runs where id = r.id) is null then
      perform public._engine_end_run(r.id, 'ended', 'end');
    end if;
  else
    perform public._engine_send_done(s.id);
  end if;
end;
$$;

create or replace function public._engine_flow_tasks_trigger()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.outcome is not null and new.outcome is distinct from old.outcome then
    perform public.engine_task_outcome(new.id, new.outcome, new.outcome_note);
  end if;
  return null;
end;
$$;
drop trigger if exists flow_tasks_engine on public.flow_tasks;
create trigger flow_tasks_engine after update of outcome on public.flow_tasks
  for each row execute function public._engine_flow_tasks_trigger();

-- 10. The run executor (research R12): due runs, control steps at once (at most 20 per run per call), a message step
--     makes a send and the run waits for its outcome. Test runs: one-minute waits and "would do" lines (decision 5).
create or replace function public.engine_advance(p_limit int default 1000, p_org uuid default null)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.flow_runs;
  f public.flows;
  st public.flow_steps;
  v_count int := 0;
  v_hops int;
  v_next uuid;
  v_at timestamptz;
  v_send uuid;
  v_ok boolean;
  v_res jsonb;
  v_since timestamptz;
  v_stage_id uuid;
begin
  for r in
    select * from public.flow_runs x
     where x.status in ('active', 'waiting') and x.next_at <= now() and (p_org is null or x.org_id = p_org)
     order by x.next_at
     for update skip locked
     limit least(greatest(coalesce(p_limit, 1000), 1), 5000)
  loop
    v_count := v_count + 1;
    select * into f from public.flows where id = r.flow_id;
    -- A paused flow, a clinic's emergency stop or the platform switch: people wait where they are.
    if (f.state <> 'active' and not r.is_test) or (public._engine_settings(r.org_id)).engine_paused
       or not public._engine_switch_on(r.org_id, 'engine') then
      update public.flow_runs set next_at = now() + interval '10 minutes', updated_at = now() where id = r.id;
      continue;
    end if;
    v_hops := 0;
    loop
      v_hops := v_hops + 1;
      if v_hops > 20 then
        update public.flow_runs set next_at = now(), updated_at = now() where id = r.id;
        exit;
      end if;
      select * into r from public.flow_runs where id = r.id;
      select * into st from public.flow_steps where id = r.current_step_id and deleted_at is null;
      if st.id is null then
        perform public._engine_end_run(r.id, 'ended', 'end');
        exit;
      end if;
      v_next := st.next_step_id;
      if r.waiting_for is null then
        perform public._engine_stat(r.id, st.id, 'entered');
      end if;
      v_since := coalesce((select max(m.occurred_at) from public.messages m where m.run_id = r.id), r.entered_at);

      if st.kind = 'wait' then
        if r.waiting_for is null then
          v_at := case st.wait_kind
            when 'duration' then now() + make_interval(mins => coalesce(st.wait_minutes, 0))
            when 'until_time' then now()
            when 'until_event' then now() + make_interval(mins => coalesce(st.wait_max_minutes, 10080))
            when 'relative_to_subject' then coalesce(r.subject_at, now()) + make_interval(mins => coalesce(st.wait_minutes, 0))
          end;
          if st.wait_at_minute is not null and st.wait_kind in ('duration', 'until_time') then
            v_at := public._engine_next_local(r.org_id, st.wait_at_minute, v_at);
          end if;
          if r.is_test then
            v_at := now() + interval '1 minute';
          end if;
          if v_at <= now() and st.wait_kind <> 'until_event' then
            update public.flow_runs set current_step_id = v_next, updated_at = now() where id = r.id;
            continue;
          end if;
          update public.flow_runs set status = 'waiting', next_at = greatest(v_at, now()),
                 waiting_for = case when st.wait_kind = 'until_event' then st.wait_event else 'time' end, updated_at = now()
           where id = r.id;
          exit;
        end if;
        -- The time is up (or the awaited event arrived: process_queue sets next_at and clears waiting_for).
        update public.flow_runs set status = 'active', waiting_for = null,
               current_step_id = case when st.wait_kind = 'until_event' and r.waiting_for not like 'event:%'
                                        then coalesce(st.else_step_id, v_next) else v_next end,
               updated_at = now()
         where id = r.id;
        continue;

      elsif st.kind = 'message' then
        if r.waiting_for like 'send:%' or r.waiting_for like 'task:%' then
          -- The send has ended (or the safety time passed): on to the next step.
          update public.flow_runs set status = 'active', waiting_for = null, current_step_id = v_next, updated_at = now()
           where id = r.id;
          continue;
        end if;
        insert into public.flow_sends (org_id, run_id, step_id, contact_id, identity_id, is_test, method, attempt,
                                       template_id, due_at, first_due_at, not_after)
        values (r.org_id, r.id, st.id, r.contact_id, r.identity_id, r.is_test, coalesce(st.method, 'wa_auto'), 1,
                st.template_id, now(), now(),
                case when st.not_after_minutes is null then null
                     when st.not_after_anchor = 'subject' and r.subject_at is not null
                       then r.subject_at - make_interval(mins => st.not_after_minutes)
                     else now() + make_interval(mins => st.not_after_minutes) end)
        on conflict (run_id, step_id, attempt) do nothing
        returning id into v_send;
        if v_send is null then
          -- Already made (a step is never sent twice, FR-031): go on.
          update public.flow_runs set current_step_id = v_next, updated_at = now() where id = r.id;
          continue;
        end if;
        update public.flow_runs set status = 'waiting', waiting_for = 'send:' || v_send,
               next_at = now() + interval '25 hours', updated_at = now()
         where id = r.id;
        perform public._engine_dispatch(v_send, 'queue');
        if (select x.status from public.flow_runs x where x.id = r.id) = 'active' then
          continue; -- skipped or done at once: the next step now
        end if;
        exit;

      elsif st.kind = 'branch' then
        v_ok := public.engine_condition(r.contact_id, st.condition,
                  jsonb_build_object('run_id', r.id, 'since', v_since));
        update public.flow_runs set current_step_id = case when v_ok then v_next else st.else_step_id end, updated_at = now()
         where id = r.id;
        continue;

      elsif st.kind = 'tag' then
        if r.is_test then
          update public.flow_runs set test_log = test_log || jsonb_build_array(jsonb_build_object('at', now(),
                   'step_id', st.id, 'would', 'tag_' || coalesce(st.tag_action, 'add'), 'tag_id', st.tag_id))
           where id = r.id;
        elsif st.tag_action = 'remove' then
          perform public._untag(r.org_id, r.contact_id, st.tag_id, 'removed', 'function', 'flow:' || r.flow_id);
        else
          begin
            perform public._tag(r.org_id, r.contact_id, st.tag_id, 'function', 'flow:' || r.flow_id,
                                case when st.tag_days is not null then now() + make_interval(days => st.tag_days) end, null);
          exception when others then
            null; -- an archived tag or 100 tags already: the flow goes on
          end;
        end if;
        update public.flow_runs set current_step_id = v_next, updated_at = now() where id = r.id;
        continue;

      elsif st.kind = 'stage' then
        if r.is_test then
          update public.flow_runs set test_log = test_log || jsonb_build_array(jsonb_build_object('at', now(),
                   'step_id', st.id, 'would', 'stage', 'stage', st.stage)) where id = r.id;
        else
          select o.id into v_stage_id from public.opportunities o
           where o.org_id = r.org_id and o.contact_id = r.contact_id and o.deleted_at is null
             and o.stage not in ('completed', 'lost')
             and (st.subject_item_id is null or o.subject_id = st.subject_item_id)
           order by o.opened_at desc limit 1;
          if v_stage_id is null then
            insert into public.opportunities (id, org_id, contact_id, subject_kind, subject_id, stage, opened_at, stage_at)
            values (gen_random_uuid(), r.org_id, r.contact_id, case when st.subject_item_id is not null then 'item' end,
                    st.subject_item_id, st.stage, now(), now());
          else
            update public.opportunities set stage = st.stage, stage_at = now(), updated_at = now()
             where id = v_stage_id and stage is distinct from st.stage;
          end if;
        end if;
        update public.flow_runs set current_step_id = v_next, updated_at = now() where id = r.id;
        continue;

      elsif st.kind = 'task' then
        if r.waiting_for like 'task:%' then
          -- The safety time passed with no outcome: the "not booked" side.
          update public.flow_runs set status = 'active', waiting_for = null,
                 current_step_id = coalesce(st.else_step_id, v_next), updated_at = now()
           where id = r.id;
          continue;
        end if;
        if r.is_test then
          update public.flow_runs set test_log = test_log || jsonb_build_array(jsonb_build_object('at', now(),
                   'step_id', st.id, 'would', 'task')), current_step_id = v_next where id = r.id;
          continue;
        end if;
        v_send := gen_random_uuid();
        insert into public.flow_tasks (id, org_id, run_id, contact_id, kind, title_en, title_ar, role_id, due_at)
        values (v_send, r.org_id, r.id, r.contact_id, 'call', st.task_title_en, st.task_title_ar, st.task_role_id, now());
        update public.flow_runs set status = 'waiting', waiting_for = 'task:' || v_send,
               next_at = now() + interval '14 days', updated_at = now()
         where id = r.id;
        exit;

      elsif st.kind = 'notify' then
        -- The bell row for a role or member is completed with the rule actions (specs/017 T036); test runs log it.
        if r.is_test then
          update public.flow_runs set test_log = test_log || jsonb_build_array(jsonb_build_object('at', now(),
                   'step_id', st.id, 'would', 'notify')) where id = r.id;
        end if;
        update public.flow_runs set current_step_id = v_next, updated_at = now() where id = r.id;
        continue;

      elsif st.kind = 'split' then
        update public.flow_runs set
               split_side = case when abs(hashtext(r.id::text)) % 100 < coalesce(st.split_percent, 50) then 'a' else 'b' end,
               current_step_id = case when abs(hashtext(r.id::text)) % 100 < coalesce(st.split_percent, 50)
                                      then v_next else st.else_step_id end,
               updated_at = now()
         where id = r.id;
        continue;

      elsif st.kind = 'goto_flow' then
        if r.is_test then
          update public.flow_runs set test_log = test_log || jsonb_build_array(jsonb_build_object('at', now(),
                   'step_id', st.id, 'would', 'goto_flow', 'flow_id', st.target_flow_id)) where id = r.id;
          perform public._engine_end_run(r.id, 'ended', 'goto_flow');
        else
          perform public._engine_end_run(r.id, 'ended', 'goto_flow');
          v_res := public.engine_enter(st.target_flow_id, r.contact_id, 'flow', r.id,
                     jsonb_build_object('kind', r.subject_kind, 'id', r.subject_id, 'at', r.subject_at), false);
        end if;
        exit;

      else -- end
        perform public._engine_end_run(r.id, 'ended', 'end');
        exit;
      end if;
    end loop;
  end loop;
  return v_count;
end;
$$;

-- 11. Rules (FR-003..FR-007): for each queued event, goals first, then waits on that event, then rules by owner
--     (clinic, Synapse, system) and priority, with the depth (3) and self-trigger guards; every fire is written.
create or replace function public._engine_rule_actions(p_rule public.rules, p_contact uuid, p_queue bigint, p_data jsonb)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  a jsonb;
  n int := 0;
  v_res jsonb;
  v_opp uuid;
begin
  for a in select * from jsonb_array_elements(p_rule.actions) loop
    begin
      case a ->> 'type'
        when 'tag' then
          perform public._tag(p_rule.org_id, p_contact, (a ->> 'tag_id')::uuid, 'function', 'rule:' || p_rule.id,
                              case when (a ->> 'days') is not null then now() + make_interval(days => (a ->> 'days')::int) end,
                              null);
        when 'untag' then
          perform public._untag(p_rule.org_id, p_contact, (a ->> 'tag_id')::uuid, 'removed', 'function', 'rule:' || p_rule.id);
        when 'enter_flow' then
          v_res := public.engine_enter((a ->> 'flow_id')::uuid, p_contact, 'rule', p_rule.id,
                     jsonb_build_object('kind', nullif(p_data ->> 'subject_kind', ''), 'id', nullif(p_data ->> 'subject_id', ''),
                                        'at', nullif(p_data ->> 'subject_at', '')), false);
        when 'leave_flow' then
          perform public._engine_end_run(x.id, 'stopped', 'rule:' || p_rule.key)
             from public.flow_runs x
            where x.contact_id = p_contact and x.flow_id = (a ->> 'flow_id')::uuid and x.status in ('active', 'waiting');
        when 'journey' then
          select o.id into v_opp from public.opportunities o
           where o.org_id = p_rule.org_id and o.contact_id = p_contact and o.deleted_at is null
             and o.stage not in ('completed', 'lost')
             and o.subject_id is not distinct from coalesce(nullif(a ->> 'item_id', '')::uuid, nullif(p_data ->> 'item_id', '')::uuid)
           limit 1;
          if v_opp is null then
            insert into public.opportunities (id, org_id, contact_id, subject_kind, subject_id, stage, opened_at, stage_at)
            values (gen_random_uuid(), p_rule.org_id, p_contact, 'item',
                    coalesce(nullif(a ->> 'item_id', '')::uuid, nullif(p_data ->> 'item_id', '')::uuid),
                    coalesce(a ->> 'stage', 'plan'), now(), now());
          else
            update public.opportunities set stage = coalesce(a ->> 'stage', stage), stage_at = now(), updated_at = now()
             where id = v_opp;
          end if;
        when 'task' then
          insert into public.flow_tasks (id, org_id, rule_id, contact_id, kind, title_en, title_ar, note, role_id, due_at)
          values (gen_random_uuid(), p_rule.org_id, p_rule.id, p_contact, 'call', left(a ->> 'title_en', 120),
                  left(a ->> 'title_ar', 120), left(a ->> 'note', 500), nullif(a ->> 'role_id', '')::uuid, now());
        else
          -- set_score and notify are completed in specs/017 T036 (they need M6's rating and the bell row).
          continue;
      end case;
      n := n + 1;
    exception when others then
      insert into public.rule_fires (org_id, rule_id, contact_id, queue_id, actions_done, skipped_reason)
      values (p_rule.org_id, p_rule.id, p_contact, p_queue, n, left('action_error:' || coalesce(a ->> 'type', '?'), 60));
    end;
  end loop;
  return n;
end;
$$;

create or replace function public.engine_process_queue(p_limit int default 500, p_org uuid default null)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  q public.engine_queue;
  ru public.rules;
  r record;
  v_count int := 0;
  v_fired int;
  v_done int;
  v_ctx jsonb;
  v_res jsonb;
begin
  for q in
    select * from public.engine_queue x
     where x.processed_at is null and (x.not_before is null or x.not_before <= now()) and (p_org is null or x.org_id = p_org)
     order by x.arrived_at, x.id
     for update skip locked
     limit least(greatest(coalesce(p_limit, 500), 1), 5000)
  loop
    v_count := v_count + 1;
    perform set_config('engine.depth', q.depth::text, true);
    perform set_config('engine.rule', coalesce(q.caused_by_rule::text, ''), true);
    -- A delayed entry (daily entry limit, spill-over).
    if q.event_key = '_enter' then
      v_res := public.engine_enter((q.data ->> 'flow_id')::uuid, q.contact_id, coalesce(q.data ->> 'by', 'rule'), q.event_ref,
                                   coalesce(q.data -> 'subject', '{}'::jsonb), false);
      update public.engine_queue set processed_at = now(), result = 'done' where id = q.id;
      continue;
    end if;
    -- An event recorded offline whose moment passed is not acted on (constitution XII), except treatment events and
    -- backfills (they start long flows) and payments.
    if q.occurred_at < q.arrived_at - interval '72 hours' and coalesce(q.data ->> 'backfill', 'false') <> 'true'
       and q.event_key not in ('service_recorded', 'diagnosis_recorded', 'payment_received', 'visit_recorded') then
      update public.engine_queue set processed_at = now(), result = 'too_old' where id = q.id;
      continue;
    end if;
    v_ctx := q.data || jsonb_build_object('event_key', q.event_key, 'since', q.occurred_at - interval '1 second');

    -- Goals: the person leaves at once, from any step (FR-012).
    for r in
      select x.id from public.flow_runs x join public.flows f on f.id = x.flow_id
       where x.contact_id = q.contact_id and x.status in ('active', 'waiting') and f.goal_event = q.event_key
         and public.engine_condition(q.contact_id, f.goal_conditions, v_ctx)
    loop
      perform public._engine_end_run(r.id, 'goal', q.event_key);
      if q.event_key = 'appointment_booked' then
        perform public._engine_stat(r.id, (select x.current_step_id from public.flow_runs x where x.id = r.id), 'booked');
      end if;
    end loop;
    -- Waits on this event resume now (the step's next side).
    update public.flow_runs set next_at = now(), waiting_for = 'event:' || q.event_key, updated_at = now()
     where contact_id = q.contact_id and status = 'waiting' and waiting_for = q.event_key;

    -- Rules.
    v_fired := 0;
    if q.depth >= 3 then
      update public.engine_queue set processed_at = now(), result = 'depth_limit' where id = q.id;
      continue;
    end if;
    for ru in
      select * from public.rules x
       where x.org_id = q.org_id and x.state = 'active' and x.deleted_at is null and x.event_key = q.event_key
         and (x.event_item_id is null or x.event_item_id::text = q.data ->> 'item_id')
       order by case x.owner when 'clinic' then 0 when 'synapse' then 1 else 2 end, x.priority desc, x.created_at
    loop
      if ru.id = q.caused_by_rule then
        insert into public.rule_fires (org_id, rule_id, contact_id, queue_id, skipped_reason)
        values (q.org_id, ru.id, q.contact_id, q.id, 'self_trigger');
        continue;
      end if;
      if q.contact_id is null or not public.engine_condition(q.contact_id, ru.conditions, v_ctx) then
        continue;
      end if;
      perform set_config('engine.rule', ru.id::text, true);
      v_done := public._engine_rule_actions(ru, q.contact_id, q.id, q.data);
      perform set_config('engine.rule', coalesce(q.caused_by_rule::text, ''), true);
      insert into public.rule_fires (org_id, rule_id, contact_id, queue_id, actions_done)
      values (q.org_id, ru.id, q.contact_id, q.id, v_done);
      update public.rules set last_fired_at = now(), fired_30d = fired_30d + 1 where id = ru.id;
      v_fired := v_fired + 1;
    end loop;
    update public.engine_queue set processed_at = now(), result = case when v_fired > 0 then 'done' else 'no_rule' end
     where id = q.id;
  end loop;
  perform set_config('engine.depth', '', true);
  perform set_config('engine.rule', '', true);
  return v_count;
end;
$$;

-- The instant path of one clinic (wa-webhook, after it has answered Meta): rules and runs now; says whether an
-- automatic send is due so the caller sends it.
create or replace function public.engine_run_clinic(p_org uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_q int;
  v_a int;
begin
  v_q := public.engine_process_queue(200, p_org);
  v_a := public.engine_advance(500, p_org);
  return jsonb_build_object('events', v_q, 'runs', v_a,
    'due', exists (select 1 from public.flow_sends s where s.org_id = p_org and s.state = 'queued'
                   and s.method = 'wa_auto' and s.due_at <= now()));
end;
$$;

-- 12. The coach's checks on the server (FR-040; the same codes as lib/features/automation/domain/rules/flow_checks.dart).
--     block: malformed, method_not_ready, loop. warn: marketing_in_care, no_goal, no_reply_stop, variable_no_fallback,
--     manual_replies_elsewhere, care_not_from_treatment, over_weekly_cap, after_free_window.
create or replace function public._engine_method_ready(p_org uuid, p_method text, p_template uuid, p_session uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select case p_method
    when 'wa_auto' then
      exists (select 1 from public.channel_connections c where c.org_id = p_org and c.channel = 'whatsapp'
              and c.status = 'connected' and c.deleted_at is null)
      and ((public._engine_sendable_template(p_template)).id is not null
           or exists (select 1 from public.message_templates t where t.id = p_session and t.kind = 'session'
                      and t.deleted_at is null and t.status <> 'archived'))
    when 'wa_manual' then exists (select 1 from public.message_templates t where t.id in (p_template, p_session)
                                  and t.deleted_at is null)
    when 'call_task' then true
    else false
  end
$$;

create or replace function public.check_flow(p_version uuid)
returns table (code text, step_id uuid, severity text)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v public.flow_versions;
  f public.flows;
  ms public.messaging_settings;
  st public.flow_steps;
  t public.message_templates;
  m text;
  v_free int;
  v_msgs int;
begin
  select * into v from public.flow_versions where id = p_version and deleted_at is null;
  select * into f from public.flows where id = v.flow_id;
  if v.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '') = 'authenticated'
     and not public.has_permission(v.org_id, 'automation.view') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  ms := public._engine_settings(v.org_id);

  if v.first_step_id is null or not exists (select 1 from public.flow_steps s where s.id = v.first_step_id
                                             and s.version_id = v.id and s.deleted_at is null) then
    return query select 'malformed'::text, null::uuid, 'block'::text;
    return;
  end if;
  for st in select * from public.flow_steps s where s.version_id = v.id and s.deleted_at is null order by s.sort loop
    -- Malformed: links outside the version, missing parameters.
    if (st.next_step_id is not null and not exists (select 1 from public.flow_steps x where x.id = st.next_step_id
                                                     and x.version_id = v.id and x.deleted_at is null))
       or (st.else_step_id is not null and not exists (select 1 from public.flow_steps x where x.id = st.else_step_id
                                                        and x.version_id = v.id and x.deleted_at is null))
       or (st.kind = 'branch' and (st.condition is null or not public._engine_tree_ok(st.condition)))
       or (st.kind = 'wait' and (st.wait_kind is null
                                 or (st.wait_kind = 'duration' and st.wait_minutes is null)
                                 or (st.wait_kind = 'until_time' and st.wait_at_minute is null)
                                 or (st.wait_kind = 'until_event' and st.wait_event is null)
                                 or (st.wait_kind = 'relative_to_subject' and st.wait_minutes is null)))
       or (st.kind = 'message' and (st.method is null or (st.template_id is null and st.session_template_id is null)))
       or (st.kind = 'tag' and st.tag_id is null)
       or (st.kind = 'stage' and st.stage is null)
       or (st.kind = 'goto_flow' and st.target_flow_id is null)
       or (st.kind = 'split' and (st.split_percent is null or st.else_step_id is null))
       or (st.kind = 'task' and coalesce(st.task_title_en, st.task_title_ar) is null) then
      return query select 'malformed'::text, st.id, 'block'::text;
      continue;
    end if;
    if st.kind = 'message' then
      if not (public._engine_method_ready(v.org_id, st.method, st.template_id, st.session_template_id)
              or public._engine_method_ready(v.org_id, st.fallback1, st.template_id, st.session_template_id)
              or public._engine_method_ready(v.org_id, st.fallback2, st.template_id, st.session_template_id)) then
        return query select 'method_not_ready'::text, st.id, 'block'::text;
      end if;
      select * into t from public.message_templates where id = coalesce(st.template_id, st.session_template_id);
      if f.kind = 'care' and t.category = 'marketing' then
        return query select 'marketing_in_care'::text, st.id, 'warn'::text;
      end if;
      for m in select distinct (regexp_matches(concat_ws(' ', t.header_text, t.body), '\{\{([a-z_]+)\}\}', 'g'))[1] loop
        if coalesce(t.variable_fallbacks ->> m, '') = '' then
          return query select 'variable_no_fallback'::text, st.id, 'warn'::text;
          exit;
        end if;
      end loop;
      if 'wa_manual' in (st.method, coalesce(st.fallback1, ''), coalesce(st.fallback2, '')) then
        return query select 'manual_replies_elsewhere'::text, st.id, 'warn'::text;
      end if;
    end if;
  end loop;

  -- Loops: a circle of steps none of which waits (no wait, message or task), or "go to flow" leading back here.
  if exists (
    with recursive q as (
      select s.id, s.next_step_id, s.else_step_id from public.flow_steps s
       where s.version_id = v.id and s.deleted_at is null and s.kind not in ('wait', 'message', 'task')
    ), walk(start, id, path, closed) as (
      select q.id, q.id, array[q.id], false from q
      union all
      select w.start, n.nid, w.path || n.nid, n.nid = any (w.path)
        from walk w join q s on s.id = w.id
        cross join lateral (values (s.next_step_id), (s.else_step_id)) as n(nid)
        join q q2 on q2.id = n.nid
       where not w.closed and cardinality(w.path) < 300
    )
    select 1 from walk where closed) then
    return query select 'loop'::text, null::uuid, 'block'::text;
  end if;
  if exists (
    with recursive g(fid, path) as (
      select s.target_flow_id, array[f.id] from public.flow_steps s
       where s.version_id = v.id and s.kind = 'goto_flow' and s.target_flow_id is not null and s.deleted_at is null
      union all
      select s.target_flow_id, g.path || g.fid from g
        join public.flows x on x.id = g.fid
        join public.flow_steps s on s.version_id = x.current_version_id and s.kind = 'goto_flow' and s.deleted_at is null
       where not (g.fid = any (g.path)) and cardinality(g.path) < 20 and s.target_flow_id is not null
    )
    select 1 from g where g.fid = f.id) then
    return query select 'loop'::text, null::uuid, 'block'::text;
  end if;

  if f.goal_event is null then
    return query select 'no_goal'::text, null::uuid, 'warn'::text;
  end if;
  if not f.reply_stops then
    return query select 'no_reply_stop'::text, null::uuid, 'warn'::text;
  end if;
  if f.kind = 'care' and not exists (select 1 from public.rules r where r.org_id = f.org_id and r.deleted_at is null
                                      and r.event_key in ('service_recorded', 'diagnosis_recorded')
                                      and r.actions @> jsonb_build_array(jsonb_build_object('type', 'enter_flow', 'flow_id', f.id))) then
    return query select 'care_not_from_treatment'::text, null::uuid, 'warn'::text;
  end if;
  select count(*) into v_msgs from public.flow_steps s where s.version_id = v.id and s.kind = 'message' and s.deleted_at is null;
  if v_msgs > ms.weekly_cap then
    return query select 'over_weekly_cap'::text, null::uuid, 'warn'::text;
  end if;
  -- A sales message after the free entry window (the 72-hour race): duration waits added along each path.
  if f.kind = 'sales' then
    select coalesce(max(c.free_window_hours), 72) * 60 into v_free from public.channel_connections c
     where c.org_id = f.org_id and c.deleted_at is null;
    return query
    with recursive walk(id, path, mins) as (
      select v.first_step_id, array[v.first_step_id], 0::bigint
      union all
      select n.nid, w.path || n.nid,
             w.mins + case when s.kind = 'wait' and s.wait_kind = 'duration' then coalesce(s.wait_minutes, 0) else 0 end
        from walk w join public.flow_steps s on s.id = w.id
        cross join lateral (values (s.next_step_id), (s.else_step_id)) as n(nid)
       where n.nid is not null and not (n.nid = any (w.path)) and cardinality(w.path) < 300
    )
    select distinct 'after_free_window'::text, w.id, 'warn'::text
      from walk w join public.flow_steps s on s.id = w.id
     where s.kind = 'message' and w.mins > v_free;
  end if;
end;
$$;

-- Saves a whole draft version at once (presets, tools, a PC online). Steps refer to each other by step_key
-- (next_key, else_key); the first element is the first step. A PC offline writes the same rows through merge_row.
create or replace function public.save_flow_version(p_flow uuid, p_steps jsonb, p_note text default null)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  f public.flows;
  v_version uuid := gen_random_uuid();
  v_no int;
  v_member uuid;
  e jsonb;
  v_ids jsonb := '{}'::jsonb;
  v_i int := 0;
begin
  select * into f from public.flows where id = p_flow and deleted_at is null;
  if f.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if coalesce(nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '') = 'authenticated' then
    v_member := public.my_member_id(f.org_id);
    if v_member is null or not public.has_permission(f.org_id, 'automation.manage') then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
  end if;
  if jsonb_typeof(p_steps) <> 'array' or jsonb_array_length(p_steps) not between 1 and 200 then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  for e in select * from jsonb_array_elements(p_steps) loop
    v_ids := v_ids || jsonb_build_object(e ->> 'step_key', gen_random_uuid());
  end loop;
  select coalesce(max(x.version_no), 0) + 1 into v_no from public.flow_versions x where x.flow_id = f.id;
  insert into public.flow_versions (id, org_id, flow_id, version_no, note, created_by, updated_by)
  values (v_version, f.org_id, f.id, v_no, left(p_note, 300), v_member, v_member);
  for e in select * from jsonb_array_elements(p_steps) loop
    insert into public.flow_steps (id, org_id, version_id, step_key, sort, kind, next_step_id, else_step_id, method,
      fallback1, fallback2, template_id, session_template_id, not_after_minutes, not_after_anchor, wait_kind,
      wait_minutes, wait_event, wait_max_minutes, wait_at_minute, condition, tag_id, tag_action, tag_days, stage,
      subject_item_id, task_title_en, task_title_ar, task_role_id, notify_role_id, notify_member_id, notify_text_en,
      notify_text_ar, split_percent, target_flow_id, created_by, updated_by)
    select (v_ids ->> (e ->> 'step_key'))::uuid, f.org_id, v_version, e ->> 'step_key', v_i, r.kind,
           (v_ids ->> (e ->> 'next_key'))::uuid, (v_ids ->> (e ->> 'else_key'))::uuid, r.method, r.fallback1,
           r.fallback2, r.template_id, r.session_template_id, r.not_after_minutes, r.not_after_anchor, r.wait_kind,
           r.wait_minutes, r.wait_event, r.wait_max_minutes, r.wait_at_minute, r.condition, r.tag_id, r.tag_action,
           r.tag_days, r.stage, r.subject_item_id, r.task_title_en, r.task_title_ar, r.task_role_id, r.notify_role_id,
           r.notify_member_id, r.notify_text_en, r.notify_text_ar, r.split_percent, r.target_flow_id, v_member, v_member
      from jsonb_populate_record(null::public.flow_steps, e) r;
    v_i := v_i + 1;
  end loop;
  update public.flow_versions set first_step_id = (v_ids ->> (p_steps -> 0 ->> 'step_key'))::uuid where id = v_version;
  update public.flows set draft_version_id = v_version, updated_at = now() where id = f.id;
  return v_version;
end;
$$;

-- Activation (R32): written as a state change like any edit; the server runs the blocking checks when it arrives.
-- Refused: the flow keeps its previous state and activation_problem names the codes (shown as "Needs attention").
create or replace function public.activate_flow(p_flow uuid, p_previous_state text default 'draft')
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  f public.flows;
  v_version uuid;
  v_blocks text;
begin
  select * into f from public.flows where id = p_flow;
  v_version := coalesce(f.draft_version_id, f.current_version_id);
  if v_version is null then
    v_blocks := 'malformed';
  else
    select string_agg(distinct c.code, ',') into v_blocks from public.check_flow(v_version) c where c.severity = 'block';
  end if;
  if v_blocks is not null then
    update public.flows set state = case when p_previous_state in ('draft', 'paused') then p_previous_state else 'paused' end,
           activation_problem = left(v_blocks, 300), updated_at = now()
     where id = p_flow;
    return jsonb_build_object('ok', false, 'problems', v_blocks);
  end if;
  update public.flow_versions set published_at = coalesce(published_at, now()) where id = v_version;
  update public.flows set current_version_id = v_version,
         draft_version_id = case when draft_version_id = v_version then null else draft_version_id end,
         activation_problem = null, activated_at = now(), activated_by = coalesce(updated_by, activated_by), updated_at = now()
   where id = p_flow;
  -- People who waited while the flow was paused go on now.
  update public.flow_runs set next_at = now() where flow_id = p_flow and status in ('active', 'waiting')
     and next_at > now() and waiting_for is null;
  perform public._engine_listeners_rebuild(f.org_id);
  return jsonb_build_object('ok', true, 'version_id', v_version);
end;
$$;

create or replace function public._engine_flows_state_trigger()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.state = 'active' and (tg_op = 'INSERT' or old.state is distinct from 'active'
                               or new.draft_version_id is distinct from old.draft_version_id) then
    perform public.activate_flow(new.id, case when tg_op = 'INSERT' then 'draft' else old.state end);
  end if;
  return null;
end;
$$;
drop trigger if exists flows_engine_state on public.flows;
create trigger flows_engine_state after insert or update of state, draft_version_id on public.flows
  for each row execute function public._engine_flows_state_trigger();

-- Rules: an event the engine knows, a valid condition tree, one to five known actions naming rows of the clinic.
create or replace function public.activate_rule(p_rule uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  ru public.rules;
  a jsonb;
  v_problem text;
begin
  select * into ru from public.rules where id = p_rule;
  if not (ru.event_key = any (public._engine_event_keys())) then
    v_problem := 'unknown_event';
  elsif not public._engine_tree_ok(ru.conditions) then
    v_problem := 'bad_conditions';
  elsif jsonb_array_length(ru.actions) not between 1 and 5 then
    v_problem := 'bad_actions';
  else
    for a in select * from jsonb_array_elements(ru.actions) loop
      if a ->> 'type' not in ('tag', 'untag', 'enter_flow', 'leave_flow', 'set_score', 'journey', 'task', 'notify')
         or (a ->> 'type' in ('tag', 'untag') and not exists (select 1 from public.tags t
               where t.id::text = a ->> 'tag_id' and t.org_id = ru.org_id and t.deleted_at is null))
         or (a ->> 'type' in ('enter_flow', 'leave_flow') and not exists (select 1 from public.flows f
               where f.id::text = a ->> 'flow_id' and f.org_id = ru.org_id and f.deleted_at is null)) then
        v_problem := 'bad_actions';
        exit;
      end if;
    end loop;
  end if;
  if v_problem is not null then
    update public.rules set state = 'draft', activation_problem = v_problem, updated_at = now() where id = p_rule;
    return jsonb_build_object('ok', false, 'problems', v_problem);
  end if;
  update public.rules set activation_problem = null, updated_at = now() where id = p_rule and activation_problem is not null;
  -- The backfill asked in the activation dialog (decision 10) is replayed by engine_backfill (M5).
  return jsonb_build_object('ok', true);
end;
$$;

create or replace function public._engine_rules_state_trigger()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.state = 'active' and (tg_op = 'INSERT' or old.state is distinct from 'active'
                               or (new.conditions, new.actions, new.event_key) is distinct from
                                  (old.conditions, old.actions, old.event_key)) then
    perform public.activate_rule(new.id);
  end if;
  return null;
end;
$$;
drop trigger if exists rules_engine_state on public.rules;
create trigger rules_engine_state after insert or update of state, conditions, actions, event_key on public.rules
  for each row execute function public._engine_rules_state_trigger();

-- The clinic's emergency stop is written to the audit log with its reason (constitution V).
create or replace function public._engine_settings_audit_trigger()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.engine_paused is distinct from old.engine_paused then
    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, reason, diff, created_by, updated_by)
    values (new.org_id, new.updated_by, 'messaging_settings', new.id, 'engine_paused', new.engine_paused_reason,
            jsonb_build_object('engine_paused', new.engine_paused), new.updated_by, new.updated_by);
  end if;
  return null;
end;
$$;
drop trigger if exists messaging_settings_audit on public.messaging_settings;
create trigger messaging_settings_audit after update of engine_paused on public.messaging_settings
  for each row execute function public._engine_settings_audit_trigger();

-- Moves waiting people of an older version to the new one by step key (R17); people on an unmapped step stay.
create or replace function public.migrate_runs(p_flow uuid, p_from uuid, p_to uuid, p_map jsonb)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  f public.flows;
  n int;
begin
  select * into f from public.flows where id = p_flow;
  if f.id is null or public.my_member_id(f.org_id) is null or not public.has_permission(f.org_id, 'automation.manage') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_to is distinct from f.current_version_id or jsonb_typeof(p_map) <> 'object'
     or not exists (select 1 from public.flow_versions v where v.id = p_from and v.flow_id = f.id) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  update public.flow_runs r set version_id = p_to, current_step_id = ns.id, updated_at = now()
    from public.flow_steps os, public.flow_steps ns
   where r.flow_id = f.id and r.version_id = p_from and r.status in ('active', 'waiting')
     and os.id = r.current_step_id and ns.version_id = p_to and ns.deleted_at is null
     and ns.step_key = p_map ->> os.step_key;
  get diagnostics n = row_count;
  perform public._engine_listeners_rebuild(f.org_id);
  return n;
end;
$$;

-- "Stop for this person" (profile, flow screen): automation.manage or patients.edit, with a reason (audit_log).
create or replace function public.engine_stop_run(p_run uuid, p_reason text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.flow_runs;
  v_member uuid;
begin
  select * into r from public.flow_runs where id = p_run;
  v_member := public.my_member_id(r.org_id);
  if r.id is null or v_member is null
     or not (public.has_permission(r.org_id, 'automation.manage') or public.has_permission(r.org_id, 'patients.edit')) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 3 then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;
  perform public._engine_end_run(r.id, 'stopped', 'member');
  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, reason, diff, created_by, updated_by)
  values (r.org_id, v_member, 'flow_runs', r.id, 'flow_run_stopped', left(btrim(p_reason), 300),
          jsonb_build_object('flow_id', r.flow_id, 'contact_id', r.contact_id), v_member, v_member);
end;
$$;

-- "How many would this affect?" (FR-007, FR-042), online. Counts only; no names leave the server.
create or replace function public._engine_wa_mix(p_contacts uuid[])
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'confirmed', count(*) filter (where w = 'confirmed'), 'unknown', count(*) filter (where w = 'unknown'),
    'none', count(*) filter (where w = 'none'), 'no_permission', count(*) filter (where p <> 'given'))
  from (select coalesce((select i.wa_state from public.channel_identities i where i.contact_id = c
                          and i.deleted_at is null order by (i.wa_state = 'confirmed') desc limit 1), 'unknown') as w,
               coalesce((select i.permission from public.channel_identities i where i.contact_id = c
                          and i.deleted_at is null order by (i.permission = 'given') desc limit 1), 'unknown') as p
          from unnest(p_contacts) as c) x
$$;

create or replace function public.rule_preview(p_rule uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  ru public.rules;
  v_ids uuid[];
begin
  select * into ru from public.rules where id = p_rule;
  if ru.id is null or not public.has_permission(ru.org_id, 'automation.view') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  select coalesce(array_agg(x.id), '{}'::uuid[]) into v_ids
    from (select c.id from public.contacts c
           where c.org_id = ru.org_id and c.deleted_at is null and c.lifecycle not in ('merged', 'archived')
           order by c.updated_at desc limit 20000) x
   where public.engine_condition(x.id, ru.conditions, '{}'::jsonb);
  return jsonb_build_object('now', cardinality(v_ids),
    'last_30', (select count(*) from public.rule_fires f where f.rule_id = ru.id and f.skipped_reason is null
                  and f.at > now() - interval '30 days'),
    'whatsapp', public._engine_wa_mix(v_ids));
end;
$$;

create or replace function public.flow_preview(p_flow uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  f public.flows;
  v_ids uuid[];
begin
  select * into f from public.flows where id = p_flow;
  if f.id is null or not public.has_permission(f.org_id, 'automation.view') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  select coalesce(array_agg(distinct x.contact_id), '{}'::uuid[]) into v_ids
    from public.rule_fires x join public.rules r on r.id = x.rule_id
   where r.org_id = f.org_id and x.at > now() - interval '30 days' and x.skipped_reason is null
     and r.actions @> jsonb_build_array(jsonb_build_object('type', 'enter_flow', 'flow_id', f.id));
  return jsonb_build_object('inside_now', (select count(*) from public.flow_runs x where x.flow_id = f.id
                                            and x.status in ('active', 'waiting') and not x.is_test),
    'last_30', cardinality(v_ids), 'whatsapp', public._engine_wa_mix(v_ids));
end;
$$;

-- The activation dialog's count (decision 10): patients with the rule's service or diagnosis in the last 30/60/90 days.
create or replace function public.backfill_count(p_rule uuid, p_days int)
returns integer
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  ru public.rules;
begin
  select * into ru from public.rules where id = p_rule;
  if ru.id is null or not public.has_permission(ru.org_id, 'automation.view') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_days not in (30, 60, 90) or ru.event_key not in ('service_recorded', 'diagnosis_recorded') or ru.event_item_id is null then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  return (select count(distinct v.contact_id) from public.visit_items vi join public.visits v on v.id = vi.visit_id
           where vi.org_id = ru.org_id and vi.item_id = ru.event_item_id and vi.deleted_at is null and v.deleted_at is null
             and vi.kind = case ru.event_key when 'service_recorded' then 'service' else 'diagnosis' end
             and v.visited_at > now() - make_interval(days => p_days));
end;
$$;

-- For flow-send, ai-rate and platform-admin spend_reconcile: is this the engine secret of Vault (named engine_secret)?
create or replace function public.engine_secret_ok(p_secret text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(char_length(p_secret) >= 32 and exists (
    select 1 from vault.decrypted_secrets d where d.name = 'engine_secret' and d.decrypted_secret = p_secret), false)
$$;

-- 13. merge_row: the device-written rows of this spec (automation.manage; flow tasks' outcome with inbox.reply).
--     _engine_merge_guard keeps what merge_row's column lists cannot: no new flow tasks from a device, versions a run
--     uses are frozen, a flow with people inside is not archived, the spending cap and spend are server-written,
--     a template under Meta's review is not edited in place (a new version is made instead, research R2).
create or replace function public._engine_merge_guard(p_table text, p_id uuid, p_data jsonb, p_org uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_old jsonb;
  v_version uuid;
  k text;
  c record;
begin
  if p_table not in ('messaging_settings', 'message_templates', 'flows', 'flow_versions', 'flow_steps', 'rules', 'flow_tasks') then
    return;
  end if;
  execute format('select to_jsonb(t) from public.%I t where t.id = $1', p_table) into v_old using p_id;
  -- Every id a row names belongs to the same clinic.
  for c in select * from (values ('template_id', 'message_templates'), ('session_template_id', 'message_templates'),
                                 ('replaces_id', 'message_templates'), ('tag_id', 'tags'), ('flow_id', 'flows'),
                                 ('target_flow_id', 'flows'), ('version_id', 'flow_versions'),
                                 ('draft_version_id', 'flow_versions'), ('first_step_id', 'flow_steps'),
                                 ('next_step_id', 'flow_steps'), ('else_step_id', 'flow_steps'),
                                 ('task_role_id', 'roles'), ('notify_role_id', 'roles'), ('notify_member_id', 'members'),
                                 ('subject_item_id', 'catalog_items'), ('event_item_id', 'catalog_items')) as x(col, tbl) loop
    if nullif(p_data ->> c.col, '') is not null and c.col not in ('first_step_id', 'next_step_id', 'else_step_id') then
      execute format('select exists (select 1 from public.%I where id = $1 and org_id = $2)', c.tbl)
        into strict k using (p_data ->> c.col)::uuid, p_org;
      if k = 'false' then
        raise exception 'not_allowed' using errcode = 'P0001';
      end if;
    end if;
  end loop;

  if p_table = 'flow_tasks' then
    if v_old is null then
      raise exception 'server_only' using errcode = 'P0001';
    end if;
    if nullif(p_data ->> 'done_by', '') is not null and (p_data ->> 'done_by')::uuid is distinct from public.my_member_id(p_org)
       and (p_data ->> 'done_by') is distinct from (v_old ->> 'done_by') then
      raise exception 'actor_mismatch' using errcode = 'P0001';
    end if;
  elsif p_table = 'messaging_settings' then
    if v_old is null then
      raise exception 'server_only' using errcode = 'P0001';
    end if;
    foreach k in array array['daily_spend_cap_usd_micro', 'spend_today_usd_micro', 'spend_month_usd_micro', 'spend_day',
                             'rate_now_used', 'rate_now_day'] loop
      if p_data ? k and (p_data -> k) is distinct from (v_old -> k) then
        raise exception 'not_allowed' using errcode = 'P0001';
      end if;
    end loop;
    if coalesce((p_data ->> 'engine_paused')::boolean, false) and not coalesce((v_old ->> 'engine_paused')::boolean, false)
       and char_length(btrim(coalesce(p_data ->> 'engine_paused_reason', ''))) < 3 then
      raise exception 'reason_required' using errcode = 'P0001';
    end if;
  elsif p_table = 'message_templates' then
    if v_old is not null and v_old ->> 'status' in ('submitted', 'approved', 'paused', 'disabled') then
      foreach k in array array['key', 'version', 'kind', 'category', 'language', 'header_text', 'body', 'footer', 'buttons'] loop
        if p_data ? k and (p_data -> k) is distinct from (v_old -> k) then
          raise exception 'template_locked' using errcode = 'P0001';
        end if;
      end loop;
    end if;
    if p_data ? 'status' and (p_data ->> 'status') is distinct from (v_old ->> 'status')
       and not (p_data ->> 'status' = 'archived' or (v_old is null and p_data ->> 'status' = 'draft')
                or (p_data ->> 'status' = 'approved' and coalesce(p_data ->> 'kind', v_old ->> 'kind') = 'session')) then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
    if p_data ->> 'status' = 'archived' and exists (
        select 1 from public.flow_steps s join public.flows f on f.current_version_id = s.version_id
         where f.state = 'active' and f.deleted_at is null and s.deleted_at is null
           and p_id in (s.template_id, s.session_template_id)) then
      raise exception 'in_use' using errcode = 'P0001';
    end if;
  elsif p_table = 'flows' then
    if p_data ->> 'state' = 'archived' and exists (select 1 from public.flow_runs r where r.flow_id = p_id
                                                    and r.status in ('active', 'waiting')) then
      raise exception 'flow_has_people' using errcode = 'P0001';
    end if;
    if nullif(p_data ->> 'draft_version_id', '') is not null and exists (
        select 1 from public.flow_versions v where v.id = (p_data ->> 'draft_version_id')::uuid
           and (v.flow_id <> p_id or v.published_at is not null)) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
  elsif p_table in ('flow_versions', 'flow_steps') then
    v_version := case when p_table = 'flow_versions' then p_id
                      else coalesce((v_old ->> 'version_id')::uuid, nullif(p_data ->> 'version_id', '')::uuid) end;
    if exists (select 1 from public.flow_versions v where v.id = v_version and v.published_at is not null)
       or exists (select 1 from public.flow_runs r where r.version_id = v_version) then
      raise exception 'version_in_use' using errcode = 'P0001';
    end if;
    if p_table = 'flow_steps' and v_old is not null and p_data ? 'version_id'
       and (p_data ->> 'version_id') is distinct from (v_old ->> 'version_id') then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
  end if;
end;
$$;

do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_new text := v_def;
  pairs text[][] := array[
    array[$a$    when 'expense_categories' then array['name_i18n',$a$,
          $a$    when 'messaging_settings' then array['quiet_from', 'quiet_to', 'weekly_cap', 'weekly_marketing_cap',
      'test_numbers', 'engine_paused', 'engine_paused_reason', 'updated_at', 'device_id']
    when 'message_templates' then array['key', 'version', 'kind', 'category', 'language', 'name_en', 'name_ar',
      'description_en', 'description_ar', 'header_text', 'body', 'footer', 'buttons', 'variable_fallbacks',
      'department_id', 'sub_specialty', 'status', 'replaces_id', 'deleted_at', 'updated_at', 'device_id']
    when 'flows' then array['key', 'name_en', 'name_ar', 'description_en', 'description_ar', 'department_id',
      'sub_specialty', 'kind', 'priority', 'state', 'draft_version_id', 'reentry', 'reentry_days', 'daily_entry_cap',
      'reply_stops', 'goal_event', 'goal_conditions', 'deleted_at', 'updated_at', 'device_id']
    when 'flow_versions' then array['flow_id', 'version_no', 'first_step_id', 'note', 'deleted_at', 'updated_at',
      'device_id']
    when 'flow_steps' then array['version_id', 'step_key', 'sort', 'kind', 'next_step_id', 'else_step_id', 'method',
      'fallback1', 'fallback2', 'template_id', 'session_template_id', 'not_after_minutes', 'not_after_anchor',
      'wait_kind', 'wait_minutes', 'wait_event', 'wait_max_minutes', 'wait_at_minute', 'condition', 'tag_id',
      'tag_action', 'tag_days', 'stage', 'subject_item_id', 'task_title_en', 'task_title_ar', 'task_role_id',
      'notify_role_id', 'notify_member_id', 'notify_text_en', 'notify_text_ar', 'split_percent', 'target_flow_id',
      'deleted_at', 'updated_at', 'device_id']
    when 'rules' then array['key', 'name_en', 'name_ar', 'description_en', 'description_ar', 'department_id',
      'sub_specialty', 'priority', 'state', 'event_key', 'event_item_id', 'conditions', 'actions', 'backfill_days',
      'deleted_at', 'updated_at', 'device_id']
    when 'flow_tasks' then array['status', 'outcome', 'outcome_note', 'done_by', 'done_at', 'updated_at', 'device_id']
    when 'expense_categories' then array['name_i18n',$a$],
    array[$a$    when p_table = 'channel_connections' then 'settings.clinic'$a$,
          $a$    when p_table = 'channel_connections' then 'settings.clinic'
    when p_table in ('messaging_settings', 'message_templates', 'flows', 'flow_versions', 'flow_steps', 'rules')
      then 'automation.manage'
    when p_table = 'flow_tasks' then 'inbox.reply'$a$],
    array[$a$  for v_i in 1 .. array_length(v_fk_cols, 1) loop$a$,
          $a$  perform public._engine_merge_guard(p_table, p_id, p_data, v_org);

  for v_i in 1 .. array_length(v_fk_cols, 1) loop$a$]
  ];
  i int;
begin
  if v_def like '%''message_templates''%' then
    return;
  end if;
  for i in 1 .. array_length(pairs, 1) loop
    if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
      raise exception 'merge_row anchor % not found exactly once (engine)', i;
    end if;
    v_new := replace(v_new, pairs[i][1], pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;
revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;

-- 14. merge_contacts: runs, sends, tasks and ratings follow the survivor; a live run the survivor already has (same
--     flow, or same kind) ends "merged" (spec edge case).
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_contacts(uuid,uuid,uuid,jsonb,text,timestamptz)'::regprocedure);
  v_anchor text := $a$  -- 9. close the merged row$a$;
begin
  if v_def like '%flow_runs%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'merge_contacts anchor not found exactly once (engine)';
  end if;
  execute replace(v_def, v_anchor, $a$  -- 8c. engine rows follow the survivor
  perform public._engine_end_run(x.id, 'merged', 'merged')
     from public.flow_runs x
    where x.org_id = v_org and x.contact_id = v_m.id and x.status in ('active', 'waiting')
      and exists (select 1 from public.flow_runs y where y.org_id = v_org and y.contact_id = v_s.id
                  and y.status in ('active', 'waiting') and y.is_test = x.is_test
                  and (y.flow_id = x.flow_id or (not x.is_test and y.kind = x.kind)));
  update public.flow_runs set contact_id = v_s.id, updated_at = now() where org_id = v_org and contact_id = v_m.id;
  update public.flow_sends set contact_id = v_s.id, updated_at = now() where org_id = v_org and contact_id = v_m.id;
  update public.flow_tasks set contact_id = v_s.id, updated_at = now() where org_id = v_org and contact_id = v_m.id;
  update public.conversation_ratings set contact_id = v_s.id where org_id = v_org and contact_id = v_m.id;
  update public.engine_queue set contact_id = v_s.id where org_id = v_org and contact_id = v_m.id and processed_at is null;
  perform public._engine_live_flows(v_s.id);
  perform public._engine_live_flows(v_m.id);

$a$ || v_anchor);
end;
$mig$;
revoke all on function public.merge_contacts(uuid, uuid, uuid, jsonb, text, timestamptz) from public, anon;
grant execute on function public.merge_contacts(uuid, uuid, uuid, jsonb, text, timestamptz) to authenticated;

-- 15. Grants.
do $do$
declare
  f text;
begin
  foreach f in array array[
    'public._engine_settings(uuid)', 'public._engine_tz(uuid)', 'public._engine_day(uuid)',
    'public._engine_next_local(uuid,integer,timestamptz)', 'public._engine_switch_on(uuid,text)',
    'public._engine_test_numbers(uuid)', 'public._engine_country(uuid,text)', 'public._engine_price(text,text)',
    'public._engine_cost(uuid,text,text,uuid)', 'public._engine_live_flows(uuid)',
    'public._engine_stat(uuid,uuid,text,bigint,text)', 'public._engine_event_keys()', 'public._engine_event_key(text)',
    'public._engine_listeners_rebuild(uuid)', 'public._engine_listeners_changed()',
    'public.engine_enqueue(uuid,uuid,text,uuid,jsonb,timestamptz,integer,uuid)', 'public._engine_events_trigger()',
    'public._engine_appointments_trigger()', 'public._engine_contact_tags_trigger()', 'public._engine_condition_fields()',
    'public._engine_tree_ok(jsonb,integer)', 'public.engine_condition(uuid,jsonb,jsonb)',
    'public._engine_end_run(uuid,text,text)', 'public.engine_send_check(uuid,text)',
    'public._engine_sendable_template(uuid)', 'public._engine_conversation(uuid,uuid,text)',
    'public._engine_fallback(uuid,text)', 'public._engine_send_done(uuid)', 'public._engine_dispatch(uuid,text)',
    'public._engine_values(uuid)', 'public._engine_text(uuid,uuid)', 'public.engine_render(uuid)',
    'public.engine_claim_sends(uuid,integer)', 'public.spend_add(uuid,uuid,integer,boolean)',
    'public.engine_send_result(uuid,text,text,jsonb)', 'public.engine_on_status(uuid)', 'public._engine_messages_trigger()',
    'public.engine_on_reply(uuid,uuid)', 'public.engine_task_outcome(uuid,text,text)', 'public._engine_flow_tasks_trigger()',
    'public.engine_advance(integer,uuid)', 'public._engine_rule_actions(public.rules,uuid,bigint,jsonb)',
    'public.engine_process_queue(integer,uuid)', 'public.engine_run_clinic(uuid)',
    'public._engine_method_ready(uuid,text,uuid,uuid)', 'public.activate_flow(uuid,text)',
    'public._engine_flows_state_trigger()', 'public.activate_rule(uuid)', 'public._engine_rules_state_trigger()',
    'public._engine_settings_audit_trigger()', 'public._engine_wa_mix(uuid[])', 'public.engine_secret_ok(text)',
    'public._engine_merge_guard(text,uuid,jsonb,uuid)'] loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
  end loop;
  foreach f in array array[
    'public.engine_enter(uuid,uuid,text,uuid,jsonb,boolean)', 'public.check_flow(uuid)',
    'public.save_flow_version(uuid,jsonb,text)', 'public.migrate_runs(uuid,uuid,uuid,jsonb)',
    'public.engine_stop_run(uuid,text)', 'public.rule_preview(uuid)', 'public.flow_preview(uuid)',
    'public.backfill_count(uuid,integer)'] loop
    execute format('revoke all on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end
$do$;
