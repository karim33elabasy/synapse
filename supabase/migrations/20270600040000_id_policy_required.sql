-- QA round F14: the ID policy gets a fourth value, "required" (registration blocks without a valid ID).
-- set_clinic_rules is patched in place: the value list of national_id_check gains 'required'.
do $mig$
declare
  v_def text := pg_get_functiondef('public.set_clinic_rules(uuid,jsonb)'::regprocedure);
  v_old text := 'array[''strict'', ''loose'', ''off'']';
  v_new text := 'array[''strict'', ''loose'', ''off'', ''required'']';
begin
  if position(v_new in v_def) > 0 then
    return;
  end if;
  if position(v_old in v_def) = 0 then
    raise exception 'set_clinic_rules has an unexpected shape';
  end if;
  execute replace(v_def, v_old, v_new);
end $mig$;
