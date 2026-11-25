-- Growth engine part 4 (specs/019, M2): milestones stamped once by the server (research R5), the report group taken
-- at entry (R14), and the device routes of merge_row for the Growth columns.
--
-- Milestones (each set once, never changed; a merge keeps the earliest):
--   contacts.talked_at   first inbound message after the clinic's first outbound one (messages insert)
--   contacts.ready_at    the first time temperature becomes 'hot' (017's Ready; a hand rating reaches the same column)
--   flow_runs.reached_at the run's first message delivered or read, or its first call task done with the person
--                        reached (outcome booked, reached or not_interested)
--   flow_runs.stopped_at the person writes "stop" or becomes not interested within 72 hours after a send of the run;
--                        flow_step_stats.stopped + 1 on that send's step and day
--   flow_runs.report_group / in_reports  copied at insert
-- They are written by triggers rather than inside 017's engine functions (engine_on_status, engine_task_outcome,
-- the stop and not-interested paths): every path that delivers a message, closes a task or stops a person goes
-- through these rows, so a trigger cannot miss one; each trigger catches its own errors (one platform_audit
-- growth_error an hour per clinic) so a message, payment or task never fails because of a report.
-- merge_row (anchor patch, marker "(growth)"): lost reason, report group, hiding an alert, marking a suggestion,
-- suggestion call tasks; the other Growth tables are refused (server_only). The audit actions these routes write
-- are added by 20270105100110_growth_audit_actions.sql (applied after this file).
-- Safe to run again and purely additive.

-- 1. One growth_error a clinic an hour; never raises.
create or replace function public._growth_error(p_org uuid, p_where text, p_state text, p_message text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  begin
    if not exists (select 1 from public.platform_audit a
                    where a.action = 'growth_error' and a.org_id is not distinct from p_org
                      and a.at > now() - interval '1 hour') then
      insert into public.platform_audit (admin_id, action, org_id, detail)
      values (null, 'growth_error', p_org,
              jsonb_build_object('where', left(p_where, 60), 'state', p_state, 'message', left(p_message, 200)));
    end if;
  exception when others then
    null;
  end;
end;
$$;
revoke all on function public._growth_error(uuid, text, text, text) from public, anon, authenticated;

-- 2. contacts.talked_at: the first inbound message after the clinic's first outbound message to the person.
create or replace function public._growth_messages_talked()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_contact uuid;
  v_at timestamptz := coalesce(new.occurred_at, new.created_at, now());
begin
  begin
    select c.contact_id into v_contact from public.conversations c where c.id = new.conversation_id;
    if v_contact is not null
       and exists (select 1 from public.contacts x where x.id = v_contact and x.talked_at is null)
       and exists (select 1 from public.messages m join public.conversations c on c.id = m.conversation_id
                    where c.contact_id = v_contact and m.direction = 'out'
                      and coalesce(m.occurred_at, m.created_at) < v_at) then
      update public.contacts set talked_at = v_at where id = v_contact and talked_at is null;
    end if;
  exception when others then
    perform public._growth_error(new.org_id, 'talked_at', sqlstate, sqlerrm);
  end;
  return null;
end;
$$;
revoke all on function public._growth_messages_talked() from public, anon, authenticated;
create or replace trigger messages_growth_talked after insert on public.messages
  for each row when (new.direction = 'in') execute function public._growth_messages_talked();

-- 3. contacts.ready_at: the first time the person becomes Ready (hot). A before trigger: no second write.
create or replace function public._growth_contacts_ready()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.temperature = 'hot' and new.ready_at is null then
    new.ready_at := coalesce(new.temperature_at, now());
  end if;
  if tg_op = 'UPDATE' and old.ready_at is not null then
    new.ready_at := least(old.ready_at, coalesce(new.ready_at, old.ready_at));
  end if;
  if tg_op = 'UPDATE' and old.talked_at is not null then
    new.talked_at := least(old.talked_at, coalesce(new.talked_at, old.talked_at));
  end if;
  return new;
end;
$$;
revoke all on function public._growth_contacts_ready() from public, anon, authenticated;
create or replace trigger contacts_growth_ready before insert or update of temperature, ready_at, talked_at on public.contacts
  for each row execute function public._growth_contacts_ready();

-- 4. flow_runs.reached_at.
create or replace function public._growth_run_reached(p_run uuid, p_at timestamptz)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.flow_runs set reached_at = p_at, updated_at = now()
   where id = p_run and reached_at is null;
end;
$$;
revoke all on function public._growth_run_reached(uuid, timestamptz) from public, anon, authenticated;

create or replace function public._growth_messages_reached()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  begin
    perform public._growth_run_reached(new.run_id, coalesce(new.delivered_at, new.read_at, now()));
  exception when others then
    perform public._growth_error(new.org_id, 'reached_at', sqlstate, sqlerrm);
  end;
  return null;
end;
$$;
revoke all on function public._growth_messages_reached() from public, anon, authenticated;
create or replace trigger messages_growth_reached after update of state on public.messages
  for each row when (new.run_id is not null and new.state in ('delivered', 'read') and old.state is distinct from new.state)
  execute function public._growth_messages_reached();

create or replace function public._growth_tasks_reached()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  begin
    perform public._growth_run_reached(new.run_id, coalesce(new.done_at, now()));
  exception when others then
    perform public._growth_error(new.org_id, 'reached_at_task', sqlstate, sqlerrm);
  end;
  return null;
end;
$$;
revoke all on function public._growth_tasks_reached() from public, anon, authenticated;
create or replace trigger flow_tasks_growth_reached after update of status, outcome on public.flow_tasks
  for each row when (new.run_id is not null and new.status = 'done' and new.outcome in ('booked', 'reached', 'not_interested'))
  execute function public._growth_tasks_reached();

-- 5. flow_runs.stopped_at and flow_step_stats.stopped: within 72 hours after a send of the run.
create or replace function public._growth_mark_stopped(p_contact uuid, p_at timestamptz)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  x record;
  v_day date;
  v_n integer := 0;
begin
  for x in
    select distinct on (r.id) r.id as run_id, r.org_id, r.split_side, s.step_id,
           coalesce(m.sent_at, m.occurred_at, m.created_at) as sent_at
      from public.flow_runs r
      join public.flow_sends s on s.run_id = r.id and s.message_id is not null
      join public.messages m on m.id = s.message_id and m.direction = 'out'
     where r.contact_id = p_contact and not r.is_test and r.stopped_at is null
       and coalesce(m.sent_at, m.occurred_at, m.created_at) <= p_at
       and coalesce(m.sent_at, m.occurred_at, m.created_at) > p_at - interval '72 hours'
     order by r.id, coalesce(m.sent_at, m.occurred_at, m.created_at) desc
  loop
    update public.flow_runs set stopped_at = p_at, updated_at = now() where id = x.run_id and stopped_at is null;
    if found then
      v_day := (x.sent_at at time zone public._engine_tz(x.org_id))::date;
      insert into public.flow_step_stats (id, org_id, flow_id, version_id, step_id, day, split_side)
      select public._uuid_v5(x.step_id::text || '|' || v_day || '|' || coalesce(x.split_side, '')), x.org_id,
             v.flow_id, st.version_id, st.id, v_day, coalesce(x.split_side, '')
        from public.flow_steps st join public.flow_versions v on v.id = st.version_id
       where st.id = x.step_id
      on conflict (step_id, day, split_side) do nothing;
      update public.flow_step_stats set stopped = stopped + 1, updated_at = now()
       where step_id = x.step_id and day = v_day and split_side = coalesce(x.split_side, '');
      v_n := v_n + 1;
    end if;
  end loop;
  return v_n;
end;
$$;
revoke all on function public._growth_mark_stopped(uuid, timestamptz) from public, anon, authenticated;

create or replace function public._growth_identity_stopped()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  begin
    if new.contact_id is not null then
      perform public._growth_mark_stopped(new.contact_id, coalesce(new.permission_at, now()));
    end if;
  exception when others then
    perform public._growth_error(new.org_id, 'stopped_at', sqlstate, sqlerrm);
  end;
  return null;
end;
$$;
revoke all on function public._growth_identity_stopped() from public, anon, authenticated;
create or replace trigger channel_identities_growth_stopped after insert or update of permission_source
  on public.channel_identities
  for each row when (new.permission_source = 'stop') execute function public._growth_identity_stopped();

create or replace function public._growth_contacts_stopped()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  begin
    perform public._growth_mark_stopped(new.id, coalesce(new.temperature_at, now()));
  exception when others then
    perform public._growth_error(new.org_id, 'stopped_at_ni', sqlstate, sqlerrm);
  end;
  return null;
end;
$$;
revoke all on function public._growth_contacts_stopped() from public, anon, authenticated;
create or replace trigger contacts_growth_stopped after update of temperature on public.contacts
  for each row when (new.temperature = 'not_interested' and old.temperature is distinct from 'not_interested')
  execute function public._growth_contacts_stopped();

-- 6. Report group: suggested at the flow's insert (preset first, else the first rule that enters it, else care), and
--    again when a rule entering a flow nobody has set appears (a flow is usually made before its rule); copied to
--    each run at entry (the group at entry, research §A), never changed after.
create or replace function public._growth_flows_group()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.preset_id is null and new.report_group_by is null then
    begin
      new.report_group := coalesce(
        (select public._growth_group_of_event(r.event_key) from public.rules r
          where r.org_id = new.org_id and r.deleted_at is null
            and r.actions @> jsonb_build_array(jsonb_build_object('type', 'enter_flow', 'flow_id', new.id))
          order by r.created_at, r.id limit 1),
        new.report_group, 'care');
    exception when others then
      perform public._growth_error(new.org_id, 'flow_group', sqlstate, sqlerrm);
    end;
  end if;
  return new;
end;
$$;
revoke all on function public._growth_flows_group() from public, anon, authenticated;
create or replace trigger flows_growth_group before insert on public.flows
  for each row execute function public._growth_flows_group();

create or replace function public._growth_rules_group()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_flow uuid;
  v_group text;
begin
  begin
    for v_flow in
      select f.id from public.flows f
       where f.org_id = new.org_id and f.report_group_by is null and f.preset_id is null and f.deleted_at is null
         and new.actions @> jsonb_build_array(jsonb_build_object('type', 'enter_flow', 'flow_id', f.id))
         and not exists (select 1 from public.flow_runs r where r.flow_id = f.id and not r.is_test)
    loop
      v_group := public._growth_suggest_group(v_flow);
      update public.flows set report_group = v_group where id = v_flow and report_group is distinct from v_group;
    end loop;
  exception when others then
    perform public._growth_error(new.org_id, 'rule_group', sqlstate, sqlerrm);
  end;
  return null;
end;
$$;
revoke all on function public._growth_rules_group() from public, anon, authenticated;
create or replace trigger rules_growth_group after insert or update of actions, event_key, deleted_at on public.rules
  for each row when (jsonb_typeof(new.actions) = 'array') execute function public._growth_rules_group();

create or replace function public._growth_runs_group()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  begin
    new.report_group := coalesce(new.report_group, (select f.report_group from public.flows f where f.id = new.flow_id), 'care');
  exception when others then
    new.report_group := coalesce(new.report_group, 'care');
  end;
  new.in_reports := not coalesce(new.is_test, false)
                    and coalesce(new.entered_at, now()) > now() - interval '200 days';
  return new;
end;
$$;
revoke all on function public._growth_runs_group() from public, anon, authenticated;
create or replace trigger flow_runs_growth_group before insert on public.flow_runs
  for each row execute function public._growth_runs_group();

-- A journey's lost reason is kept only while the journey is lost.
create or replace function public._growth_opportunities_lost_code()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.stage is distinct from 'lost' then
    new.lost_reason_code := null;
  end if;
  return new;
end;
$$;
revoke all on function public._growth_opportunities_lost_code() from public, anon, authenticated;
create or replace trigger opportunities_growth_lost_code before insert or update of stage, lost_reason_code
  on public.opportunities
  for each row execute function public._growth_opportunities_lost_code();

-- 7. Backfill from the server's full history (dev and the test clinic are small; one statement each).
update public.flow_runs r
   set report_group = coalesce((select f.report_group from public.flows f where f.id = r.flow_id), 'care'),
       in_reports = not r.is_test and r.entered_at > now() - interval '200 days'
 where r.report_group is null;

with t as (
  select m.run_id, min(coalesce(m.delivered_at, m.read_at, m.updated_at)) as at
    from public.messages m
   where m.run_id is not null and m.state in ('delivered', 'read')
   group by m.run_id
  union all
  select k.run_id, min(coalesce(k.done_at, k.updated_at))
    from public.flow_tasks k
   where k.run_id is not null and k.status = 'done' and k.outcome in ('booked', 'reached', 'not_interested')
   group by k.run_id
), first_t as (select run_id, min(at) as at from t group by run_id)
update public.flow_runs r set reached_at = first_t.at
  from first_t where r.id = first_t.run_id and r.reached_at is null;

with conv as (
  select c.contact_id, m.direction, coalesce(m.occurred_at, m.created_at) as t
    from public.messages m join public.conversations c on c.id = m.conversation_id
   where c.contact_id is not null
), first_out as (
  select contact_id, min(t) as t0 from conv where direction = 'out' group by contact_id
), first_in as (
  select conv.contact_id, min(conv.t) as t1
    from conv join first_out using (contact_id)
   where conv.direction = 'in' and conv.t > first_out.t0
   group by conv.contact_id
)
update public.contacts c set talked_at = first_in.t1
  from first_in where c.id = first_in.contact_id and c.talked_at is null;

-- Ready: Ready now (since temperature_at), or Ready once as 018's "qualified" outcome recorded it.
update public.contacts c
   set ready_at = x.at
  from (select c2.id,
               least(case when c2.temperature = 'hot' then coalesce(c2.temperature_at, c2.updated_at) end,
                     (select min(o.event_time) from public.ad_outcomes o
                       where o.contact_id = c2.id and o.kind = 'qualified')) as at
          from public.contacts c2) x
 where c.id = x.id and c.ready_at is null and x.at is not null;

do $mig$
declare
  x record;
begin
  for x in
    select i.contact_id, coalesce(i.permission_at, i.updated_at) as at
      from public.channel_identities i where i.permission_source = 'stop' and i.contact_id is not null
    union all
    select c.id, coalesce(c.temperature_at, c.updated_at) from public.contacts c where c.temperature = 'not_interested'
  loop
    perform public._growth_mark_stopped(x.contact_id, x.at);
  end loop;
end;
$mig$;

-- 8. merge_contacts: the survivor keeps the earliest milestones; the merged person's open suggestion call tasks that
--    the survivor already has for the same suggestion are closed as duplicates (the unique open-task key would
--    otherwise refuse the move).
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_contacts(uuid,uuid,uuid,jsonb,text,timestamp with time zone)'::regprocedure);
  v_anchor1 text := $a$    do_not_message = v_s.do_not_message or v_m.do_not_message,$a$;
  v_anchor2 text := $a$  update public.flow_tasks set contact_id = v_s.id, updated_at = now() where org_id = v_org and contact_id = v_m.id;$a$;
begin
  if v_def like '%(growth)%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor1, ''))) / length(v_anchor1) <> 1
     or (length(v_def) - length(replace(v_def, v_anchor2, ''))) / length(v_anchor2) <> 1 then
    raise exception 'merge_contacts anchor not found exactly once (growth)';
  end if;
  v_def := replace(v_def, v_anchor1, v_anchor1 || $a$
    -- (growth) the earliest milestones (specs/019 R10).
    talked_at = least(v_s.talked_at, v_m.talked_at),
    ready_at = least(v_s.ready_at, v_m.ready_at),$a$);
  v_def := replace(v_def, v_anchor2, $a$  -- (growth) a suggestion call the survivor already has open is a duplicate.
  update public.flow_tasks x set status = 'cancelled', outcome_note = coalesce(x.outcome_note, 'duplicate_after_merge'),
         updated_at = now()
   where x.org_id = v_org and x.contact_id = v_m.id and x.status = 'open' and x.suggestion_key is not null
     and exists (select 1 from public.flow_tasks y where y.org_id = v_org and y.contact_id = v_s.id
                 and y.status = 'open' and y.suggestion_key = x.suggestion_key);
$a$ || v_anchor2);
  execute v_def;
end;
$mig$;

-- 9. Device routes.
-- 9a. The Growth tables: hiding an alert, marking a suggestion; everything else is the server's.
create or replace function public._growth_merge_row(p_table text, p_id uuid, p_op text, p_data jsonb,
                                                    p_device_ts timestamptz)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_eff timestamptz := least(coalesce(p_device_ts, now()), now());
  v_keys text[];
  v_member uuid;
  v_org uuid;
  a public.growth_alerts;
  v_until timestamptz;
  v_rule text;
  v_days int;
begin
  select coalesce(array_agg(k), '{}'::text[]) into v_keys
    from jsonb_object_keys(coalesce(p_data, '{}'::jsonb)) k where k not in ('id', 'org_id');

  if p_table = 'growth_alerts' then
    if p_op is distinct from 'PATCH' or not (p_data ? 'hidden_until')
       or not (v_keys <@ array['hidden_until', 'hidden_by', 'updated_at', 'updated_by', 'device_id']) then
      raise exception 'server_only' using errcode = 'P0001';
    end if;
    select * into a from public.growth_alerts x where x.id = p_id for update;
    if a.id is null then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
    v_member := public.my_member_id(a.org_id);
    if v_member is null then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
    perform public._licence_assert_write(a.org_id, v_eff);
    if (p_data ? 'updated_by' and nullif(p_data ->> 'updated_by', '')::uuid is distinct from v_member)
       or (nullif(p_data ->> 'hidden_by', '') is not null and (p_data ->> 'hidden_by')::uuid is distinct from v_member) then
      raise exception 'actor_mismatch' using errcode = 'P0001';
    end if;
    if not public.has_permission(a.org_id, case a.audience when 'money_ads' then 'reports.money_ads' else 'reports.growth' end) then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
    if coalesce((a.field_times ->> 'hidden_until')::timestamptz, '-infinity'::timestamptz) > v_eff then
      return now();  -- a later change already won
    end if;
    v_days := coalesce((public.growth_thresholds(a.org_id) ->> 'hide_alert_days')::int, 7);
    v_until := nullif(p_data ->> 'hidden_until', '')::timestamptz;
    if v_until is not null then
      v_until := least(v_until, now() + make_interval(days => v_days));
    end if;
    update public.growth_alerts
       set hidden_until = v_until, hidden_by = case when v_until is null then null else v_member end,
           field_times = field_times || jsonb_build_object('hidden_until', v_eff),
           updated_by = v_member, updated_at = now()
     where id = a.id;
    if v_until is distinct from a.hidden_until then
      insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
      values (a.org_id, v_member, 'growth_alerts', a.id, 'growth_alert_hidden',
              jsonb_build_object('kind', a.kind, 'subject', a.subject_key, 'until', v_until), v_member, v_member);
    end if;
    return now();
  end if;

  if p_table = 'growth_suggestion_marks' then
    if exists (select 1 from public.growth_suggestion_marks x where x.id = p_id) then
      return now();  -- insert only: a repeat upload changes nothing
    end if;
    v_org := nullif(p_data ->> 'org_id', '')::uuid;
    v_rule := p_data ->> 'rule_key';
    if p_op is distinct from 'PUT' or v_org is null
       or not (v_keys <@ array['rule_key', 'subject_key', 'mark', 'until', 'created_at', 'created_by', 'updated_at',
                               'updated_by', 'device_id']) then
      raise exception 'server_only' using errcode = 'P0001';
    end if;
    v_member := public.my_member_id(v_org);
    if v_member is null then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
    perform public._licence_assert_write(v_org, v_eff);
    if nullif(p_data ->> 'created_by', '')::uuid is distinct from v_member
       or (p_data ? 'updated_by' and nullif(p_data ->> 'updated_by', '')::uuid is distinct from v_member) then
      raise exception 'actor_mismatch' using errcode = 'P0001';
    end if;
    if not public.has_permission(v_org, 'reports.growth')
       or (v_rule = 'weak_ad' and not public.has_permission(v_org, 'reports.money_ads')) then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
    if nullif(p_data ->> 'device_id', '') is not null
       and not exists (select 1 from public.devices d where d.id = (p_data ->> 'device_id')::uuid and d.org_id = v_org) then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;
    v_days := coalesce((public.growth_thresholds(v_org) ->> 'hide_suggestion_days')::int, 14);
    insert into public.growth_suggestion_marks (id, org_id, rule_key, subject_key, mark, until, created_by, updated_by,
                                                device_id, created_at)
    values (p_id, v_org, v_rule, left(coalesce(p_data ->> 'subject_key', ''), 80), p_data ->> 'mark',
            v_eff + make_interval(days => v_days), v_member, v_member, nullif(p_data ->> 'device_id', '')::uuid, v_eff)
    on conflict (id) do nothing;
    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
    values (v_org, v_member, 'growth_suggestion_marks', p_id, 'growth_suggestion_marked',
            jsonb_build_object('rule', v_rule, 'subject', coalesce(p_data ->> 'subject_key', ''), 'mark', p_data ->> 'mark'),
            v_member, v_member);
    return now();
  end if;

  raise exception 'server_only' using errcode = 'P0001';
end;
$$;
revoke all on function public._growth_merge_row(text, uuid, text, jsonb, timestamptz) from public, anon, authenticated;

-- 9b. A call task made from a suggestion (FR-037): inserted only when the person has no open task for the same
--     suggestion; a second press, or a second PC the same day, adds nothing (ignored without an error, R20).
create or replace function public._growth_merge_task(p_id uuid, p_op text, p_data jsonb, p_device_ts timestamptz)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_eff timestamptz := least(coalesce(p_device_ts, now()), now());
  v_org uuid := nullif(p_data ->> 'org_id', '')::uuid;
  v_key text := p_data ->> 'suggestion_key';
  v_contact uuid := nullif(p_data ->> 'contact_id', '')::uuid;
  v_role uuid := nullif(p_data ->> 'role_id', '')::uuid;
  v_member uuid;
  v_keys text[];
  v_n int;
begin
  select coalesce(array_agg(k), '{}'::text[]) into v_keys
    from jsonb_object_keys(p_data) k where k not in ('id', 'org_id');
  if p_op is distinct from 'PUT' or v_org is null or v_contact is null
     or not (v_keys <@ array['suggestion_key', 'contact_id', 'kind', 'title_en', 'title_ar', 'note', 'role_id', 'due_at',
                             'status', 'created_at', 'created_by', 'updated_at', 'updated_by', 'device_id', 'is_recent'])
     or coalesce(p_data ->> 'kind', 'call') <> 'call' or coalesce(p_data ->> 'status', 'open') <> 'open' then
    raise exception 'server_only' using errcode = 'P0001';
  end if;
  v_member := public.my_member_id(v_org);
  if v_member is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  perform public._licence_assert_write(v_org, v_eff);
  if (p_data ? 'created_by' and nullif(p_data ->> 'created_by', '')::uuid is distinct from v_member)
     or (p_data ? 'updated_by' and nullif(p_data ->> 'updated_by', '')::uuid is distinct from v_member) then
    raise exception 'actor_mismatch' using errcode = 'P0001';
  end if;
  if not public.has_permission(v_org, 'reports.growth')
     or (v_key = 'weak_ad' and not public.has_permission(v_org, 'reports.money_ads')) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if v_key not in ('answer_faster', 'turn_on_race', 'turn_on_reminders', 'call_ready', 'recall_not_booked',
                   'plan_not_done', 'service_no_next_step', 'weak_ad', 'change_message', 'old_balances') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.contacts c where c.id = v_contact and c.org_id = v_org
                 and c.deleted_at is null and c.merged_into_id is null)
     or (v_role is not null and not exists (select 1 from public.roles r where r.id = v_role and r.org_id = v_org))
     or (nullif(p_data ->> 'device_id', '') is not null
         and not exists (select 1 from public.devices d where d.id = (p_data ->> 'device_id')::uuid and d.org_id = v_org)) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  insert into public.flow_tasks (id, org_id, contact_id, kind, title_en, title_ar, note, role_id, due_at, status,
                                 suggestion_key, created_by, updated_by, device_id, created_at)
  values (p_id, v_org, v_contact, 'call', left(p_data ->> 'title_en', 120), left(p_data ->> 'title_ar', 120),
          left(p_data ->> 'note', 500), v_role, coalesce(nullif(p_data ->> 'due_at', '')::timestamptz, v_eff), 'open',
          v_key, v_member, v_member, nullif(p_data ->> 'device_id', '')::uuid, v_eff)
  on conflict do nothing;
  get diagnostics v_n = row_count;
  -- One audit row per press: the first task a member makes for a suggestion within 10 minutes.
  if v_n > 0 and not exists (select 1 from public.audit_log l
                              where l.org_id = v_org and l.actor_member_id = v_member and l.action = 'growth_tasks_made'
                                and l.diff ->> 'rule' = v_key and l.at > now() - interval '10 minutes') then
    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
    values (v_org, v_member, 'flow_tasks', p_id, 'growth_tasks_made', jsonb_build_object('rule', v_key), v_member, v_member);
  end if;
  return now();
end;
$$;
revoke all on function public._growth_merge_task(uuid, text, jsonb, timestamptz) from public, anon, authenticated;

-- 9c. A journey's lost reason (patients.edit, checked by merge_row's own route first).
create or replace function public._growth_merge_lost_reason(p_id uuid, p_data jsonb, p_device_ts timestamptz)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_eff timestamptz := least(coalesce(p_device_ts, now()), now());
  o public.opportunities;
  v_member uuid;
  v_code text := nullif(p_data ->> 'lost_reason_code', '');
begin
  select * into o from public.opportunities x where x.id = p_id for update;
  if o.id is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  v_member := public.my_member_id(o.org_id);
  if v_member is null or not public.has_permission(o.org_id, 'patients.edit') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if v_code is not null and (v_code not in ('price', 'other_clinic', 'far_or_timing', 'fear', 'later', 'no_answer',
                                            'wrong_number', 'not_interested', 'other') or o.stage <> 'lost') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  if coalesce((o.field_times ->> 'lost_reason_code')::timestamptz, '-infinity'::timestamptz) > v_eff then
    return now();
  end if;
  update public.opportunities
     set lost_reason_code = v_code, field_times = field_times || jsonb_build_object('lost_reason_code', v_eff),
         updated_by = v_member, updated_at = now()
   where id = o.id;
  if v_code is distinct from o.lost_reason_code then
    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
    values (o.org_id, v_member, 'opportunities', o.id, 'journey_lost_reason',
            jsonb_build_object('from', o.lost_reason_code, 'to', v_code), v_member, v_member);
  end if;
  return now();
end;
$$;
revoke all on function public._growth_merge_lost_reason(uuid, jsonb, timestamptz) from public, anon, authenticated;

-- 9d. A flow's report group (automation.manage).
create or replace function public._growth_merge_report_group(p_id uuid, p_data jsonb, p_device_ts timestamptz)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_eff timestamptz := least(coalesce(p_device_ts, now()), now());
  f public.flows;
  v_member uuid;
  v_group text := p_data ->> 'report_group';
begin
  select * into f from public.flows x where x.id = p_id for update;
  if f.id is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  v_member := public.my_member_id(f.org_id);
  if v_member is null or not public.has_permission(f.org_id, 'automation.manage') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if v_group is null or v_group not in ('new_leads', 'bring_back', 'next_treatment', 'care') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  if coalesce((f.field_times ->> 'report_group')::timestamptz, '-infinity'::timestamptz) > v_eff then
    return now();
  end if;
  update public.flows
     set report_group = v_group, report_group_by = v_member, report_group_at = now(),
         field_times = field_times || jsonb_build_object('report_group', v_eff), updated_by = v_member, updated_at = now()
   where id = f.id;
  if v_group is distinct from f.report_group then
    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
    values (f.org_id, v_member, 'flows', f.id, 'flow_report_group_set',
            jsonb_build_object('from', f.report_group, 'to', v_group), v_member, v_member);
  end if;
  return now();
end;
$$;
revoke all on function public._growth_merge_report_group(uuid, jsonb, timestamptz) from public, anon, authenticated;

-- 9e. merge_row dispatches to them (after 018's ad_settings route).
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamp with time zone)'::regprocedure);
  v_anchor text := $a$    return public._ads_merge_settings(p_id, p_op, p_data, p_device_ts);
  end if;$a$;
begin
  if v_def like '%(growth)%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'merge_row anchor not found exactly once (growth)';
  end if;
  execute replace(v_def, v_anchor, v_anchor || $a$
  -- (growth) specs/019 M2: the Growth tables, suggestion call tasks, a journey's lost reason, a flow's report group.
  if p_table in ('growth_settings', 'growth_months', 'growth_alerts', 'growth_suggestion_marks', 'growth_weekly_reports',
                 'wa_quality_readings') then
    return public._growth_merge_row(p_table, p_id, p_op, p_data, p_device_ts);
  end if;
  if p_table = 'flow_tasks' and nullif(p_data ->> 'suggestion_key', '') is not null
     and not exists (select 1 from public.flow_tasks x where x.id = p_id) then
    return public._growth_merge_task(p_id, p_op, p_data, p_device_ts);
  end if;
  if p_table = 'opportunities' and p_data ? 'lost_reason_code' then
    perform public.merge_row(p_table, p_id, p_op, p_data - 'lost_reason_code', p_device_ts);
    return public._growth_merge_lost_reason(p_id, p_data, p_device_ts);
  end if;
  if p_table = 'flows' and p_data ? 'report_group' then
    perform public.merge_row(p_table, p_id, p_op, p_data - array['report_group', 'report_group_by', 'report_group_at'],
                             p_device_ts);
    return public._growth_merge_report_group(p_id, p_data, p_device_ts);
  end if;$a$);
end;
$mig$;
