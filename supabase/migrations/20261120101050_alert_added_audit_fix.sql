-- Slice 009 / T024 fix: a PUT insert of an alert is audited as alert_added.
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_a text := $a$when p_op = 'insert' then 'alert_added'$a$;
begin
  if v_def like '%p_op in (''insert'', ''PUT'')%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_a, ''))) / length(v_a) <> 1 then
    raise exception 'merge_row alert anchor not found exactly once';
  end if;
  execute replace(v_def, v_a, $b$when p_op in ('insert', 'PUT') then 'alert_added'$b$);
end;
$mig$;

revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;
