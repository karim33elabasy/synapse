-- Doctor absence (specs/011, US2, M5): a substitute covers a booking in place.
--
-- `appointments.covered_for_doctor_id` and `queue_tickets.covered_for_doctor_id` keep the absent
-- doctor when a substitute sees his patient at the same date, time, period and number: `doctor_id`
-- becomes the substitute, `covered_for_doctor_id` the absent doctor. Screens show "Dr Mona (for
-- Dr Hany)".
--
-- merge_row (exact anchors, raises when one moved):
-- - both columns are accepted;
-- - `_covered_for_guard`: on a booked or confirmed appointment (and on a waiting or called ticket)
--   a doctor change that keeps the date, time and period is refused unless the same write sets
--   `covered_for_doctor_id` to the booking's own doctor, or clears it back to that doctor
--   (`covered_for_mismatch`). A booking that is covered states its cover with every doctor change.
--
-- Slice-010 conflict detection (`_booking_conflicts_found` and the two detect triggers) keys on
-- `coalesce(covered_for_doctor_id, doctor_id)`, so a covered booking keeps its number in the absent
-- doctor's period and never clashes with the substitute's own numbers. The Dart detector
-- (`lib/features/conflicts/domain/conflict_detector.dart`) groups the same way.

alter table public.appointments add column if not exists covered_for_doctor_id uuid;
alter table public.queue_tickets add column if not exists covered_for_doctor_id uuid;

do $do$
begin
  if not exists (select 1 from pg_constraint where conname = 'appointments_covered_for_fk') then
    alter table public.appointments add constraint appointments_covered_for_fk
      foreign key (covered_for_doctor_id, org_id) references public.doctors (id, org_id);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'queue_tickets_covered_for_fk') then
    alter table public.queue_tickets add constraint queue_tickets_covered_for_fk
      foreign key (covered_for_doctor_id, org_id) references public.doctors (id, org_id);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'appointments_covered_not_self') then
    alter table public.appointments add constraint appointments_covered_not_self
      check (covered_for_doctor_id is distinct from doctor_id);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'queue_tickets_covered_not_self') then
    alter table public.queue_tickets add constraint queue_tickets_covered_not_self
      check (covered_for_doctor_id is distinct from doctor_id);
  end if;
end
$do$;

create index if not exists appointments_covered_for_fk_idx
  on public.appointments (covered_for_doctor_id, org_id) where covered_for_doctor_id is not null;
create index if not exists queue_tickets_covered_for_fk_idx
  on public.queue_tickets (covered_for_doctor_id, org_id) where covered_for_doctor_id is not null;

-- The substitute-in-place rule merge_row applies to appointments and queue tickets.
create or replace function public._covered_for_guard(p_table text, p_id uuid, p_data jsonb)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_old jsonb;
  v_owner text;
  v_new_doctor text;
  v_new_cover text;
  v_live boolean;
  v_in_place boolean;
begin
  if not (p_data ? 'doctor_id' or p_data ? 'covered_for_doctor_id') then
    return;
  end if;
  if p_table = 'appointments' then
    select to_jsonb(a) into v_old from public.appointments a where a.id = p_id;
  else
    select to_jsonb(t) into v_old from public.queue_tickets t where t.id = p_id;
  end if;
  if v_old is null then
    -- A new row: a cover, when given, must not be its own doctor (the table check says so too).
    return;
  end if;
  v_new_doctor := coalesce(nullif(p_data ->> 'doctor_id', ''), v_old ->> 'doctor_id');
  v_owner := coalesce(v_old ->> 'covered_for_doctor_id', v_old ->> 'doctor_id');

  if p_data ? 'covered_for_doctor_id' then
    v_new_cover := nullif(p_data ->> 'covered_for_doctor_id', '');
    if v_new_cover is null then
      -- Cleared: the booking goes back to the doctor it belongs to.
      if v_old ->> 'covered_for_doctor_id' is not null and v_new_doctor is distinct from v_owner then
        raise exception 'covered_for_mismatch' using errcode = 'P0001';
      end if;
    elsif v_new_cover is distinct from v_owner or v_new_doctor = v_new_cover then
      -- A cover always names the doctor the booking belongs to, and someone else sees it.
      raise exception 'covered_for_mismatch' using errcode = 'P0001';
    end if;
    return;
  end if;

  if not (p_data ? 'doctor_id') or (p_data ->> 'doctor_id') is not distinct from (v_old ->> 'doctor_id') then
    return;
  end if;
  if v_old ->> 'covered_for_doctor_id' is not null then
    -- A covered booking states its cover with every doctor change.
    raise exception 'covered_for_mismatch' using errcode = 'P0001';
  end if;
  if p_table = 'appointments' then
    v_live := (v_old ->> 'status') in ('booked', 'confirmed');
    v_in_place := not ((p_data ? 'date' and (p_data -> 'date') is distinct from (v_old -> 'date'))
                       or (p_data ? 'starts' and (p_data -> 'starts') is distinct from (v_old -> 'starts'))
                       or (p_data ? 'period_id' and (p_data -> 'period_id') is distinct from (v_old -> 'period_id')));
    if v_live and v_in_place then
      -- Another doctor at the same place is a substitute: it must say whom it covers.
      raise exception 'covered_for_mismatch' using errcode = 'P0001';
    end if;
  end if;
end;
$$;

revoke all on function public._covered_for_guard(text, uuid, jsonb) from public, anon, authenticated;

-- merge_row: accept the column on both tables and call the guard. Exact anchors.
do $do$
declare
  v_def text;
  v_new text;
  v_appt_anchor text := E'      ''extra_reason_code'', ''extra_reason_text'', ''extra_by'', ''extra_approved_by'', ''extra_approval_id'']\n';
  v_tick_anchor text := E'''in_room_at'', ''done_at'', ''deleted_at'', ''updated_at'', ''device_id'', ''late_reason'', ''booking_no'', ''miss_count'']\n';
  v_guard_anchor text := E'  if p_table = ''doctor_absences'' then\n    perform public._doctor_absence_guard(';
begin
  select pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure) into v_def;
  if position('_covered_for_guard' in v_def) > 0 then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_appt_anchor, ''))) / length(v_appt_anchor) <> 1
     or (length(v_def) - length(replace(v_def, v_tick_anchor, ''))) / length(v_tick_anchor) <> 1
     or (length(v_def) - length(replace(v_def, v_guard_anchor, ''))) / length(v_guard_anchor) <> 1 then
    raise exception 'merge_row anchor not found exactly once (covered_for)';
  end if;
  v_new := replace(v_def, v_appt_anchor,
    E'      ''extra_reason_code'', ''extra_reason_text'', ''extra_by'', ''extra_approved_by'', ''extra_approval_id'',\n'
    || E'      ''covered_for_doctor_id'']\n');
  v_new := replace(v_new, v_tick_anchor,
    E'''in_room_at'', ''done_at'', ''deleted_at'', ''updated_at'', ''device_id'', ''late_reason'', ''booking_no'', ''miss_count'',\n'
    || E'      ''covered_for_doctor_id'']\n');
  v_new := replace(v_new, v_guard_anchor,
    E'  if p_table in (''appointments'', ''queue_tickets'') then\n'
    || E'    perform public._covered_for_guard(p_table, p_id, p_data);\n'
    || E'  end if;\n\n'
    || v_guard_anchor);
  execute v_new;
end
$do$;

-- Conflict detection keys on the doctor the booking belongs to. Exact anchors on the live text.
do $do$
declare
  v_def text;
  v_anchor text := E'    where a.org_id = p_org and a.doctor_id = p_doctor and a.branch_id = p_branch and a.date = p_date\n';
begin
  select pg_get_functiondef('public._booking_conflicts_found(uuid,uuid,uuid,date)'::regprocedure) into v_def;
  if position('covered_for_doctor_id' in v_def) > 0 then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception '_booking_conflicts_found anchor not found exactly once';
  end if;
  execute replace(v_def, v_anchor,
    E'    where a.org_id = p_org and coalesce(a.covered_for_doctor_id, a.doctor_id) = p_doctor\n'
    || E'      and a.branch_id = p_branch and a.date = p_date\n');
end
$do$;

do $do$
declare
  v_def text;
  v_anchor text := E'  for k in select distinct org_id, doctor_id, branch_id, date from n where date >= current_date - 1 loop\n';
begin
  select pg_get_functiondef('public._appointments_detect_insert()'::regprocedure) into v_def;
  if position('covered_for_doctor_id' in v_def) > 0 then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception '_appointments_detect_insert anchor not found exactly once';
  end if;
  execute replace(v_def, v_anchor,
    E'  for k in select distinct org_id, coalesce(covered_for_doctor_id, doctor_id) as doctor_id, branch_id, date\n'
    || E'           from n where date >= current_date - 1 loop\n');
end
$do$;

do $do$
declare
  v_def text;
  v_anchor text := E'    select org_id, doctor_id, branch_id, date from n\n    union\n    select org_id, doctor_id, branch_id, date from o\n';
begin
  select pg_get_functiondef('public._appointments_detect_update()'::regprocedure) into v_def;
  if position('covered_for_doctor_id' in v_def) > 0 then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception '_appointments_detect_update anchor not found exactly once';
  end if;
  -- Both the doctor the booking belongs to and the one seeing it are re-checked, so a cover that
  -- starts or ends closes the conflicts it leaves behind.
  execute replace(v_def, v_anchor,
    E'    select org_id, coalesce(covered_for_doctor_id, doctor_id), branch_id, date from n\n'
    || E'    union\n    select org_id, coalesce(covered_for_doctor_id, doctor_id), branch_id, date from o\n'
    || E'    union\n    select org_id, doctor_id, branch_id, date from n\n'
    || E'    union\n    select org_id, doctor_id, branch_id, date from o\n');
end
$do$;
