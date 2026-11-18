-- staff_tasks rule (20261123100200): a member without tasks.manage may resend fields of a task
-- that are unchanged (two PCs that both marked the same routine occurrence offline send the whole
-- row twice). Only the columns merge_row writes and whose value changes count.
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_anchor constant text := $a$from jsonb_object_keys(p_data) as k where k not in ('id', 'org_id', 'updated_by', 'created_by');
        if not (v_keys <@ array['status', 'done_by',$a$;
  v_new constant text := $a$from jsonb_object_keys(p_data) as k
          where k = any (v_cols) and (p_data -> k) is distinct from (v_old -> k);
        if not (v_keys <@ array['status', 'done_by',$a$;
begin
  if v_def like '%where k = any (v_cols) and (p_data -> k) is distinct from (v_old -> k)%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'merge_row anchor not found exactly once';
  end if;
  execute replace(v_def, v_anchor, v_new);
end;
$mig$;

revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;
