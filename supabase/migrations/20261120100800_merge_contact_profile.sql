-- Slice 009 / T023: merge_contact takes the new profile columns, refuses a merged contact,
-- checks same-clinic links, and audits family, guardian and payer changes (ids only).
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_contact(uuid,text,jsonb,timestamptz)'::regprocedure);
  v_new text := v_def;
  type_pairs text[][] := array[
    -- 1. last-wins column list
    array[E'''updated_at'', ''device_id''];',
          E'''updated_at'', ''device_id'',\n    ''national_id'', ''email'', ''family_role'', ''guardian_contact_id'', ''guardian_name'',\n    ''guardian_phone_e164'', ''guardian_relation'', ''payer_id'', ''payer_member_no''];'],
    -- 2. guards after the licence check
    array[E'perform public._licence_assert_write(v_org, v_eff);',
          E'perform public._licence_assert_write(v_org, v_eff);\n'
          || E'  if v_existing.id is not null and v_existing.merged_into_id is not null then\n'
          || E'    raise exception ''contact_merged'' using errcode = ''P0009'';\n'
          || E'  end if;\n'
          || E'  if nullif(p_data ->> ''guardian_contact_id'', '''') is not null and not exists (\n'
          || E'       select 1 from public.contacts g\n'
          || E'       where g.id = (p_data ->> ''guardian_contact_id'')::uuid and g.org_id = v_org) then\n'
          || E'    raise exception ''not_allowed'' using errcode = ''P0001'';\n'
          || E'  end if;\n'
          || E'  if nullif(p_data ->> ''payer_id'', '''') is not null and not exists (\n'
          || E'       select 1 from public.payers p\n'
          || E'       where p.id = (p_data ->> ''payer_id'')::uuid and p.org_id = v_org) then\n'
          || E'    raise exception ''not_allowed'' using errcode = ''P0001'';\n'
          || E'  end if;'],
    -- 3. insert column list
    array[E'device_id, deleted_at, field_times)',
          E'device_id, deleted_at, field_times,\n      ' || E'national_id, email, family_role, guardian_contact_id, guardian_name,\n      guardian_phone_e164, guardian_relation, payer_id, payer_member_no)'],
    -- 4. insert values
    array[E'nullif(p_data ->> ''deleted_at'', '''')::timestamptz, v_times)',
          E'nullif(p_data ->> ''deleted_at'', '''')::timestamptz, v_times,\n'
          || E'      nullif(p_data ->> ''national_id'', ''''), nullif(p_data ->> ''email'', ''''),\n'
          || E'      nullif(p_data ->> ''family_role'', ''''), nullif(p_data ->> ''guardian_contact_id'', '''')::uuid,\n'
          || E'      nullif(p_data ->> ''guardian_name'', ''''), nullif(p_data ->> ''guardian_phone_e164'', ''''),\n'
          || E'      nullif(p_data ->> ''guardian_relation'', ''''), nullif(p_data ->> ''payer_id'', '''')::uuid,\n'
          || E'      nullif(p_data ->> ''payer_member_no'', ''''))'],
    -- 5. update set list
    array[E'device_id = v_new.device_id, updated_by = v_member, field_times = v_times',
          E'device_id = v_new.device_id, updated_by = v_member, field_times = v_times,\n'
          || E'        national_id = v_new.national_id, email = v_new.email, family_role = v_new.family_role,\n'
          || E'        guardian_contact_id = v_new.guardian_contact_id, guardian_name = v_new.guardian_name,\n'
          || E'        guardian_phone_e164 = v_new.guardian_phone_e164,\n'
          || E'        guardian_relation = v_new.guardian_relation, payer_id = v_new.payer_id,\n'
          || E'        payer_member_no = v_new.payer_member_no'],
    -- 6. audits (ids only, never names, phones or the national id)
    array[E'\n  return now();\nend;',
          E'\n  if v_applied <> ''{}''::jsonb then\n'
          || E'    if v_new.family_role is distinct from v_existing.family_role then\n'
          || E'      insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)\n'
          || E'      values (v_org, v_member, ''contacts'', p_id, ''patient_family_changed'',\n'
          || E'              jsonb_build_object(''from'', v_existing.family_role, ''to'', v_new.family_role), v_member, v_member);\n'
          || E'    end if;\n'
          || E'    if v_new.guardian_contact_id is distinct from v_existing.guardian_contact_id\n'
          || E'       or v_new.guardian_relation is distinct from v_existing.guardian_relation then\n'
          || E'      insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)\n'
          || E'      values (v_org, v_member, ''contacts'', p_id, ''patient_guardian_changed'',\n'
          || E'              jsonb_build_object(''from'', v_existing.guardian_contact_id, ''to'', v_new.guardian_contact_id),\n'
          || E'              v_member, v_member);\n'
          || E'    end if;\n'
          || E'    if v_new.payer_id is distinct from v_existing.payer_id then\n'
          || E'      insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)\n'
          || E'      values (v_org, v_member, ''contacts'', p_id, ''payer_changed'',\n'
          || E'              jsonb_build_object(''from'', v_existing.payer_id, ''to'', v_new.payer_id), v_member, v_member);\n'
          || E'    end if;\n'
          || E'  end if;\n\n  return now();\nend;']
  ];
  i int;
  v_anchor text;
begin
  if v_def like '%patient_guardian_changed%' then
    return;
  end if;
  for i in 1 .. array_length(type_pairs, 1) loop
    v_anchor := type_pairs[i][1];
    if (length(v_new) - length(replace(v_new, v_anchor, ''))) / length(v_anchor) <> 1 then
      raise exception 'merge_contact anchor % not found exactly once', i;
    end if;
    v_new := replace(v_new, v_anchor, type_pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;

revoke all on function public.merge_contact(uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_contact(uuid, text, jsonb, timestamptz) to authenticated;
