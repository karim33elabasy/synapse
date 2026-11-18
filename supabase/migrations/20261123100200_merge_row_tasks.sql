-- merge_row learns task_routines, staff_tasks and reminder_calls. Exact-anchor rewrite of the live
-- function (stops if an anchor moved; skips when already applied).
--  * task_routines: tasks.manage only.
--  * staff_tasks: tasks.manage writes anything. Anyone else may only mark a task assigned to them
--    (to them, their role, or everyone) as done / problem / open again: on an existing row only
--    status, done_by, done_at and problem_note; a new row only as the occurrence of a routine assigned
--    to them. Never 'cancelled' (that is turning a task off, a manager's job).
--    done_by must be the caller; status 'problem' needs a written problem_note (problem_needs_note).
--  * reminder_calls: appointments.manage (the receptionist who books also phones).
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_new text := v_def;
  type_pairs text[][] := array[
    -- 1. column whitelists
    array[$a$    when 'contacts' then array['needs_completion', 'updated_at', 'device_id']$a$,
          $a$    when 'task_routines' then array['branch_id', 'title', 'note', 'assign_to', 'assignee_member_id',
      'assignee_role_id', 'weekdays', 'due_min', 'urgent', 'is_active', 'starts_on', 'ends_on', 'deleted_at',
      'updated_at', 'device_id']
    when 'staff_tasks' then array['branch_id', 'routine_id', 'title', 'note', 'assign_to', 'assignee_member_id',
      'assignee_role_id', 'due_date', 'due_min', 'urgent', 'status', 'done_by', 'done_at', 'problem_note',
      'deleted_at', 'updated_at', 'device_id']
    when 'reminder_calls' then array['branch_id', 'appointment_id', 'contact_id', 'rule_key', 'outcome', 'note',
      'called_by', 'called_at', 'deleted_at', 'updated_at', 'device_id']
    when 'contacts' then array['needs_completion', 'updated_at', 'device_id']$a$],
    -- 2. permissions
    array[$a$    when p_table = 'contacts' then 'patients.edit'$a$,
          $a$    when p_table = 'task_routines' then 'tasks.manage'
    when p_table = 'reminder_calls' then 'appointments.manage'
    when p_table = 'contacts' then 'patients.edit'$a$],
    -- 3. staff_tasks skips the table permission (its own rule follows)
    array[$a$  if p_table = 'approvals' then
    null;
  elsif p_table = 'cash_accounts'$a$,
          $a$  if p_table in ('approvals', 'staff_tasks') then
    null;
  elsif p_table = 'cash_accounts'$a$],
    -- 4. the staff_tasks rule, before the FK loop
    array[$a$  for v_i in 1 .. array_length(v_fk_cols, 1) loop$a$,
          $a$  if p_table = 'staff_tasks' then
    select to_jsonb(t) into v_old from public.staff_tasks t where t.id = p_id;
    if nullif(p_data ->> 'done_by', '') is not null
       and (p_data ->> 'done_by')::uuid is distinct from v_member
       and (v_old is null or (p_data ->> 'done_by') is distinct from (v_old ->> 'done_by')) then
      raise exception 'actor_mismatch' using errcode = 'P0001';
    end if;
    if coalesce(p_data ->> 'status', v_old ->> 'status') = 'problem'
       and char_length(btrim(coalesce(case when p_data ? 'problem_note' then p_data ->> 'problem_note'
                                           else v_old ->> 'problem_note' end, ''))) = 0 then
      raise exception 'problem_needs_note' using errcode = 'P0001';
    end if;
    if not public.has_permission(v_org, 'tasks.manage') then
      if coalesce(p_data ->> 'status', '') = 'cancelled' then
        raise exception 'not_allowed' using errcode = 'P0001';
      end if;
      if v_old is not null then
        select coalesce(array_agg(k), '{}'::text[]) into v_keys
          from jsonb_object_keys(p_data) as k where k not in ('id', 'org_id', 'updated_by', 'created_by');
        if not (v_keys <@ array['status', 'done_by', 'done_at', 'problem_note', 'updated_at', 'device_id'])
           or not public._task_is_mine(v_member, v_old ->> 'assign_to',
                                       nullif(v_old ->> 'assignee_member_id', '')::uuid,
                                       nullif(v_old ->> 'assignee_role_id', '')::uuid) then
          raise exception 'not_allowed' using errcode = 'P0001';
        end if;
      elsif not exists (
          select 1 from public.task_routines r
          where r.id = nullif(p_data ->> 'routine_id', '')::uuid and r.org_id = v_org and r.deleted_at is null
            and public._task_is_mine(v_member, r.assign_to, r.assignee_member_id, r.assignee_role_id)) then
        raise exception 'not_allowed' using errcode = 'P0001';
      end if;
    end if;
  end if;

  for v_i in 1 .. array_length(v_fk_cols, 1) loop$a$]
  ];
  i int;
  v_anchor text;
begin
  if v_def like '%staff_tasks%' then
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
