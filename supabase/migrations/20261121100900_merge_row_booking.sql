-- Slice 010 / T026: merge_row learns the booking-policy columns, room_signals and the doctor-scope,
-- overbook and queue backward-transition rules. Exact-anchor rewrite of the live function (stops if an anchor moved).
--  * booking_conflicts and booking_policy_settings are NOT whitelisted (server-written / set_booking_policy only).
--  * is_extra rule also runs when an update flips is_extra false -> true ("Keep both", FR-043).
--  * booking_mode / period_id / policy_snapshot are insert-only, except via a "move" patch that sets a new booking_no.
--  * over_max and duplicate booking_no are never refused here (offline must survive); they become conflicts.
--  * contacts: only the needs_completion flag is writable here (other contact writes go through merge_contacts).
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_new text := v_def;
  type_pairs text[][] := array[
    -- 1. declarations
    array[$a$  v_audit_decided boolean := false;
begin$a$,
          $a$  v_audit_decided boolean := false;
  v_my_doctor uuid;
  v_row_doctor uuid;
  v_old jsonb;
  v_ex_new boolean;
  v_ex_old boolean;
  v_ex_branch uuid;
  v_ex_doctor uuid;
  v_ex_appr uuid;
begin$a$],
    -- 2. column whitelists
    array[$a$    when 'doctor_booking_settings' then array['doctor_id', 'mode', 'queue_rule', 'default_minutes',
      'max_per_period', 'allow_over', 'late_after_min', 'follow_up_days', 'follow_up_mode', 'follow_up_fee',
      'follow_up_max_free', 'deleted_at', 'updated_at', 'device_id']
$a$,
          $a$    when 'room_signals' then array['branch_id', 'doctor_id', 'date', 'ready_at', 'ready_by', 'cleared_at',
      'deleted_at', 'updated_at', 'device_id']
    when 'contacts' then array['needs_completion', 'updated_at', 'device_id']
$a$],
    array[$a$'confirm_at', 'confirm_by', 'notes', 'follow_up_of', 'kind_suggested', 'deleted_at', 'updated_at',
      'device_id']$a$,
          $a$'confirm_at', 'confirm_by', 'notes', 'follow_up_of', 'kind_suggested', 'deleted_at', 'updated_at',
      'device_id', 'booking_mode', 'period_id', 'booking_no', 'policy_snapshot', 'is_extra',
      'extra_reason_code', 'extra_reason_text', 'extra_by', 'extra_approved_by', 'extra_approval_id']$a$],
    array[$a$'in_room_at', 'done_at', 'deleted_at', 'updated_at', 'device_id']$a$,
          $a$'in_room_at', 'done_at', 'deleted_at', 'updated_at', 'device_id', 'late_reason', 'booking_no']$a$],
    -- 3. permissions
    array[$a$    when p_table in ('payers', 'patient_flags') then 'settings.clinic'$a$,
          $a$    when p_table = 'room_signals' then 'room.use'
    when p_table = 'contacts' then 'patients.edit'
    when p_table in ('payers', 'patient_flags') then 'settings.clinic'$a$],
    -- 4. foreign keys
    array[$a$'contact_id', 'appointment_id', 'visit_id', 'flag_id'];$a$,
          $a$'contact_id', 'appointment_id', 'visit_id', 'flag_id', 'period_id', 'extra_approval_id'];$a$],
    array[$a$'contacts', 'appointments', 'visits', 'patient_flags'];$a$,
          $a$'contacts', 'appointments', 'visits', 'patient_flags', 'doctor_periods', 'approvals'];$a$],
    -- 5. doctor scope (room.use without appointments.manage), before the permission check
    array[$a$  if p_table = 'approvals' then
    null;
  elsif p_table = 'cash_accounts'$a$,
          $a$  if public.has_permission(v_org, 'room.use') and not public.has_permission(v_org, 'appointments.manage') then
    if p_table = 'appointments' then
      raise exception 'forbidden' using errcode = 'P0001';
    end if;
    if p_table in ('visits', 'visit_items', 'room_signals') then
      select m.doctor_id into v_my_doctor from public.members m where m.id = v_member;
      if p_table = 'visit_items' then
        select v.doctor_id into v_row_doctor from public.visits v
          where v.id = coalesce(nullif(p_data ->> 'visit_id', '')::uuid,
                                (select i.visit_id from public.visit_items i where i.id = p_id));
      else
        execute format('select doctor_id from public.%I where id = $1', p_table) into v_row_doctor using p_id;
        v_row_doctor := coalesce(nullif(p_data ->> 'doctor_id', '')::uuid, v_row_doctor);
      end if;
      if v_my_doctor is null or v_row_doctor is distinct from v_my_doctor then
        raise exception 'not_your_room' using errcode = 'P0001';
      end if;
    end if;
  end if;

  if p_table = 'approvals' then
    null;
  elsif p_table = 'cash_accounts'$a$],
    -- 6. overbook, immutable booking fields, queue backward guard (before the FK loop)
    array[$a$  for v_i in 1 .. array_length(v_fk_cols, 1) loop$a$,
          $a$  if p_table = 'appointments' then
    select to_jsonb(a) into v_old from public.appointments a where a.id = p_id;
    v_ex_new := coalesce(nullif(p_data ->> 'is_extra', '')::boolean, (v_old ->> 'is_extra')::boolean, false);
    v_ex_old := coalesce((v_old ->> 'is_extra')::boolean, false);
    if v_ex_new and not v_ex_old then
      v_ex_branch := coalesce(nullif(p_data ->> 'branch_id', '')::uuid, (v_old ->> 'branch_id')::uuid);
      v_ex_doctor := coalesce(nullif(p_data ->> 'doctor_id', '')::uuid, (v_old ->> 'doctor_id')::uuid);
      v_ex_appr := coalesce(nullif(p_data ->> 'extra_approval_id', '')::uuid, (v_old ->> 'extra_approval_id')::uuid);
      if not public.has_permission(v_org, 'appointments.overbook')
         and not exists (select 1 from public.approvals ap
                         where ap.id = v_ex_appr and ap.org_id = v_org and ap.kind = 'overbook'
                           and ap.status = 'approved' and ap.entity_id = p_id and ap.deleted_at is null) then
        raise exception 'overbook_forbidden' using errcode = 'P0001';
      end if;
      if (public._resolve_booking_policy(v_org, v_ex_branch, v_ex_doctor) ->> 'allow_over') = 'false' then
        raise exception 'overbook_off' using errcode = 'P0001';
      end if;
    end if;
    if v_old is not null then
      if ((p_data ? 'booking_mode' and (p_data -> 'booking_mode') is distinct from (v_old -> 'booking_mode'))
          or (p_data ? 'period_id' and (p_data -> 'period_id') is distinct from (v_old -> 'period_id'))
          or (p_data ? 'policy_snapshot' and (p_data -> 'policy_snapshot') is distinct from (v_old -> 'policy_snapshot')))
         and not (p_data ? 'booking_no' and (p_data -> 'booking_no') is distinct from (v_old -> 'booking_no')) then
        raise exception 'immutable_field' using errcode = 'P0001';
      end if;
    end if;
  end if;

  if p_table = 'queue_tickets' and not (p_data ? 'undo_of') then
    select to_jsonb(t) into v_old from public.queue_tickets t where t.id = p_id;
    if v_old is not null and (v_old ->> 'status') in ('done', 'left')
       and p_data ? 'status' and (p_data ->> 'status') is distinct from (v_old ->> 'status') then
      raise exception 'stale_transition' using errcode = 'P0001';
    end if;
  end if;

  for v_i in 1 .. array_length(v_fk_cols, 1) loop$a$]
  ];
  i int;
  v_anchor text;
begin
  if v_def like '%overbook_forbidden%' then
    return;
  end if;
  for i in 1 .. array_length(type_pairs, 1) loop
    v_anchor := type_pairs[i][1];
    if (length(v_new) - length(replace(v_new, v_anchor, ''))) / length(v_anchor) <> 1 then
      raise exception 'merge_row anchor % not found exactly once', i;
    end if;
    v_new := replace(v_new, v_anchor, type_pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;

revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;
