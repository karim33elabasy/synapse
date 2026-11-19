-- Doctor absence (specs/011, US4, M8): late arrival or leaving early on any day.
--
-- The shift change itself lives on the day row (`doctor_day_status.start_min` / `ends_min`, M2).
-- The bookings it lists for a decision (past the end, or beyond the shortened capacity) and its
-- "starts at 7 pm" calls need a parent the decisions and call items can name, like an absence's.
-- So `doctor_absences` gains `kind`: `absence` (as before) or `shift`, one record per doctor,
-- branch and day (a deterministic id on the device), with no `absent` day rows of its own.
--
--  * `doctor_absences.kind` text, default `absence`, check `absence | shift`; immutable once
--    written (added to `_doctor_absence_guard`'s list).
--  * merge_row whitelists `kind` for doctor_absences.
--  * audit_log action `doctor_shift_changed` (the PC writes one per late / leaving-early save).
--  History rows (`events`) need no server change: `doctor_shift_changed` per affected patient.
--
-- Every patch of a live function is by an exact anchor on its pg_get_functiondef text and raises
-- when the anchor is not found exactly once.

alter table public.doctor_absences add column if not exists kind text not null default 'absence';

do $do$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.doctor_absences'::regclass and conname = 'doctor_absences_kind'
  ) then
    alter table public.doctor_absences
      add constraint doctor_absences_kind check (kind in ('absence', 'shift'));
  end if;
end
$do$;

-- merge_row: `kind` is a column of doctor_absences.
do $do$
declare
  v_def text;
  v_anchor text := E'      ''state'', ''ended_at'', ''ended_reason'', ''deleted_at'', ''updated_at'', ''device_id'']\n';
begin
  select pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure) into v_def;
  if position(E'''ended_reason'', ''kind''' in v_def) > 0 then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'merge_row anchor not found exactly once (doctor_absences kind)';
  end if;
  execute replace(v_def, v_anchor,
    E'      ''state'', ''ended_at'', ''ended_reason'', ''kind'', ''deleted_at'', ''updated_at'', ''device_id'']\n');
end
$do$;

-- _doctor_absence_guard: `kind` never changes after the record is written.
do $do$
declare
  v_def text;
  v_anchor text := $a$array['doctor_id', 'branch_ids', 'from_min', 'to_min', 'period_id', 'reason_code']$a$;
begin
  select pg_get_functiondef('public._doctor_absence_guard(uuid,uuid,uuid,jsonb,timestamptz)'::regprocedure)
    into v_def;
  if position($a$'reason_code', 'kind']$a$ in v_def) > 0 then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception '_doctor_absence_guard anchor not found exactly once';
  end if;
  execute replace(v_def, v_anchor,
    $a$array['doctor_id', 'branch_ids', 'from_min', 'to_min', 'period_id', 'reason_code', 'kind']$a$);
end
$do$;

-- audit_log: the action doctor_shift_changed, added to the live check.
do $do$
declare
  v_vals text[];
begin
  select array_agg(m[1]) into v_vals
  from pg_constraint c,
       regexp_matches(pg_get_constraintdef(c.oid), '''([^'']+)''::text', 'g') as m
  where c.conrelid = 'public.audit_log'::regclass and c.conname = 'audit_log_action_check';
  if v_vals is null or array_length(v_vals, 1) < 10 then
    -- The check is written as one array literal ('{a,b}'::text[]).
    select string_to_array(substring(pg_get_constraintdef(c.oid) from '''\{([^}]*)\}'''), ',') into v_vals
    from pg_constraint c
    where c.conrelid = 'public.audit_log'::regclass and c.conname = 'audit_log_action_check';
  end if;
  if v_vals is null or array_length(v_vals, 1) < 10 then
    raise exception 'audit_log_action_check not readable';
  end if;
  if not ('doctor_shift_changed' = any (v_vals)) then
    v_vals := v_vals || array['doctor_shift_changed'];
    alter table public.audit_log drop constraint audit_log_action_check;
    execute format('alter table public.audit_log add constraint audit_log_action_check check (action = any (%L::text[]))', v_vals);
  end if;
end
$do$;
