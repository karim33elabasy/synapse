-- Growth engine part 2 (specs/017, Phase 7 / US5): existing patients, station 4 (T037, T039). Migration M5.
--   * The events of a recorded visit (research R18, FR-034): a trigger on visit_items raises service_recorded or
--     diagnosis_recorded once per visit and item, with the item, its department (the item's, else the visit's), the
--     site (where on the body), the quantity, the doctor, the branch and the visit; the run's subject is the visit
--     item, so a message can say {service_name} and {doctor_name} (_engine_values already reads a visit_item
--     subject). A visit saved again (the device soft-deletes its items and inserts them again) is deduplicated through
--     engine_seen (org, visit, item, event): a corrected visit never fires twice. An item of a visit older than 90 days
--     (the longest backfill) raises nothing: a correction of an old visit is not a new treatment. The device's own
--     diagnosis_recorded rows in events stay for the timeline (the engine already ignores them).
--   * Backfill on activation (decision 10, research R20, FR-038): engine_backfill(rule, days) (member RPC,
--     automation.manage) replays the rule's service or diagnosis for the patients who had it in the last 30, 60 or 90
--     days: one event per person (their latest), data.backfill = true and data.only_rule = the rule, so only that rule
--     acts on it, no flow goal is reached and no waiting run resumes on an old event; people the rule already acted on,
--     or with the same event still in the queue, are left out. The device asks the question before saving (count
--     first, default No) and writes its answer as rules.backfill_days with the rule switched on (offline through
--     merge_row); when the rule arrives and activate_rule accepts it, the trigger rules_engine_state_backfill replays it
--     and clears backfill_days, so pausing and switching it on again never replays twice.
--   * engine_process_queue (anchor patches, marker "(engine_station4)"): only_rule and backfill as above.
-- Live functions are patched at exact anchors read from their live definitions: an anchor not found exactly once
-- raises; a function that already carries the marker is skipped. No statement takes anything away (triggers are made
-- with create or replace).

-- 1. The data of one visit item's event (the trigger and the backfill share it).
create or replace function public._engine_visit_item_data(p_item uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_strip_nulls(jsonb_build_object(
           'item_id', vi.item_id, 'item_kind', vi.kind,
           'department_id', coalesce(ci.department_id, v.department_id),
           'site', nullif(btrim(vi.site), ''), 'qty', vi.qty,
           'doctor_id', v.doctor_id, 'branch_id', v.branch_id, 'visit_id', v.id, 'visit_item_id', vi.id,
           'subject_kind', 'visit_item', 'subject_id', vi.id, 'subject_at', v.visited_at))
    from public.visit_items vi
    join public.visits v on v.id = vi.visit_id
    left join public.catalog_items ci on ci.id = vi.item_id
   where vi.id = p_item
$$;
revoke all on function public._engine_visit_item_data(uuid) from public, anon, authenticated;

-- 2. service_recorded / diagnosis_recorded, once per visit and item.
create or replace function public._engine_visit_items_trigger()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v public.visits;
  v_key text;
begin
  if new.deleted_at is not null or new.kind not in ('service', 'diagnosis') then
    return null;
  end if;
  if tg_op = 'UPDATE' and old.deleted_at is null and old.item_id = new.item_id and old.kind = new.kind
     and old.visit_id = new.visit_id then
    return null;
  end if;
  select * into v from public.visits where id = new.visit_id;
  if v.id is null or v.deleted_at is not null or v.contact_id is null or v.visited_at < now() - interval '90 days' then
    return null;
  end if;
  v_key := case new.kind when 'service' then 'service_recorded' else 'diagnosis_recorded' end;
  insert into public.engine_seen (org_id, source_id, item_id, event_key)
  values (new.org_id, new.visit_id, new.item_id, v_key)
  on conflict do nothing;
  if not found then
    return null;
  end if;
  perform public.engine_enqueue(new.org_id, v.contact_id, v_key, new.id, public._engine_visit_item_data(new.id),
                                v.visited_at);
  return null;
end;
$$;
revoke all on function public._engine_visit_items_trigger() from public, anon, authenticated;

create or replace trigger visit_items_engine after insert or update of item_id, kind, deleted_at, visit_id
  on public.visit_items for each row execute function public._engine_visit_items_trigger();

-- 3. The backfill. _engine_backfill is the server's (no member check); engine_backfill is the member's.
create or replace function public._engine_backfill(p_rule uuid, p_days integer)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  ru public.rules;
  v_n integer;
begin
  select * into ru from public.rules where id = p_rule and deleted_at is null;
  if ru.id is null or ru.state <> 'active' or ru.activation_problem is not null
     or ru.event_key not in ('service_recorded', 'diagnosis_recorded') or ru.event_item_id is null
     or p_days not in (30, 60, 90) then
    return 0;
  end if;
  insert into public.engine_queue (org_id, contact_id, event_key, event_ref, data, occurred_at, depth)
  select ru.org_id, x.contact_id, ru.event_key, x.item_row,
         public._engine_visit_item_data(x.item_row) || jsonb_build_object('backfill', true, 'only_rule', ru.id),
         x.visited_at, 0
    from (select distinct on (v.contact_id) v.contact_id, vi.id as item_row, v.visited_at
            from public.visit_items vi
            join public.visits v on v.id = vi.visit_id
            join public.contacts c on c.id = v.contact_id
           where vi.org_id = ru.org_id and vi.item_id = ru.event_item_id and vi.deleted_at is null
             and vi.kind = case ru.event_key when 'service_recorded' then 'service' else 'diagnosis' end
             and v.deleted_at is null and v.visited_at > now() - make_interval(days => p_days)
             and c.deleted_at is null and c.lifecycle <> 'merged'
           order by v.contact_id, v.visited_at desc, vi.created_at desc) x
   where not exists (select 1 from public.rule_fires f
                      where f.rule_id = ru.id and f.contact_id = x.contact_id and f.skipped_reason is null)
     and not exists (select 1 from public.engine_queue q
                      where q.org_id = ru.org_id and q.contact_id = x.contact_id and q.event_key = ru.event_key
                        and q.processed_at is null and q.data ->> 'item_id' = ru.event_item_id::text);
  get diagnostics v_n = row_count;
  return v_n;
end;
$$;
revoke all on function public._engine_backfill(uuid, integer) from public, anon, authenticated;

create or replace function public.engine_backfill(p_rule uuid, p_days integer)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  ru public.rules;
begin
  select * into ru from public.rules where id = p_rule and deleted_at is null;
  if ru.id is null or public.my_member_id(ru.org_id) is null or not public.has_permission(ru.org_id, 'automation.manage') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_days not in (30, 60, 90) or ru.event_key not in ('service_recorded', 'diagnosis_recorded') or ru.event_item_id is null then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  if ru.state <> 'active' or ru.activation_problem is not null then
    raise exception 'rule_not_active' using errcode = 'P0001';
  end if;
  return public._engine_backfill(p_rule, p_days);
end;
$$;
revoke all on function public.engine_backfill(uuid, integer) from public, anon;
grant execute on function public.engine_backfill(uuid, integer) to authenticated;

-- 4. The device's answer (rules.backfill_days) is replayed once the rule is accepted, then cleared. This trigger
--    runs after rules_engine_state (triggers fire by name), so activate_rule has already accepted or refused it.
create or replace function public._engine_rules_backfill_trigger()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public._engine_backfill(new.id, new.backfill_days);
  update public.rules set backfill_days = null, updated_at = now() where id = new.id and backfill_days is not null;
  return null;
end;
$$;
revoke all on function public._engine_rules_backfill_trigger() from public, anon, authenticated;

create or replace trigger rules_engine_state_backfill after insert or update of state, backfill_days on public.rules
  for each row when (new.backfill_days is not null and new.state = 'active')
  execute function public._engine_rules_backfill_trigger();

-- 5. engine_process_queue: a backfilled event acts only through its rule and never reaches a goal or resumes a wait.
do $mig$
declare
  f record;
  v_def text;
  v_new text;
  pairs text[];
begin
  for f in
    select * from (values
      ('public.engine_process_queue(integer,uuid)', array[
        array[$a$       where x.contact_id = q.contact_id and x.status in ('active', 'waiting') and f.goal_event = q.event_key$a$,
              $a$       where x.contact_id = q.contact_id and x.status in ('active', 'waiting') and f.goal_event = q.event_key
         -- (engine_station4) an event replayed by a backfill is history: it reaches no goal.
         and coalesce(q.data ->> 'backfill', 'false') <> 'true'$a$],
        array[$a$     where contact_id = q.contact_id and status = 'waiting' and waiting_for = q.event_key;$a$,
              $a$     where contact_id = q.contact_id and status = 'waiting' and waiting_for = q.event_key
       and coalesce(q.data ->> 'backfill', 'false') <> 'true';$a$],
        array[$a$         and (x.event_item_id is null or x.event_item_id::text = q.data ->> 'item_id')$a$,
              $a$         and (x.event_item_id is null or x.event_item_id::text = q.data ->> 'item_id')
         and (q.data ->> 'only_rule' is null or x.id::text = q.data ->> 'only_rule')$a$]])
    ) as t(fn, pairs)
  loop
    v_def := pg_get_functiondef(f.fn::regprocedure);
    if v_def like '%(engine_station4)%' then
      continue;
    end if;
    v_new := v_def;
    pairs := f.pairs;
    for i in 1 .. array_length(pairs, 1) loop
      if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
        raise exception '% anchor % not found exactly once (engine_station4)', f.fn, i;
      end if;
      v_new := replace(v_new, pairs[i][1], pairs[i][2]);
    end loop;
    execute v_new;
  end loop;
end;
$mig$;
revoke all on function public.engine_process_queue(integer, uuid) from public, anon, authenticated;
