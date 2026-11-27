-- Phase 2, part 2 of 20270220100000_scheduling_model (MAIN SESSION: it drops and re-adds constraints and an index).
--
-- * booking_policy_settings: a specialty or doctor value may carry a branch (spec 010 FR-002: "per branch"); the four
--   new keys (estimate_times, walk_in_cutoff_min, confirm_bookings, attendance_check) are accepted; the old unique
--   index (level, coalesce(branch, specialty, doctor)) is replaced by booking_policy_settings_live_scope, already
--   created by the first part.
-- * audit_log: the actions `visit_recorded_late` (a visit recorded for a past day, written by the server trigger
--   appointments_past_day_note) and `doctor_arrived` (the desk's attendance card) and `charge_rule_changed`.
-- Until this runs: such policy writes are refused by the old CHECK (the app says so and nothing changes), and the
-- server writes no audit row for a past-day visit (the visit itself is kept). Safe to run again.

alter table public.booking_policy_settings drop constraint if exists booking_policy_settings_scope;
alter table public.booking_policy_settings add constraint booking_policy_settings_scope check (
  (level = 'institution' and branch_id is null and department_id is null and doctor_id is null)
  or (level = 'branch' and branch_id is not null and department_id is null and doctor_id is null)
  or (level = 'department' and department_id is not null and doctor_id is null)
  or (level = 'doctor' and doctor_id is not null and department_id is null));

alter table public.booking_policy_settings drop constraint if exists booking_policy_settings_key_check;
alter table public.booking_policy_settings add constraint booking_policy_settings_key_check check (key in (
  'policy', 'slot_minutes', 'period_max', 'allow_over', 'over_max', 'late_after_min', 'follow_up_days', 'queue_rule',
  'walk_ins_between', 'work_mode', 'wait_limit_min', 'estimate_times', 'walk_in_cutoff_min', 'confirm_bookings',
  'attendance_check'));

drop index if exists public.booking_policy_settings_live_key;

do $mig$
declare
  v_def text;
  v_vals text[];
  v_add text[];
  c record;
begin
  for c in select * from (values
      ('audit_log_action_check', 'action', array['visit_recorded_late', 'doctor_arrived', 'charge_rule_changed']))
      as x(conname, col, adds)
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
      raise exception '% has an unexpected shape (scheduling)', c.conname;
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
