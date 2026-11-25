-- Growth engine part 4 (specs/019, M1 part 2): the audit log learns the actions of the Growth routes (M2) —
-- an alert hidden, a suggestion marked, call tasks made from a suggestion, a flow's report group set, a journey's
-- lost reason. Split from M1 (20270105100000_growth_tables) because extending a check rebuilds the constraint
-- (drop and add from the live list, as 018 did); M1 and M2 have no drop and were applied on their own.
-- Apply this file right after M2: until then the M2 routes that write these audit rows fail with a check error
-- (the routes that write no audit row work). platform_audit's action check is a length only (no change needed for
-- growth_error, growth_start_set, growth_week_set, growth_thresholds_set, wa_health_failed).
-- Safe to run again: a value already in the live list is not added twice.
do $mig$
declare
  v_def text;
  v_vals text[];
  v_add text[];
  c record;
begin
  for c in select * from (values
      ('audit_log_action_check', 'action', array['growth_alert_hidden', 'growth_suggestion_marked', 'growth_tasks_made',
                                                 'flow_report_group_set', 'journey_lost_reason']),
      ('audit_log_entity_check', 'entity', array['growth_alerts', 'growth_suggestion_marks', 'flow_tasks',
                                                 'opportunities', 'flows'])) as x(conname, col, adds)
  loop
    select pg_get_constraintdef(oid) into v_def from pg_constraint
     where conrelid = 'public.audit_log'::regclass and conname = c.conname;
    if v_def is null then
      continue;
    end if;
    if v_def ~ '''\{' then
      v_vals := string_to_array(substring(v_def from '''\{([^}]*)\}'''), ',');
    else
      select array_agg(m[1]) into v_vals from regexp_matches(v_def, '''([^'']+)''::text', 'g') as m;
    end if;
    if v_vals is null or cardinality(v_vals) = 0 then
      raise exception '% has an unexpected shape (growth)', c.conname;
    end if;
    select array_agg(a) into v_add from unnest(c.adds) as a where not a = any (v_vals);
    if v_add is null then
      continue;
    end if;
    execute format('alter table public.audit_log drop constraint %I', c.conname);
    execute format('alter table public.audit_log add constraint %I check (%I = any (%L::text[]))',
                   c.conname, c.col, v_vals || v_add);
  end loop;
end;
$mig$;
