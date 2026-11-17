-- Slice 010 T026 follow-up: an accepted overbook (is_extra turning true) is written to audit_log as
-- 'appointment_overbooked' with the reason code, approval and doctor. The action CHECK grows by one value.
do $mig$
declare
  v_chk text := (select pg_get_constraintdef(oid) from pg_constraint
                 where conname = 'audit_log_action_check' and conrelid = 'public.audit_log'::regclass);
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_anchor text := $a$raise exception 'overbook_off' using errcode = 'P0001';
      end if;$a$;
  v_add text := $a$raise exception 'overbook_off' using errcode = 'P0001';
      end if;
      insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, reason, diff)
      values (v_org, v_member, 'appointments', p_id, 'appointment_overbooked',
              nullif(p_data ->> 'extra_reason_code', ''),
              jsonb_build_object('approval_id', v_ex_appr, 'doctor_id', v_ex_doctor, 'branch_id', v_ex_branch));$a$;
begin
  if v_chk not like '%''appointment_overbooked''%' then
    if v_chk not like '%''booking_policy.follow''::text]%' then
      raise exception 'audit_log_action_check anchor not found';
    end if;
    alter table public.audit_log drop constraint audit_log_action_check;
    execute 'alter table public.audit_log add constraint audit_log_action_check '
      || replace(v_chk, $q$'booking_policy.follow'::text]$q$,
                 $q$'booking_policy.follow'::text, 'appointment_overbooked'::text]$q$);
  end if;

  if v_def like '%appointment_overbooked%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'merge_row overbook_off anchor not found exactly once';
  end if;
  execute replace(v_def, v_anchor, v_add);
end;
$mig$;

revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;
