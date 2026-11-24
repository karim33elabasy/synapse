-- Growth engine part 2 (specs/017, Phase 5 / US4): methods, fallbacks and safety (T027, T028, T029).
--   * Meta's error codes of research R7 that M2 left open: 131047 (the free window closed under a conversation
--     message) sends the step's template instead when it has one; 131049 and 131050 with no fallback left end the send
--     "skipped" (marketing_limit / meta_opt_out), not "failed"; 132000-132016 mark the template and tell the Synapse
--     team once a day per template (platform_audit template_error, like the spend alerts: never a clinic screen);
--     a failure Meta reports later (status notice) with no fallback left ends the send "failed" with its log line.
--   * A send whose conversation message was chosen while the window was open, and that waited past its end, now
--     falls to the step's template at send time instead of falling back (engine_send_check).
--   * The flow's name on reception's lines (ui-contract "Desk Do now"): messages.flow_id and flow_tasks.flow_id,
--     filled from the run on insert (any writer), so the manual send line and the flow call name the flow without
--     the runs, which only automation.view downloads.
--   * Replies (decision 4): every button press is a button (also the Inbox's msg:<id>:<choice> and Meta's own
--     template buttons), so it never hands a person over; only free text or the choice talk_to_someone does. A "stop"
--     reply now reaches the rules that listen to the stop event.
-- Live functions are patched at exact anchors read from their live definitions: an anchor not found exactly once
-- raises; a function that already carries the marker "(engine_safety)" is skipped. Adds two columns, two triggers and
-- two functions; no statement takes anything away.

-- 1. The flow of an engine message and of a flow task, for the lines that name it.
alter table public.messages add column if not exists flow_id uuid references public.flows (id);
alter table public.flow_tasks add column if not exists flow_id uuid references public.flows (id);

create or replace function public._engine_flow_id_trigger()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.run_id is not null and new.flow_id is null then
    select r.flow_id into new.flow_id from public.flow_runs r where r.id = new.run_id;
  end if;
  return new;
end;
$$;
revoke all on function public._engine_flow_id_trigger() from public, anon, authenticated;
create or replace trigger messages_flow_id before insert on public.messages
  for each row when (new.run_id is not null) execute function public._engine_flow_id_trigger();
create or replace trigger flow_tasks_flow_id before insert on public.flow_tasks
  for each row when (new.run_id is not null) execute function public._engine_flow_id_trigger();

update public.messages m set flow_id = r.flow_id
  from public.flow_runs r where r.id = m.run_id and m.flow_id is null;
update public.flow_tasks t set flow_id = r.flow_id
  from public.flow_runs r where r.id = t.run_id and t.flow_id is null;

-- 2. A template Meta refused at send time (132000-132016): the template carries the code (the Messages tab shows it;
--    132015 and 132016 pause it, so the flows that use it show a problem) and the Synapse team gets one
--    platform_audit row a day per template. Server only.
create or replace function public._engine_template_error(p_template uuid, p_code int, p_flow uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  t public.message_templates;
begin
  select * into t from public.message_templates where id = p_template;
  if t.id is null or p_code is null or p_code not between 132000 and 132016 then
    return;
  end if;
  update public.message_templates set status = case when p_code in (132015, 132016) then 'paused' else status end,
         status_reason = 'meta_' || p_code, status_at = now(), updated_at = now()
   where id = t.id and (status_reason is distinct from 'meta_' || p_code
                        or (p_code in (132015, 132016) and status <> 'paused'));
  if not exists (select 1 from public.platform_audit a where a.action = 'template_error' and a.org_id = t.org_id
                   and a.detail ->> 'template_id' = t.id::text and a.at > now() - interval '1 day') then
    insert into public.platform_audit (admin_id, action, org_id, detail)
    values (null, 'template_error', t.org_id, jsonb_build_object('template_id', t.id, 'key', t.key,
            'version', t.version, 'code', p_code, 'flow_id', p_flow));
  end if;
end;
$$;
revoke all on function public._engine_template_error(uuid, int, uuid) from public, anon, authenticated;

-- 3. Anchor patches of the live engine functions.
do $mig$
declare
  v_def text;
  v_new text;
  pairs text[][];
  i int;
  f record;
begin
  for f in
    select * from (values
      -- 3a. The send's result (R7).
      ('public.engine_send_result(uuid,text,text,jsonb)', array[
        array[$a$  select * into i from public.channel_identities where id = s.identity_id;$a$,
              $a$  -- (engine_safety) 131047: the free window closed under a conversation message. Meta knows best: the
  -- window is closed now, and the step's approved template goes instead (the guards run again), once.
  if v_code = 131047 and exists (select 1 from public.message_templates x where x.id = s.template_id and x.kind = 'session')
     and (public._engine_sendable_template((select st.template_id from public.flow_steps st where st.id = s.step_id))).kind = 'template' then
    update public.conversations set window_ends_at = now(), updated_at = now()
     where identity_id = s.identity_id and deleted_at is null and window_ends_at > now();
    update public.flow_sends set state = 'queued', claimed_at = null, reason = 'window_closed', due_at = now(),
           template_id = (select st.template_id from public.flow_steps st where st.id = s.step_id), updated_at = now()
     where id = p_send;
    return jsonb_build_object('result', 'retry');
  end if;
  select * into i from public.channel_identities where id = s.identity_id;$a$],
        array[$a$           status_reason = 'meta_' || v_code, status_at = now(), updated_at = now()
     where id = s.template_id;$a$,
              $a$           status_reason = 'meta_' || v_code, status_at = now(), updated_at = now()
     where id = s.template_id;
    perform public._engine_template_error(s.template_id, v_code, r.flow_id);$a$],
        array[$a$    update public.flow_sends set state = 'failed', updated_at = now() where id = p_send;
    perform public._engine_run_log(s.run_id, s.step_id, 'failed', coalesce('meta_' || v_code, 'failed'));
    perform public._engine_send_done(p_send);
    return jsonb_build_object('result', 'failed');$a$,
              $a$    -- (engine_safety) Meta's marketing limit and the person's marketing opt-out with no fallback left: skipped.
    update public.flow_sends set state = case when v_code in (131049, 131050) then 'skipped' else 'failed' end,
           reason = case v_code when 131049 then 'marketing_limit' when 131050 then 'meta_opt_out'
                                else coalesce('meta_' || v_code, 'failed') end, updated_at = now()
     where id = p_send;
    perform public._engine_run_log(s.run_id, s.step_id, case when v_code in (131049, 131050) then 'skip' else 'failed' end,
                                   case v_code when 131049 then 'marketing_limit' when 131050 then 'meta_opt_out'
                                               else coalesce('meta_' || v_code, 'failed') end);
    perform public._engine_send_done(p_send);
    return jsonb_build_object('result', case when v_code in (131049, 131050) then 'skipped' else 'failed' end);$a$]]),
      -- 3b. A failure Meta reports later, in a status notice.
      ('public.engine_on_status(uuid)', array[
        array[$a$    v_next := public._engine_fallback(s.id, coalesce('meta_' || m.failure_code, 'failed'));
    if v_next is not null then
      perform public._engine_dispatch(v_next, 'queue');
    end if;$a$,
              $a$    v_next := public._engine_fallback(s.id, coalesce('meta_' || m.failure_code, 'failed'));
    if v_next is not null then
      perform public._engine_dispatch(v_next, 'queue');
    else
      -- (engine_safety) No fallback left: the send ends (skipped for Meta's marketing limit and opt-out).
      update public.flow_sends set state = case when m.failure_code in ('131049', '131050') then 'skipped' else 'failed' end,
             reason = case m.failure_code when '131049' then 'marketing_limit' when '131050' then 'meta_opt_out'
                                          else left(coalesce('meta_' || m.failure_code, 'failed'), 60) end,
             updated_at = now()
       where id = s.id;
      perform public._engine_run_log(s.run_id, s.step_id,
                                     case when m.failure_code in ('131049', '131050') then 'skip' else 'failed' end,
                                     case m.failure_code when '131049' then 'marketing_limit' when '131050' then 'meta_opt_out'
                                                         else coalesce('meta_' || m.failure_code, 'failed') end);
    end if;
    if substring(coalesce(m.failure_code, '') from '^(132\d{3})$') is not null then
      perform public._engine_template_error(s.template_id, m.failure_code::int,
                                            (select x.flow_id from public.flow_runs x where x.id = s.run_id));
    end if;$a$]]),
      -- 3c. The guards: a conversation message chosen while the window was open falls to the step's template.
      ('public.engine_send_check(uuid,text)', array[
        array[$a$    t := public._engine_sendable_template(coalesce(s.template_id, st.template_id));$a$,
              $a$    -- (engine_safety) The window closed after a conversation message was chosen: the step's template.
    t := public._engine_sendable_template(coalesce(case when s.template_id = st.session_template_id then st.template_id end,
                                                   s.template_id, st.template_id));$a$]]),
      -- 3d. A guard that found no fallback for Meta's marketing limit or opt-out: skipped, not failed.
      ('public._engine_dispatch(uuid,text)', array[
        array[$a$          update public.flow_sends set state = 'failed', reason = k ->> 'reason', updated_at = now()
           where id = coalesce(v_next, p_send);
          perform public._engine_stat(s.run_id, s.step_id, 'skipped', 1, k ->> 'reason');
          perform public._engine_run_log(s.run_id, s.step_id, 'failed', k ->> 'reason');$a$,
              $a$          -- (engine_safety) Meta's marketing limit and the marketing opt-out are skips (R7), the rest fail.
          update public.flow_sends set state = case when k ->> 'reason' in ('marketing_limit', 'meta_opt_out')
                                                    then 'skipped' else 'failed' end,
                 reason = k ->> 'reason', updated_at = now()
           where id = coalesce(v_next, p_send);
          perform public._engine_stat(s.run_id, s.step_id, 'skipped', 1, k ->> 'reason');
          perform public._engine_run_log(s.run_id, s.step_id, case when k ->> 'reason' in ('marketing_limit', 'meta_opt_out')
                                                                   then 'skip' else 'failed' end, k ->> 'reason');$a$]]),
      -- 3e. Replies (decision 4).
      ('public.engine_on_reply(uuid,uuid)', array[
        array[$a$  if m.reply_payload ~ '^run:[0-9a-f-]{36}:' then
    v_run := split_part(m.reply_payload, ':', 2)::uuid;
    v_choice := split_part(m.reply_payload, ':', 3);
  end if;$a$,
              $a$  if m.reply_payload ~ '^run:[0-9a-f-]{36}:' then
    v_run := split_part(m.reply_payload, ':', 2)::uuid;
    v_choice := split_part(m.reply_payload, ':', 3);
  -- (engine_safety) The Inbox's buttons (msg:<id>:<choice>) and any other button are buttons too.
  elsif m.reply_payload ~ '^msg:' then
    v_choice := split_part(m.reply_payload, ':', 3);
  elsif m.reply_payload is not null then
    v_choice := m.reply_payload;
  end if;$a$],
        array[$a$    if v_run is not null and v_choice <> 'talk_to_someone' then$a$,
              $a$    if m.reply_payload is not null and v_choice is distinct from 'talk_to_someone' then$a$],
        array[$a$  perform public.engine_enqueue(cv.org_id, cv.contact_id, 'replied', p_message,$a$,
              $a$  if public._grow_is_stop(m.body) then
    perform public.engine_enqueue(cv.org_id, cv.contact_id, 'stop', p_message, jsonb_build_object('conversation_id', cv.id));
  end if;
  perform public.engine_enqueue(cv.org_id, cv.contact_id, 'replied', p_message,$a$]])
    ) as t(fn, pairs)
  loop
    v_def := pg_get_functiondef(f.fn::regprocedure);
    if v_def like '%(engine_safety)%' then
      continue;
    end if;
    v_new := v_def;
    pairs := f.pairs;
    for i in 1 .. array_length(pairs, 1) loop
      if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
        raise exception '% anchor % not found exactly once (engine_safety)', f.fn, i;
      end if;
      v_new := replace(v_new, pairs[i][1], pairs[i][2]);
    end loop;
    execute v_new;
  end loop;
end;
$mig$;
revoke all on function public.engine_send_result(uuid, text, text, jsonb) from public, anon, authenticated;
revoke all on function public.engine_on_status(uuid) from public, anon, authenticated;
revoke all on function public.engine_send_check(uuid, text) from public, anon, authenticated;
revoke all on function public._engine_dispatch(uuid, text) from public, anon, authenticated;
revoke all on function public.engine_on_reply(uuid, uuid) from public, anon, authenticated;
