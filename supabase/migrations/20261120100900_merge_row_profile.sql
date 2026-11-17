-- Slice 009 / T024: merge_row learns the five new profile tables (payers, patient_flags,
-- contact_flags, contact_alerts, channel_consents) and set_clinic_rules learns the
-- `patients` settings key. Both are exact-anchor rewrites of the live functions.
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_new text := v_def;
  type_pairs text[][] := array[
    -- 1. column whitelists (never id, org_id, created_*, updated_by)
    array[$a$'expires_on', 'deleted_at', 'updated_at', 'device_id']
    else null
  end;
  if v_cols is null then$a$,
          $a$'expires_on', 'deleted_at', 'updated_at', 'device_id']
    when 'payers' then array['kind', 'name', 'name_i18n', 'is_active', 'deleted_at', 'updated_at', 'device_id']
    when 'patient_flags' then array['name', 'name_i18n', 'color_index', 'sort', 'is_active',
      'deleted_at', 'updated_at', 'device_id']
    when 'contact_flags' then array['contact_id', 'flag_id', 'deleted_at', 'updated_at', 'device_id']
    when 'contact_alerts' then array['contact_id', 'kind', 'text', 'recorded_at', 'recheck_on',
      'deleted_at', 'updated_at', 'device_id']
    when 'channel_consents' then array['channel', 'address', 'status', 'source', 'changed_at',
      'deleted_at', 'updated_at', 'device_id']
    else null
  end;
  if v_cols is null then$a$],
    -- 2. permissions
    array[$a$    else 'doctors.manage' end;$a$,
          $a$    when p_table in ('payers', 'patient_flags') then 'settings.clinic'
    when p_table in ('contact_flags', 'contact_alerts', 'channel_consents') then 'patients.edit'
    else 'doctors.manage' end;$a$],
    -- 3. foreign keys to check against the clinic
    array[$a$'contact_id', 'appointment_id', 'visit_id'];$a$,
          $a$'contact_id', 'appointment_id', 'visit_id', 'flag_id'];$a$],
    array[$a$'contacts', 'appointments', 'visits'];$a$,
          $a$'contacts', 'appointments', 'visits', 'patient_flags'];$a$],
    -- 4. guards: alerts need their own permission, merged contacts are closed, pregnancy needs female
    array[$a$  for v_i in 1 .. array_length(v_fk_cols, 1) loop$a$,
          $a$  if p_table in ('contact_alerts', 'contact_flags') then
    declare
      v_c uuid;
      v_k text;
      v_merged uuid;
      v_gender text;
    begin
      if p_table = 'contact_alerts' and not public.has_permission(v_org, 'patients.alerts.view') then
        raise exception 'not_allowed' using errcode = 'P0001';
      end if;
      execute format('select contact_id from public.%I where id = $1', p_table) into v_c using p_id;
      v_c := coalesce(nullif(p_data ->> 'contact_id', '')::uuid, v_c);
      if v_c is not null then
        select c.merged_into_id, c.gender into v_merged, v_gender
        from public.contacts c where c.id = v_c and c.org_id = v_org;
        if v_merged is not null then
          raise exception 'contact_merged' using errcode = 'P0009';
        end if;
        if p_table = 'contact_alerts' then
          select a.kind into v_k from public.contact_alerts a where a.id = p_id;
          v_k := coalesce(nullif(p_data ->> 'kind', ''), v_k);
          if v_k = 'pregnancy' and v_gender is distinct from 'female' then
            raise exception 'pregnancy_needs_female' using errcode = 'P0011';
          end if;
        end if;
      end if;
    end;
  end if;

  for v_i in 1 .. array_length(v_fk_cols, 1) loop$a$],
    -- 5. audits (ids and kinds only, never the alert text or an address)
    array[E'\n  return now();\nend;',
          $a$
  if p_table in ('payers', 'patient_flags', 'contact_flags', 'contact_alerts', 'channel_consents') then
    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
    values (v_org, v_member, p_table, p_id,
      case p_table
        when 'payers' then 'payer_catalogue_changed'
        when 'patient_flags' then 'flag_catalogue_changed'
        when 'contact_flags' then 'flag_changed'
        when 'channel_consents' then 'consent_changed'
        else case
          when nullif(p_data ->> 'deleted_at', '') is not null then 'alert_removed'
          when p_op = 'insert' then 'alert_added'
          else 'alert_changed' end
      end,
      case p_table
        when 'contact_alerts' then jsonb_build_object('kind', p_data ->> 'kind')
        when 'channel_consents' then jsonb_build_object('channel', p_data ->> 'channel', 'status', p_data ->> 'status')
        else '{}'::jsonb end,
      v_member, v_member);
  end if;

  return now();
end;$a$]
  ];
  i int;
  v_anchor text;
begin
  if v_def like '%flag_catalogue_changed%' then
    return;
  end if;
  for i in 1 .. array_length(type_pairs, 1) loop
    v_anchor := type_pairs[i][1];
    if (length(v_new) - length(replace(v_new, v_anchor, ''))) / length(v_anchor) <> 1 then
      raise exception 'merge_row anchor % not found exactly once', i;
    end if;
    v_new := replace(v_new, v_anchor, type_pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;

revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;

do $mig$
declare
  v_def text := pg_get_functiondef('public.set_clinic_rules(uuid,jsonb)'::regprocedure);
  v_new text := v_def;
  type_pairs text[][] := array[
    array[$a$'brand', 'cash', 'visit', 'approvals') then$a$,
          $a$'brand', 'cash', 'visit', 'approvals', 'patients') then$a$],
    array[$a$  if p_patch ? 'cash' then
    v_item := p_patch -> 'cash';$a$,
          $a$  if p_patch ? 'patients' then
    v_item := p_patch -> 'patients';
    if jsonb_typeof(v_item) <> 'object' then
      raise exception 'invalid_patient_rules' using errcode = '22023';
    end if;
    for v_mk in select jsonb_object_keys(v_item) loop
      if v_mk not in ('adult_age', 'national_id_label', 'national_id_check', 'hijri',
                      'payer_kinds', 'pregnancy_recheck_months', 'heard_from') then
        raise exception 'invalid_patient_rules' using errcode = '22023';
      end if;
    end loop;
    if v_item ? 'adult_age' then
      if jsonb_typeof(v_item -> 'adult_age') <> 'number' then
        raise exception 'invalid_patient_rules' using errcode = '22023';
      end if;
      if (v_item ->> 'adult_age')::numeric not between 15 and 21
         or (v_item ->> 'adult_age')::numeric <> trunc((v_item ->> 'adult_age')::numeric) then
        raise exception 'invalid_patient_rules' using errcode = '22023';
      end if;
    end if;
    if v_item ? 'pregnancy_recheck_months' then
      if jsonb_typeof(v_item -> 'pregnancy_recheck_months') <> 'number' then
        raise exception 'invalid_patient_rules' using errcode = '22023';
      end if;
      if (v_item ->> 'pregnancy_recheck_months')::numeric not between 6 and 12
         or (v_item ->> 'pregnancy_recheck_months')::numeric
            <> trunc((v_item ->> 'pregnancy_recheck_months')::numeric) then
        raise exception 'invalid_patient_rules' using errcode = '22023';
      end if;
    end if;
    if v_item ? 'national_id_check'
       and not coalesce((v_item ->> 'national_id_check') = any (array['strict', 'loose', 'off']), false) then
      raise exception 'invalid_patient_rules' using errcode = '22023';
    end if;
    if v_item ? 'hijri' and jsonb_typeof(v_item -> 'hijri') <> 'boolean' then
      raise exception 'invalid_patient_rules' using errcode = '22023';
    end if;
    if v_item ? 'national_id_label' then
      if jsonb_typeof(v_item -> 'national_id_label') <> 'object' then
        raise exception 'invalid_patient_rules' using errcode = '22023';
      end if;
      for v_cur in select jsonb_object_keys(v_item -> 'national_id_label') loop
        if jsonb_typeof(v_item -> 'national_id_label' -> v_cur) <> 'string'
           or char_length(v_item -> 'national_id_label' ->> v_cur) > 40 then
          raise exception 'invalid_patient_rules' using errcode = '22023';
        end if;
      end loop;
    end if;
    if v_item ? 'payer_kinds' then
      if jsonb_typeof(v_item -> 'payer_kinds') <> 'array' or jsonb_array_length(v_item -> 'payer_kinds') = 0 then
        raise exception 'invalid_patient_rules' using errcode = '22023';
      end if;
      for v_ap in select jsonb_array_elements(v_item -> 'payer_kinds') loop
        if jsonb_typeof(v_ap) <> 'string'
           or not ((v_ap #>> '{}') = any (array['insurance', 'company', 'syndicate', 'government'])) then
          raise exception 'invalid_patient_rules' using errcode = '22023';
        end if;
      end loop;
    end if;
    if v_item ? 'heard_from' then
      if jsonb_typeof(v_item -> 'heard_from') <> 'array' then
        raise exception 'invalid_patient_rules' using errcode = '22023';
      end if;
      for v_ap in select jsonb_array_elements(v_item -> 'heard_from') loop
        if jsonb_typeof(v_ap) <> 'string'
           or not ((v_ap #>> '{}') = any (array['walk_in', 'referral', 'ad', 'website', 'other'])) then
          raise exception 'invalid_patient_rules' using errcode = '22023';
        end if;
      end loop;
    end if;
  end if;

  if p_patch ? 'cash' then
    v_item := p_patch -> 'cash';$a$],
    array[$a$- 'booking' - 'approvals');$a$,
          $a$- 'booking' - 'approvals' - 'patients');$a$],
    array[$a$  if p_patch ? 'approvals' then
    v_settings := jsonb_set(v_settings, '{approval}',$a$,
          $a$  if p_patch ? 'patients' then
    v_settings := jsonb_set(v_settings, '{patients}',
      coalesce(v_old -> 'patients', '{}'::jsonb) || (p_patch -> 'patients'));
  end if;
  if p_patch ? 'approvals' then
    v_settings := jsonb_set(v_settings, '{approval}',$a$],
    array[$a$case when p_patch ? 'approvals' then 'approval_policy_changed'$a$,
          $a$case when p_patch ? 'patients' then 'patient_rules_changed'
         when p_patch ? 'approvals' then 'approval_policy_changed'$a$]
  ];
  i int;
  v_anchor text;
begin
  if v_def like '%patient_rules_changed%' then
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
