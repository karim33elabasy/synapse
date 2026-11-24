-- Growth engine part 2 (specs/017, Phase 6 / US3): rules (T034, T035, T036).
--   * The two rule actions M2 left open (T036):
--       set_score: a hand-style rating of the person's latest conversation, source "manual", named after the rule
--         (conversation_ratings row with reason "rule:<name>" and no member; the conversation's rating, source and
--         time; the temperature worked out again; score_changed raised). M6 (the AI rating) reads the same row and
--         the same columns: a manual rating holds, so the AI never overwrites it.
--       notify: a bell note for a role or a member. The app has no server-side bell table: the bell (AlertsRepo) is
--         fed on each PC by bridges reading synced rows, so the note is an `events` row "engine_notify" (synced to the
--         clinic's members; the engine and the timeline ignore the key) that the app's EngineNotifyAlertsBridge turns
--         into a bell alert for the member named, or for every member of the role named.
--     The flow step "notify" (engine_advance) now writes the same note; a test run still only logs "would notify".
--     activate_rule refuses a set_score without a grade and a notify that names no role or member of the clinic.
--   * rule_preview_conditions (T034): "How many would this affect?" of the rule editor counts the conditions being
--     edited (not yet saved or uploaded): who matches now, the rule's fires of the last 30 days, WhatsApp states and
--     permission. rule_preview / flow_preview stay as they are (the coach's "who would enter" uses flow_preview).
--   * engine_enter_many (T035): "Enter into a flow…" for a selection of the patients list, by a member with
--     automation.manage or inbox.reply (engine_enter's own check, per person); more than 20 people need a reason;
--     at most 500; one audit_log row "flow_entered_by_hand" with the counts. The daily entry cap of the flow still
--     applies: people over it wait for the next night (engine_enter's spill-over).
-- Live functions are patched at exact anchors read from their live definitions: an anchor not found exactly once
-- raises; a function that already carries the marker "(engine_rules_actions)" is skipped. The audit log's check is
-- rebuilt from its live list with one more action (its constraint is dropped and added again in the same statement
-- block, as M1 does); nothing else is taken away.

-- 1. The audit log learns "flow_entered_by_hand" (read the live list and add to it, like M1 section 8).
do $mig$
declare
  v_def text;
  v_vals text[];
begin
  select pg_get_constraintdef(oid) into v_def from pg_constraint
   where conrelid = 'public.audit_log'::regclass and conname = 'audit_log_action_check';
  if v_def is null then
    raise exception 'audit_log_action_check not found (engine_rules_actions)';
  end if;
  if v_def ~ '''\{' then
    v_vals := string_to_array(substring(v_def from '''\{([^}]*)\}'''), ',');
  else
    select array_agg(m[1]) into v_vals from regexp_matches(v_def, '''([^'']+)''::text', 'g') as m;
  end if;
  if v_vals is null or cardinality(v_vals) = 0 then
    raise exception 'audit_log_action_check has an unexpected shape (engine_rules_actions)';
  end if;
  if 'flow_entered_by_hand' = any (v_vals) then
    return;
  end if;
  alter table public.audit_log drop constraint audit_log_action_check;
  execute format('alter table public.audit_log add constraint audit_log_action_check check (action = any (%L::text[]))',
                 v_vals || array['flow_entered_by_hand']);
end;
$mig$;

-- 2. A bell note for a role or a member (rule action and flow step "notify"). Returns the events row's id, or null
--    when neither the role nor the member belongs to the clinic (nothing is written).
create or replace function public._engine_notify(p_org uuid, p_contact uuid, p_role uuid, p_member uuid,
                                                 p_text_en text, p_text_ar text, p_from_kind text, p_from_id uuid,
                                                 p_from_en text, p_from_ar text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid := gen_random_uuid();
  v_role uuid;
  v_member uuid;
begin
  select x.id into v_role from public.roles x where x.id = p_role and x.org_id = p_org;
  select x.id into v_member from public.members x where x.id = p_member and x.org_id = p_org and x.is_active;
  if v_role is null and v_member is null then
    return null;
  end if;
  insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, data, source)
  values (v_id, p_org, p_contact, 'engine_notify', now(),
          jsonb_strip_nulls(jsonb_build_object(
            'role_id', v_role, 'member_id', v_member,
            'text_en', nullif(left(btrim(coalesce(p_text_en, '')), 300), ''),
            'text_ar', nullif(left(btrim(coalesce(p_text_ar, '')), 300), ''),
            'from_kind', p_from_kind, 'from_id', p_from_id,
            'from_en', nullif(left(btrim(coalesce(p_from_en, '')), 120), ''),
            'from_ar', nullif(left(btrim(coalesce(p_from_ar, '')), 120), ''))),
          'server');
  return v_id;
end;
$$;
revoke all on function public._engine_notify(uuid, uuid, uuid, uuid, text, text, text, uuid, text, text)
  from public, anon, authenticated;

-- 3. A rule's rating of the person's latest conversation ("Set the rating", hand-style). False when the person has
--    no conversation or the grade is unknown (the action is then not counted).
create or replace function public._engine_set_score(p_org uuid, p_contact uuid, p_grade text, p_rule uuid, p_name text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  cv public.conversations;
begin
  if coalesce(p_grade, '') not in ('hot', 'warm', 'cold') then
    return false;
  end if;
  select * into cv from public.conversations x
   where x.org_id = p_org and x.contact_id = p_contact and x.deleted_at is null
   order by x.last_message_at desc nulls last, x.created_at desc
   limit 1
   for update;
  if cv.id is null then
    return false;
  end if;
  insert into public.conversation_ratings (org_id, conversation_id, contact_id, source, grade, reason, upto_at, at)
  values (p_org, cv.id, p_contact, 'manual', p_grade,
          left('rule:' || coalesce(nullif(btrim(p_name), ''), p_rule::text), 200), cv.last_message_at, now());
  update public.conversations set rating = p_grade, rating_source = 'manual', rating_at = now(), rating_checked = true,
         needs_rating = false, new_since_rating = 0, rated_upto_at = coalesce(last_message_at, now()), updated_at = now()
   where id = cv.id;
  perform public.set_temperature(p_contact);
  perform public.engine_enqueue(p_org, p_contact, 'score_changed', cv.id,
                                jsonb_build_object('grade', p_grade, 'source', 'manual', 'rule_id', p_rule));
  return true;
end;
$$;
revoke all on function public._engine_set_score(uuid, uuid, text, uuid, text) from public, anon, authenticated;

-- 4. The live functions: rule actions, the flow step "notify", and activation's checks of the two actions.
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
      ('public._engine_rule_actions(public.rules,uuid,bigint,jsonb)', array[
        array[$a$        else
          continue;
      end case;$a$,
              $a$        -- (engine_rules_actions) a hand-style rating named after the rule; a bell note for a role or member.
        when 'set_score' then
          if not public._engine_set_score(p_rule.org_id, p_contact, a ->> 'grade', p_rule.id,
                                          coalesce(p_rule.name_en, p_rule.name_ar, p_rule.key)) then
            continue;
          end if;
        when 'notify' then
          if public._engine_notify(p_rule.org_id, p_contact, nullif(a ->> 'role_id', '')::uuid,
                                   nullif(a ->> 'member_id', '')::uuid, a ->> 'text_en', a ->> 'text_ar', 'rule',
                                   p_rule.id, coalesce(p_rule.name_en, p_rule.key), p_rule.name_ar) is null then
            continue;
          end if;
        else
          continue;
      end case;$a$]]),
      ('public.engine_advance(integer,uuid)', array[
        array[$a$                   'step_id', st.id, 'would', 'notify')) where id = r.id;
        end if;$a$,
              $a$                   'step_id', st.id, 'would', 'notify')) where id = r.id;
        else
          -- (engine_rules_actions) the bell note of the step.
          perform public._engine_notify(r.org_id, r.contact_id, st.notify_role_id, st.notify_member_id,
                                        st.notify_text_en, st.notify_text_ar, 'flow', f.id,
                                        coalesce(f.name_en, f.key), f.name_ar);
        end if;$a$]]),
      ('public.activate_rule(uuid)', array[
        array[$a$f.deleted_at is null)) then$a$,
              $a$f.deleted_at is null))
         -- (engine_rules_actions) a rating needs its grade; a note needs a role or a member of the clinic.
         or (a ->> 'type' = 'set_score' and coalesce(a ->> 'grade', '') not in ('hot', 'warm', 'cold'))
         or (a ->> 'type' = 'notify'
             and not exists (select 1 from public.roles x where x.id::text = a ->> 'role_id' and x.org_id = ru.org_id)
             and not exists (select 1 from public.members x where x.id::text = a ->> 'member_id'
                               and x.org_id = ru.org_id and x.is_active)) then$a$]])
    ) as t(fn, pairs)
  loop
    v_def := pg_get_functiondef(f.fn::regprocedure);
    if v_def like '%(engine_rules_actions)%' then
      continue;
    end if;
    v_new := v_def;
    pairs := f.pairs;
    for i in 1 .. array_length(pairs, 1) loop
      if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
        raise exception '% anchor % not found exactly once (engine_rules_actions)', f.fn, i;
      end if;
      v_new := replace(v_new, pairs[i][1], pairs[i][2]);
    end loop;
    execute v_new;
  end loop;
end;
$mig$;
revoke all on function public._engine_rule_actions(public.rules, uuid, bigint, jsonb) from public, anon, authenticated;
revoke all on function public.engine_advance(integer, uuid) from public, anon, authenticated;
revoke all on function public.activate_rule(uuid) from public, anon, authenticated;

-- 5. "How many would this affect?" for the conditions being edited (automation.view, online).
create or replace function public.rule_preview_conditions(p_org uuid, p_conditions jsonb, p_rule uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_ids uuid[];
  v_tree jsonb := coalesce(p_conditions, '{"all": []}'::jsonb);
begin
  if p_org is null or public.my_member_id(p_org) is null or not public.has_permission(p_org, 'automation.view') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if jsonb_typeof(v_tree) <> 'object' or not public._engine_tree_ok(v_tree) then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  select coalesce(array_agg(x.id), '{}'::uuid[]) into v_ids
    from (select c.id from public.contacts c
           where c.org_id = p_org and c.deleted_at is null and c.lifecycle not in ('merged', 'archived')
           order by c.updated_at desc limit 20000) x
   where public.engine_condition(x.id, v_tree, '{}'::jsonb);
  return jsonb_build_object('now', cardinality(v_ids),
    'last_30', (select count(*) from public.rule_fires f join public.rules r on r.id = f.rule_id
                 where f.rule_id = p_rule and r.org_id = p_org and f.skipped_reason is null
                   and f.at > now() - interval '30 days'),
    'whatsapp', public._engine_wa_mix(v_ids));
end;
$$;
revoke all on function public.rule_preview_conditions(uuid, jsonb, uuid) from public, anon;
grant execute on function public.rule_preview_conditions(uuid, jsonb, uuid) to authenticated;

-- 6. "Enter into a flow…" for a selection of people (patients list).
create or replace function public.engine_enter_many(p_flow uuid, p_contacts uuid[], p_reason text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  f public.flows;
  v_member uuid;
  v_ids uuid[];
  v_id uuid;
  v_res jsonb;
  v_entered int := 0;
  v_waiting int := 0;
  v_skipped int := 0;
  v_reasons jsonb := '{}'::jsonb;
  v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
  k text;
begin
  select * into f from public.flows where id = p_flow and deleted_at is null;
  if f.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_member := public.my_member_id(f.org_id);
  if v_member is null
     or not (public.has_permission(f.org_id, 'automation.manage') or public.has_permission(f.org_id, 'inbox.reply')) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  select coalesce(array_agg(distinct x), '{}'::uuid[]) into v_ids from unnest(p_contacts) x where x is not null;
  if cardinality(v_ids) = 0 then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if cardinality(v_ids) > 500 then
    raise exception 'too_many' using errcode = 'P0001';
  end if;
  if cardinality(v_ids) > 20 and char_length(coalesce(v_reason, '')) < 3 then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;
  foreach v_id in array v_ids loop
    begin
      v_res := public.engine_enter(f.id, v_id, 'member', null, '{}'::jsonb, false);
    exception when others then
      -- A person of another clinic or one deleted meanwhile is skipped, never an error for the whole selection.
      v_res := jsonb_build_object('result', 'skipped', 'reason', case when sqlerrm = 'not_found' then 'not_found'
                                                                       else 'error' end);
    end;
    if v_res ->> 'result' = 'entered' then
      v_entered := v_entered + 1;
    elsif v_res ->> 'result' = 'waiting' then
      v_waiting := v_waiting + 1;
    else
      v_skipped := v_skipped + 1;
      k := coalesce(v_res ->> 'reason', 'skipped');
      v_reasons := jsonb_set(v_reasons, array[k], to_jsonb(coalesce((v_reasons ->> k)::int, 0) + 1));
    end if;
  end loop;
  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, reason, diff, created_by, updated_by)
  values (f.org_id, v_member, 'flows', f.id, 'flow_entered_by_hand', left(v_reason, 300),
          jsonb_build_object('people', cardinality(v_ids), 'entered', v_entered, 'waiting', v_waiting,
                             'skipped', v_skipped, 'reasons', v_reasons),
          v_member, v_member);
  return jsonb_build_object('entered', v_entered, 'waiting', v_waiting, 'skipped', v_skipped, 'reasons', v_reasons);
end;
$$;
revoke all on function public.engine_enter_many(uuid, uuid[], text) from public, anon;
grant execute on function public.engine_enter_many(uuid, uuid[], text) to authenticated;
