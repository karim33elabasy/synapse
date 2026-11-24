-- Growth engine part 2 (specs/017, Phase 4 / US1): what the flow screens need from the server.
--   * flow_runs.send_log: the person's skipped, expired and failed sends of a run with their reason (the profile's
--     timeline, ui-contract "Profile"); test runs write the same lines into test_log (the test run sheet).
--   * Test runs (decision 5, R16) never touch the real person: a live test run no longer blocks a real entry into
--     the same flow (the unique live run per flow is split into a real and a test index), the test number's
--     conversation is never linked to the real person, a Meta error of a test send marks nothing on the person, and
--     a test run's own button and reply count in its branches. engine_test_flow starts one (wa-templates test_flow);
--     engine_stop_test stops one (the sheet's "Stop test").
--   * Money "after the flow" (decision 9): a payment, deposit or refund adds its amount to flow_step_stats.paid_minor
--     of every flow the person entered in the 120 days before it, on the day of entry (first step of the version).
-- Live functions are patched at exact anchors read from their live definitions: an anchor not found exactly once
-- raises; a function already patched is skipped. The only drop is the unique index flow_runs_live_flow_key, replaced
-- in the same transaction by two narrower unique indexes; nothing is deleted.

-- 1. The log of skipped, expired and failed sends of a run (last 30 lines), synced with the run.
alter table public.flow_runs add column if not exists send_log jsonb not null default '[]'::jsonb;
do $do$
begin
  if not exists (select 1 from pg_constraint where conname = 'flow_runs_send_log_array') then
    alter table public.flow_runs add constraint flow_runs_send_log_array check (jsonb_typeof(send_log) = 'array');
  end if;
end
$do$;

-- 2. One live real run per flow and person, and one live test run per flow and person, kept apart.
create unique index if not exists flow_runs_live_flow_real_key on public.flow_runs (flow_id, contact_id)
  where status in ('active', 'waiting') and not is_test;
create unique index if not exists flow_runs_live_flow_test_key on public.flow_runs (flow_id, contact_id)
  where status in ('active', 'waiting') and is_test;
drop index if exists public.flow_runs_live_flow_key;

-- 3. A line of the run's log: send_log for a real run, test_log for a test run.
create or replace function public._engine_run_log(p_run uuid, p_step uuid, p_result text, p_reason text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_line jsonb := jsonb_build_object('at', now(), 'step_id', p_step, 'result', left(coalesce(p_result, ''), 20),
                                     'reason', left(coalesce(p_reason, ''), 60));
begin
  update public.flow_runs r
     set send_log = case when r.is_test then r.send_log
                         else (select coalesce(jsonb_agg(x.e order by x.n), '[]'::jsonb)
                                 from jsonb_array_elements(r.send_log || jsonb_build_array(v_line)) with ordinality x(e, n)
                                where x.n > jsonb_array_length(r.send_log) + 1 - 30) end,
         test_log = case when r.is_test then r.test_log || jsonb_build_array(v_line) else r.test_log end,
         updated_at = now()
   where r.id = p_run;
end;
$$;
revoke all on function public._engine_run_log(uuid, uuid, text, text) from public, anon, authenticated;

-- 4. Anchor patches of the live engine functions.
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
      ('public._engine_dispatch(uuid,text)', '_engine_run_log', array[
        array[$a$        perform public._engine_stat(s.run_id, s.step_id, case when k ->> 'result' = 'skip' then 'skipped' else 'expired' end,
                                    1, k ->> 'reason');$a$,
              $a$        perform public._engine_stat(s.run_id, s.step_id, case when k ->> 'result' = 'skip' then 'skipped' else 'expired' end,
                                    1, k ->> 'reason');
        perform public._engine_run_log(s.run_id, s.step_id, k ->> 'result', k ->> 'reason');$a$],
        array[$a$          perform public._engine_stat(s.run_id, s.step_id, 'skipped', 1, k ->> 'reason');
          perform public._engine_send_done(coalesce(v_next, p_send));$a$,
              $a$          perform public._engine_stat(s.run_id, s.step_id, 'skipped', 1, k ->> 'reason');
          perform public._engine_run_log(s.run_id, s.step_id, 'failed', k ->> 'reason');
          perform public._engine_send_done(coalesce(v_next, p_send));$a$]]),
      ('public.engine_send_result(uuid,text,text,jsonb)', '_engine_run_log', array[
        array[$a$    cv := public._engine_conversation(s.org_id, s.contact_id, v_address);$a$,
              $a$    -- A test send goes to the clinic's test number, whose conversation is never linked to the real person.
    cv := public._engine_conversation(s.org_id, case when s.is_test then null else s.contact_id end, v_address);$a$],
        array[$a$    update public.channel_identities set marketing_held_until = now() + interval '24 hours', updated_at = now()
     where id = s.identity_id;$a$,
              $a$    update public.channel_identities set marketing_held_until = now() + interval '24 hours', updated_at = now()
     where id = s.identity_id and not s.is_test;$a$],
        array[$a$    update public.channel_identities set permission_source = 'meta_opt_out', permission_at = now(), updated_at = now()
     where id = s.identity_id;$a$,
              $a$    update public.channel_identities set permission_source = 'meta_opt_out', permission_at = now(), updated_at = now()
     where id = s.identity_id and not s.is_test;$a$],
        array[$a$           wa_state_by = case when undeliverable_count + 1 >= 2 then 'failures' else wa_state_by end, updated_at = now()
     where id = s.identity_id;$a$,
              $a$           wa_state_by = case when undeliverable_count + 1 >= 2 then 'failures' else wa_state_by end, updated_at = now()
     where id = s.identity_id and not s.is_test;$a$],
        array[$a$    update public.flow_sends set state = 'failed', updated_at = now() where id = p_send;
    perform public._engine_send_done(p_send);
    return jsonb_build_object('result', 'failed');$a$,
              $a$    update public.flow_sends set state = 'failed', updated_at = now() where id = p_send;
    perform public._engine_run_log(s.run_id, s.step_id, 'failed', coalesce('meta_' || v_code, 'failed'));
    perform public._engine_send_done(p_send);
    return jsonb_build_object('result', 'failed');$a$]]),
      ('public.engine_enter(uuid,uuid,text,uuid,jsonb,boolean)', 'and not r.is_test) then
      return jsonb_build_object(''result'', ''skipped'', ''reason'', ''already_inside'')', array[
        array[$a$    if exists (select 1 from public.flow_runs r where r.flow_id = f.id and r.contact_id = c.id
               and r.status in ('active', 'waiting')) then
      return jsonb_build_object('result', 'skipped', 'reason', 'already_inside');$a$,
              $a$    if exists (select 1 from public.flow_runs r where r.flow_id = f.id and r.contact_id = c.id
               and r.status in ('active', 'waiting') and not r.is_test) then
      return jsonb_build_object('result', 'skipped', 'reason', 'already_inside');$a$]]),
      ('public.engine_condition(uuid,jsonb,jsonb)', 'cv.id in (select o.conversation_id', array[
        array[$a$                                 where cv.contact_id = p_contact and m.direction = 'in' and m.occurred_at >= v_since)$a$,
              $a$                                 where (cv.contact_id = p_contact
                                        or (v_run is not null and cv.id in (select o.conversation_id from public.messages o
                                                                             where o.run_id = v_run)))
                                   and m.direction = 'in' and m.occurred_at >= v_since)$a$],
        array[$a$                                where cv.contact_id = p_contact and m.direction = 'in' and m.reply_payload is not null$a$,
              $a$                                where (cv.contact_id = p_contact
                                       or (v_run is not null and cv.id in (select o.conversation_id from public.messages o
                                                                            where o.run_id = v_run)))
                                  and m.direction = 'in' and m.reply_payload is not null$a$]])
    ) as t(fn, marker, pairs)
  loop
    v_def := pg_get_functiondef(f.fn::regprocedure);
    if v_def like '%' || f.marker || '%' then
      continue;
    end if;
    v_new := v_def;
    pairs := f.pairs;
    for i in 1 .. array_length(pairs, 1) loop
      if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
        raise exception '% anchor % not found exactly once (engine_flows)', f.fn, i;
      end if;
      v_new := replace(v_new, pairs[i][1], pairs[i][2]);
    end loop;
    execute v_new;
  end loop;
end;
$mig$;
revoke all on function public._engine_dispatch(uuid, text) from public, anon, authenticated;
revoke all on function public.engine_send_result(uuid, text, text, jsonb) from public, anon, authenticated;
revoke all on function public.engine_condition(uuid, jsonb, jsonb) from public, anon, authenticated;
revoke all on function public.engine_enter(uuid, uuid, text, uuid, jsonb, boolean) from public, anon;
grant execute on function public.engine_enter(uuid, uuid, text, uuid, jsonb, boolean) to authenticated;

-- 5. "Test on my number" (wa-templates test_flow, after its automation.manage check): a test run of a version of
--    the flow, on a real person's details, sent only to the clinic's test numbers. An earlier live test run of the
--    same flow ends first (one test at a time per flow). Server only.
create or replace function public.engine_test_flow(p_member uuid, p_flow uuid, p_version uuid, p_contact uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  f public.flows;
  v_res jsonb;
  r record;
begin
  select * into f from public.flows where id = p_flow and deleted_at is null;
  if f.id is null or not exists (select 1 from public.contacts c where c.id = p_contact and c.org_id = f.org_id
                                    and c.deleted_at is null)
     or not exists (select 1 from public.members m where m.id = p_member and m.org_id = f.org_id) then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.flow_versions v where v.id = p_version and v.flow_id = f.id
                   and v.deleted_at is null and v.first_step_id is not null) then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if cardinality(public._engine_test_numbers(f.org_id)) = 0 then
    raise exception 'no_test_number' using errcode = 'P0001';
  end if;
  for r in select x.id from public.flow_runs x
            where x.flow_id = f.id and x.is_test and x.status in ('active', 'waiting')
  loop
    perform public._engine_end_run(r.id, 'stopped', 'test_replaced');
  end loop;
  v_res := public.engine_enter(f.id, p_contact, 'member', p_member, jsonb_build_object('version_id', p_version), true);
  if v_res ->> 'result' <> 'entered' then
    raise exception '%', coalesce(v_res ->> 'reason', 'invalid_input') using errcode = 'P0001';
  end if;
  update public.flow_runs set test_log = jsonb_build_array(jsonb_build_object('at', now(), 'result', 'started',
           'reason', '', 'to', (public._engine_test_numbers(f.org_id))[1]))
   where id = (v_res ->> 'run_id')::uuid;
  return jsonb_build_object('run_id', v_res ->> 'run_id', 'org_id', f.org_id);
end;
$$;
revoke all on function public.engine_test_flow(uuid, uuid, uuid, uuid) from public, anon, authenticated;

-- "Stop test" on the test run sheet: automation.manage; test runs only, no reason asked (nothing real happened).
create or replace function public.engine_stop_test(p_run uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.flow_runs;
begin
  select * into r from public.flow_runs where id = p_run;
  if r.id is null or not r.is_test or public.my_member_id(r.org_id) is null
     or not public.has_permission(r.org_id, 'automation.manage') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  perform public._engine_end_run(r.id, 'stopped', 'test_stopped');
end;
$$;
revoke all on function public.engine_stop_test(uuid) from public, anon;
grant execute on function public.engine_stop_test(uuid) to authenticated;

-- 6. Money "after the flow" (decision 9): payments, deposits and refunds of a person count for every flow they
--    entered in the 120 days before, on the day of entry, on the version's first step. Test runs and entries that
--    were skipped (care first, lower priority) do not count. A failure here never stops a payment.
create or replace function public._engine_payments_trigger()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  r record;
  v_at timestamptz := coalesce(new.paid_at, new.created_at, now());
begin
  if new.contact_id is null or new.kind not in ('payment', 'deposit', 'refund') then
    return null;
  end if;
  begin
    for r in
      select x.id, v.first_step_id from public.flow_runs x join public.flow_versions v on v.id = x.version_id
       where x.org_id = new.org_id and x.contact_id = new.contact_id and not x.is_test
         and coalesce(x.end_reason, '') not in ('care_first', 'lower_priority')
         and x.entered_at <= v_at and x.entered_at > v_at - interval '120 days'
    loop
      perform public._engine_stat(r.id, r.first_step_id, 'paid_minor', new.amount_minor);
    end loop;
  exception when others then
    null;
  end;
  return null;
end;
$$;
revoke all on function public._engine_payments_trigger() from public, anon, authenticated;
drop trigger if exists payments_engine on public.payments;
create trigger payments_engine after insert on public.payments
  for each row execute function public._engine_payments_trigger();
