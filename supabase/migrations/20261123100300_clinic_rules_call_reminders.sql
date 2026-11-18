-- set_clinic_rules accepts settings.call_reminders: the calls reception makes around a booking.
-- A list (at most 10) of {when: before|after, amount: 1.., unit: minutes|hours|days, label?: text<=80}.
-- Saved whole (the list replaces the old one). Empty or missing = off (the Desk keeps its
-- "confirm tomorrow's bookings" item). Exact-anchor patch of the live function.
do $mig$
declare
  v_def text := pg_get_functiondef('public.set_clinic_rules(uuid,jsonb)'::regprocedure);
  v_new text := v_def;
  type_pairs text[][] := array[
    array[$a$'visit', 'approvals', 'patients') then$a$,
          $a$'visit', 'approvals', 'patients', 'call_reminders') then$a$],
    array[$a$  if p_patch ? 'timezone' then$a$,
          $a$  if p_patch ? 'call_reminders' then
    if jsonb_typeof(p_patch -> 'call_reminders') <> 'array'
       or jsonb_array_length(p_patch -> 'call_reminders') > 10 then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    for v_item in select jsonb_array_elements(p_patch -> 'call_reminders') loop
      if jsonb_typeof(v_item) <> 'object' then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
      for v_mk in select jsonb_object_keys(v_item) loop
        if v_mk not in ('when', 'amount', 'unit', 'label') then
          raise exception 'invalid_value' using errcode = 'P0001';
        end if;
      end loop;
      if not coalesce((v_item ->> 'when') = any (array['before', 'after']), false)
         or not coalesce((v_item ->> 'unit') = any (array['minutes', 'hours', 'days']), false)
         or jsonb_typeof(v_item -> 'amount') is distinct from 'number'
         or (v_item ->> 'amount') !~ '^[0-9]{1,3}$' then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
      if (v_item ->> 'amount')::int < 1
         or ((v_item ->> 'unit') = 'days' and (v_item ->> 'amount')::int > 60)
         or ((v_item ->> 'unit') = 'hours' and (v_item ->> 'amount')::int > 72)
         or ((v_item ->> 'unit') = 'minutes' and (v_item ->> 'amount')::int > 600) then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
      if v_item ? 'label' and (jsonb_typeof(v_item -> 'label') <> 'string'
                               or char_length(v_item ->> 'label') > 80) then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
    end loop;
  end if;

  if p_patch ? 'timezone' then$a$]
  ];
  i int;
  v_anchor text;
begin
  if v_def like '%call_reminders%' then
    return;
  end if;
  for i in 1 .. array_length(type_pairs, 1) loop
    v_anchor := type_pairs[i][1];
    if (length(v_new) - length(replace(v_new, v_anchor, ''))) / length(v_anchor) <> 1 then
      raise exception 'set_clinic_rules anchor % not found exactly once', i;
    end if;
    v_new := replace(v_new, v_anchor, type_pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;

revoke all on function public.set_clinic_rules(uuid, jsonb) from public, anon;
grant execute on function public.set_clinic_rules(uuid, jsonb) to authenticated;
