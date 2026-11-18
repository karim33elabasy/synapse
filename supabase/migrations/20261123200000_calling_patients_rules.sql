-- Calling patients (owner's beta feedback): the call bar on the Desk and the Queue shows the sentence reception
-- reads aloud when a patient is sent in. The owner can change it per language in Settings > Clinic.
--  * settings.calling = { templates: {ar?: text <= 200, en?: text <= 200}  -- '' = the app's sentence
--                         name: 'first' | 'two' | 'full',
--                         hide_after_sec: 0 (stays until closed) | 5..120 }
--  * set_clinic_rules accepts the top-level key 'calling', checks its shape and merges it key by key into
--    organizations.settings.calling (like money, cash, visit...). Audited as 'clinic_rules_changed'.
-- Append-only; set_clinic_rules is patched by exact anchors on its live definition, like earlier migrations.

do $mig$
declare
  v_def text := pg_get_functiondef('public.set_clinic_rules(uuid,jsonb)'::regprocedure);
  v_new text := v_def;
  type_pairs text[][] := array[
    -- 1. The key is allowed.
    array[$a$'visit', 'approvals', 'patients'$a$,
          $a$'visit', 'approvals', 'patients', 'calling'$a$],
    -- 2. Its shape is checked (before the cash block).
    array[$a$  if p_patch ? 'cash' then
    v_item := p_patch -> 'cash';$a$,
          $a$  if p_patch ? 'calling' then
    v_item := p_patch -> 'calling';
    if jsonb_typeof(v_item) <> 'object' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    for v_mk in select jsonb_object_keys(v_item) loop
      if v_mk not in ('templates', 'name', 'hide_after_sec') then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
    end loop;
    if v_item ? 'templates' then
      if jsonb_typeof(v_item -> 'templates') <> 'object' then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
      for v_cur in select jsonb_object_keys(v_item -> 'templates') loop
        if v_cur not in ('ar', 'en')
           or jsonb_typeof(v_item -> 'templates' -> v_cur) <> 'string'
           or char_length(v_item -> 'templates' ->> v_cur) > 200 then
          raise exception 'invalid_value' using errcode = 'P0001';
        end if;
      end loop;
    end if;
    if v_item ? 'name' and not coalesce((v_item ->> 'name') = any (array['first', 'two', 'full']), false) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'hide_after_sec' and (jsonb_typeof(v_item -> 'hide_after_sec') <> 'number'
        or (v_item ->> 'hide_after_sec') !~ '^[0-9]{1,3}$'
        or ((v_item ->> 'hide_after_sec')::int <> 0
            and (v_item ->> 'hide_after_sec')::int not between 5 and 120)) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
  end if;

  if p_patch ? 'cash' then
    v_item := p_patch -> 'cash';$a$],
    -- 3. It is merged key by key, not copied over the old object.
    array[$a$ - 'approvals' - 'patients');$a$,
          $a$ - 'approvals' - 'patients' - 'calling');
  if p_patch ? 'calling' then
    v_settings := jsonb_set(v_settings, '{calling}',
      coalesce(v_old -> 'calling', '{}'::jsonb) || (p_patch -> 'calling'));
  end if;$a$]
  ];
  i int;
  v_anchor text;
begin
  if v_def like $l$%'patients', 'calling'%$l$ then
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
