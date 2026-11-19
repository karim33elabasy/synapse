-- Doctor absence (specs/011, US5, M9): no new arrival for a doctor who is absent at that time.
--
-- `_arrivals_stopped` (20261126100002) only looked at a closed day and the clinic's "when closed"
-- rule, so a booked patient of an absent doctor could still be marked Arrived (research §0, bug
-- "arrival of an absent doctor's patient"). It now first checks the day row: `absent` for the whole
-- day, or with the arrival's clinic time inside `from_min`–`to_min`, refuses the arrival
-- (`arrivals_stopped`) whatever the rule. As before:
--  * the triggers that call it run on a booked/confirmed -> arrived update and on a NEW ticket of
--    a booking still booked or confirmed, so a ticket that already exists is never refused;
--  * an arrival made on its PC before the day became absent (its field time earlier than
--    `blocked_since`) passes, so an offline PC's earlier arrival still lands;
--  * urgent visits pass (the triggers skip them before calling this function).
-- A booking a substitute covers names the substitute as `doctor_id`, so it is not refused.
-- The app mirrors this in `DayStatusRules.canAddArrival` and the queue's arrival check.
--
-- Patched by exact anchors on the live definition; raises when an anchor is not found once.

do $do$
declare
  v_def text;
  v_decl constant text := E'  v_set timestamptz;\nbegin\n';
  v_body constant text := E'  select o.settings ->> ''when_closed'' into v_rule from public.organizations o where o.id = p_org;\n';
  v_new_decl constant text := E'  v_set timestamptz;\n  v_min integer;\nbegin\n';
  v_absent constant text :=
       E'  -- specs/011 US5: a doctor absent at the arrival''s time takes no arrival, whatever the rule.\n'
    || E'  select * into v_s from public.doctor_day_status s\n'
    || E'  where s.org_id = p_org and s.branch_id = p_branch and s.doctor_id = p_doctor\n'
    || E'    and s.date = p_date and s.deleted_at is null\n'
    || E'  limit 1;\n'
    || E'  if v_s.id is not null and v_s.status = ''absent'' then\n'
    || E'    select (extract(hour from (coalesce(p_made, now()) at time zone coalesce(o.timezone, ''UTC''))) * 60\n'
    || E'            + extract(minute from (coalesce(p_made, now()) at time zone coalesce(o.timezone, ''UTC''))))::integer\n'
    || E'      into v_min from public.organizations o where o.id = p_org;\n'
    || E'    v_set := coalesce(v_s.blocked_since, nullif(v_s.field_times ->> ''status'', '''')::timestamptz, v_s.updated_at);\n'
    || E'    if (v_s.from_min is null or v_s.to_min is null or (v_min >= v_s.from_min and v_min < v_s.to_min))\n'
    || E'       and coalesce(p_made, now()) >= v_set then\n'
    || E'      return true;\n'
    || E'    end if;\n'
    || E'  end if;\n';
begin
  select pg_get_functiondef('public._arrivals_stopped(uuid,uuid,uuid,date,timestamptz)'::regprocedure)
    into v_def;
  if position('specs/011 US5' in v_def) > 0 then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_decl, ''))) / length(v_decl) <> 1
     or (length(v_def) - length(replace(v_def, v_body, ''))) / length(v_body) <> 1 then
    raise exception '_arrivals_stopped anchor not found exactly once';
  end if;
  v_def := replace(v_def, v_decl, v_new_decl);
  v_def := replace(v_def, v_body, v_absent || v_body);
  execute v_def;
end
$do$;

revoke all on function public._arrivals_stopped(uuid, uuid, uuid, date, timestamptz)
  from public, anon, authenticated;
