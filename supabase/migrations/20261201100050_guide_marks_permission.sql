-- specs/013 G1 fix: any active member may tick a step (the branch is checked separately), so
-- guide_marks joins the tables that need no permission key in merge_row.
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_anchor constant text := $a$  if p_table in ('approvals', 'staff_tasks', 'money_tasks') then
    null;$a$;
  v_new constant text := $a$  if p_table in ('approvals', 'staff_tasks', 'money_tasks', 'guide_marks') then
    null;$a$;
begin
  if v_def like '%''money_tasks'', ''guide_marks''%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'merge_row anchor not found exactly once (guide_marks permission)';
  end if;
  execute replace(v_def, v_anchor, v_new);
end;
$mig$;

revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;
