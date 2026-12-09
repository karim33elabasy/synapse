-- specs/031 W-06: an assistant works in the room of the doctor they assist. merge_row's room guard (a room-only member
-- may write visits, visit items and room signals only of THEIR doctor) read members.doctor_id only; it now reads the
-- member's own doctor, else the doctor they assist (members.assists_doctor_id). Exact-anchor rewrite of the live
-- function; skipped when already applied.
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_old text := $a$select m.doctor_id into v_my_doctor from public.members m where m.id = v_member;$a$;
  v_new text := $a$select coalesce(m.doctor_id, m.assists_doctor_id) into v_my_doctor from public.members m where m.id = v_member;$a$;
begin
  if v_def like '%coalesce(m.doctor_id, m.assists_doctor_id)%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_old, ''))) / length(v_old) <> 1 then
    raise exception 'merge_row anchor not found exactly once';
  end if;
  execute replace(v_def, v_old, v_new);
end;
$mig$;

revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;
