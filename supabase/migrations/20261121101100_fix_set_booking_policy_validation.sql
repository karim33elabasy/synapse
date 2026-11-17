-- Slice 010 / T028 finding: set_booking_policy passed the bare value to _booking_policy_value_ok,
-- which expects the stored {"v": ...} shape, so every valid value was refused as bad_value.
do $mig$
declare
  v_def text := pg_get_functiondef('public.set_booking_policy(uuid,text,uuid,uuid,uuid,text,jsonb,text,uuid[])'::regprocedure);
  v_old text := $a$  if p_value is not null and jsonb_typeof(p_value) <> 'null'
     and not public._booking_policy_value_ok(p_key, p_value) then$a$;
  v_new text := $a$  if p_value is not null
     and not public._booking_policy_value_ok(p_key, jsonb_build_object('v', p_value)) then$a$;
begin
  if position(v_new in v_def) > 0 then return; end if;
  if (length(v_def) - length(replace(v_def, v_old, ''))) / length(v_old) <> 1 then
    raise exception 'set_booking_policy anchor not found exactly once';
  end if;
  execute replace(v_def, v_old, v_new);
end;
$mig$;
revoke all on function public.set_booking_policy(uuid, text, uuid, uuid, uuid, text, jsonb, text, uuid[]) from public, anon;
grant execute on function public.set_booking_policy(uuid, text, uuid, uuid, uuid, text, jsonb, text, uuid[]) to authenticated;
