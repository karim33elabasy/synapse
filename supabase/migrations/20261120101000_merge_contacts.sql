-- Slice 009 / T025: merge_contacts(p_id, p_a, p_b, p_choices, p_reason, p_device_ts).
-- Folds the newer duplicate patient into the older one. Idempotent on p_id.
create or replace function public.merge_contacts(
  p_id uuid,
  p_a uuid,
  p_b uuid,
  p_choices jsonb,
  p_reason text,
  p_device_ts timestamptz
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_ra uuid;
  v_rb uuid;
  v_org uuid;
  v_member uuid;
  v_eff timestamptz := least(coalesce(p_device_ts, now()), now());
  v_first public.contacts%rowtype;
  v_second public.contacts%rowtype;
  v_s public.contacts%rowtype;
  v_m public.contacts%rowtype;
  v_choices jsonb := coalesce(p_choices, '{}'::jsonb);
  v_patch jsonb;
  v_f text;
  v_fields text[] := array['full_name', 'phone_e164', 'phone2', 'gender', 'birth_date', 'area', 'notes',
    'national_id', 'email', 'payer_id', 'payer_member_no', 'guardian_contact_id', 'guardian_name',
    'guardian_phone_e164', 'guardian_relation'];
  v_applied text[] := '{}';
  v_kept_phone text;
  v_dropped_phone text;
  v_phone2 text;
  v_notes text;
  v_inserted int;
  r public.contacts%rowtype;
begin
  if p_id is null or p_a is null or p_b is null or p_a = p_b then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  if jsonb_typeof(v_choices) <> 'object' or char_length(coalesce(p_reason, '')) > 200 then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;

  -- 1. roots
  v_ra := public._contact_root(p_a);
  v_rb := public._contact_root(p_b);
  select org_id into v_org from public.contacts where id = p_a;
  if v_org is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_member := public.my_member_id(v_org);
  if v_member is null or not public.has_permission(v_org, 'patients.merge') then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  perform public._licence_assert_write(v_org, v_eff);
  if v_ra = v_rb then
    return jsonb_build_object('survivor_id', v_ra, 'merged_id', null, 'already', true);
  end if;

  -- 2. lock both roots, ordered by id
  select * into v_first from public.contacts
   where id = least(v_ra, v_rb) and org_id = v_org for update;
  select * into v_second from public.contacts
   where id = greatest(v_ra, v_rb) and org_id = v_org for update;

  -- 3. checks
  if v_first.id is null or v_second.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if v_first.deleted_at is not null or v_second.deleted_at is not null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if exists (
    select 1 from public.queue_tickets q
    where q.org_id = v_org and q.contact_id in (v_first.id, v_second.id)
      and q.deleted_at is null and q.status in ('waiting', 'called', 'in_room')
  ) then
    raise exception 'merge_ticket_open' using errcode = 'P0012';
  end if;
  if p_id <> public._uuid_v5('merge' || least(v_ra, v_rb)::text || greatest(v_ra, v_rb)::text) then
    raise exception 'invalid_value' using errcode = '22023';
  end if;

  -- 4. survivor = older contact by (created_at, id)
  if (v_first.created_at, v_first.id) <= (v_second.created_at, v_second.id) then
    v_s := v_first;
    v_m := v_second;
  else
    v_s := v_second;
    v_m := v_first;
  end if;

  -- 5. ledger row (the idempotency guard)
  insert into public.contact_merges (id, org_id, survivor_id, merged_id, choices, reason, merged_at,
                                     created_by, updated_by)
  values (p_id, v_org, v_s.id, v_m.id, v_choices, coalesce(p_reason, ''), v_eff, v_member, v_member)
  on conflict (id) do nothing;
  get diagnostics v_inserted = row_count;
  if v_inserted = 0 then
    return jsonb_build_object('survivor_id', v_s.id, 'merged_id', v_m.id, 'already', true);
  end if;

  -- 6. field choices: 'merged' takes the value from the merged contact
  v_patch := '{}'::jsonb;
  foreach v_f in array v_fields loop
    if v_choices ->> v_f = 'merged' then
      v_patch := v_patch || jsonb_build_object(v_f, to_jsonb(v_m) -> v_f);
      v_applied := v_applied || v_f;
    end if;
  end loop;
  r := jsonb_populate_record(v_s, v_patch);

  -- 7. a dropped phone is never lost: phone2 if free, else the notes
  v_kept_phone := r.phone_e164;
  v_dropped_phone := case
    when v_choices ->> 'phone_e164' = 'merged' then v_s.phone_e164
    else v_m.phone_e164 end;
  v_phone2 := r.phone2;
  v_notes := r.notes;
  if v_dropped_phone is not null and v_dropped_phone is distinct from v_kept_phone
     and v_dropped_phone is distinct from v_phone2 then
    if v_phone2 is null then
      v_phone2 := v_dropped_phone;
    else
      v_notes := left(trim(both from coalesce(v_notes, '') || E'\nOld phone: ' || v_dropped_phone), 2000);
    end if;
  end if;

  update public.contacts set
    full_name = r.full_name, phone_e164 = r.phone_e164, phone2 = v_phone2, gender = r.gender,
    birth_date = r.birth_date, area = r.area, notes = v_notes, national_id = r.national_id,
    email = r.email, payer_id = r.payer_id, payer_member_no = r.payer_member_no,
    guardian_contact_id = r.guardian_contact_id, guardian_name = r.guardian_name,
    guardian_phone_e164 = r.guardian_phone_e164, guardian_relation = r.guardian_relation,
    family_id = coalesce(v_s.family_id, v_m.family_id),
    updated_at = now(), updated_by = v_member
  where id = v_s.id and org_id = v_org;

  -- 8. move alerts, flags, guardian links
  update public.contact_alerts set contact_id = v_s.id, updated_at = now(), updated_by = v_member
   where org_id = v_org and contact_id = v_m.id;

  insert into public.contact_flags (id, org_id, contact_id, flag_id, created_by, updated_by)
  select public._uuid_v5(v_s.id::text || cf.flag_id::text), v_org, v_s.id, cf.flag_id, v_member, v_member
    from public.contact_flags cf
   where cf.org_id = v_org and cf.contact_id = v_m.id and cf.deleted_at is null
  on conflict (id) do nothing;
  update public.contact_flags set deleted_at = now(), updated_at = now(), updated_by = v_member
   where org_id = v_org and contact_id = v_m.id and deleted_at is null;

  update public.contacts set guardian_contact_id = v_s.id, updated_at = now(), updated_by = v_member
   where org_id = v_org and guardian_contact_id = v_m.id and id <> v_s.id;

  -- 9. close the merged row (keeps its search_text so it can still be found)
  update public.contacts set merged_into_id = v_s.id, lifecycle = 'merged',
    updated_at = now(), updated_by = v_member
   where id = v_m.id and org_id = v_org;

  -- 10. audit (ids and field names only) and timeline event
  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
  values (v_org, v_member, 'contacts', v_s.id, 'patient_merged',
          jsonb_build_object('survivor', v_s.id, 'merged', v_m.id, 'fields', to_jsonb(v_applied)),
          v_member, v_member);
  insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, actor_member_id, data,
                             source, created_by, updated_by)
  values (public._uuid_v5('merge_event' || p_id::text), v_org, v_s.id, 'patient_merged', v_eff, v_member,
          jsonb_build_object('merged_id', v_m.id), 'merge', v_member, v_member)
  on conflict (id) do nothing;

  return jsonb_build_object('survivor_id', v_s.id, 'merged_id', v_m.id, 'already', false);
end;
$fn$;

revoke all on function public.merge_contacts(uuid, uuid, uuid, jsonb, text, timestamptz) from public, anon;
grant execute on function public.merge_contacts(uuid, uuid, uuid, jsonb, text, timestamptz) to authenticated;
