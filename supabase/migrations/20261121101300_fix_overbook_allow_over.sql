-- Slice 010: _resolve_booking_policy returns {key: {"v": value, "from": level}}, so merge_row's overbook switch
-- must read allow_over -> 'v'. The old read compared the whole object to 'false' and never refused anything.
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_old text := $a$->> 'allow_over') = 'false'$a$;
  v_fix text := $a$-> 'allow_over' ->> 'v') = 'false'$a$;
begin
  if v_def like '%' || v_fix || '%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_old, ''))) / length(v_old) <> 1 then
    raise exception 'merge_row allow_over anchor not found exactly once';
  end if;
  execute replace(v_def, v_old, v_fix);
end;
$mig$;

revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;
