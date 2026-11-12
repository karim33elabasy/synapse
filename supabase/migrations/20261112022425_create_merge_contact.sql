-- merge_contact: field-level "made last wins" (research R5, contracts/server-contract.md).
--
-- PowerSync sends each upload entry as PUT (a new row, all columns) or PATCH (only the changed
-- columns). For every column the server keeps the effective time of its last accepted value
-- (contacts.field_times). An incoming value is applied only when its effective time is equal to
-- or later than the stored one; the effective time is the device's time, or the arrival time
-- when the device's clock is ahead. Different columns are independent, so two PCs editing
-- different details of one patient both keep their change.
--
-- security definer: contacts has no write policy, so the function checks everything itself
-- (organization membership, permission, author) and writes with the table owner's rights.

create or replace function public.merge_contact(
  p_id uuid,
  p_op text,
  p_data jsonb,
  p_device_ts timestamptz
)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  -- Columns whose value follows "made last wins". code, id, org_id, created_*, search_text,
  -- field_times and server_received_at are never taken from the app.
  c_cols constant text[] := array[
    'full_name', 'phone_e164', 'phone2', 'gender', 'birth_date', 'birth_date_is_estimate',
    'area', 'notes', 'family_id', 'source', 'lifecycle', 'first_branch_id', 'deleted_at',
    'updated_at', 'device_id'];
  v_eff timestamptz := least(coalesce(p_device_ts, now()), now());
  v_existing public.contacts%rowtype;
  v_org uuid;
  v_member uuid;
  v_inserted integer;
  v_key text;
  v_applied jsonb := '{}'::jsonb;
  v_times jsonb;
  v_new public.contacts%rowtype;
  v_device uuid;
begin
  if p_op is null or p_op not in ('PUT', 'PATCH') then
    raise exception 'invalid_op' using errcode = 'P0001';
  end if;
  if p_data is null or jsonb_typeof(p_data) <> 'object' then
    raise exception 'invalid_op' using errcode = 'P0001';
  end if;

  select * into v_existing from public.contacts c where c.id = p_id for update;
  v_org := case when found then v_existing.org_id else (p_data ->> 'org_id')::uuid end;
  if v_org is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  -- The actor is the caller's own member in that clinic, never a value the app sends.
  v_member := public.my_member_id(v_org);
  if v_member is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_data ? 'updated_by' and (p_data ->> 'updated_by')::uuid is distinct from v_member then
    raise exception 'actor_mismatch' using errcode = 'P0001';
  end if;

  if v_existing.id is null then
    if not public.has_permission(v_org, 'patients.create') then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;

    v_device := nullif(p_data ->> 'device_id', '')::uuid;
    if v_device is not null
       and not exists (select 1 from public.devices d where d.id = v_device and d.org_id = v_org) then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;

    -- Every column the app sent gets the incoming time.
    select coalesce(jsonb_object_agg(k, to_jsonb(v_eff)), '{}'::jsonb) into v_times
    from unnest(c_cols) as k where p_data ? k;

    insert into public.contacts (
      id, org_id, code, full_name, phone_e164, phone2, gender, birth_date,
      birth_date_is_estimate, area, notes, family_id, source, lifecycle, first_branch_id,
      created_at, updated_at, created_by, updated_by, device_id, deleted_at, field_times)
    values (
      p_id, v_org, p_data ->> 'code', p_data ->> 'full_name', p_data ->> 'phone_e164',
      p_data ->> 'phone2', p_data ->> 'gender', nullif(p_data ->> 'birth_date', '')::date,
      coalesce((p_data ->> 'birth_date_is_estimate') in ('1', 'true'), false),
      p_data ->> 'area', p_data ->> 'notes', nullif(p_data ->> 'family_id', '')::uuid,
      coalesce(p_data ->> 'source', 'walk_in'), coalesce(p_data ->> 'lifecycle', 'active'),
      nullif(p_data ->> 'first_branch_id', '')::uuid,
      coalesce((p_data ->> 'created_at')::timestamptz, v_eff),
      coalesce((p_data ->> 'updated_at')::timestamptz, v_eff),
      v_member, v_member, v_device, nullif(p_data ->> 'deleted_at', '')::timestamptz, v_times)
    on conflict (id) do nothing;
    get diagnostics v_inserted = row_count;

    if v_inserted = 1 then
      update public.contacts c
      set search_text = public.contact_search_text(c.full_name, c.code, c.phone_e164, c.phone2)
      where c.id = p_id;
      return now();
    end if;

    -- Another upload created the same row a moment ago: merge into it.
    select * into v_existing from public.contacts c where c.id = p_id for update;
  end if;

  if not public.has_permission(v_org, 'patients.edit') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  v_times := v_existing.field_times;
  foreach v_key in array c_cols loop
    if p_data ? v_key
       and (v_times ->> v_key is null or v_eff >= (v_times ->> v_key)::timestamptz) then
      v_applied := v_applied || jsonb_build_object(v_key, p_data -> v_key);
      v_times := v_times || jsonb_build_object(v_key, to_jsonb(v_eff));
    end if;
  end loop;

  if v_applied <> '{}'::jsonb then
    -- A device-id the clinic does not own is refused, as on insert.
    if v_applied ? 'device_id' and nullif(v_applied ->> 'device_id', '') is not null
       and not exists (
         select 1 from public.devices d
         where d.id = (v_applied ->> 'device_id')::uuid and d.org_id = v_org) then
      raise exception 'not_allowed' using errcode = 'P0001';
    end if;

    v_new := jsonb_populate_record(v_existing, v_applied);
    update public.contacts c
    set full_name = v_new.full_name, phone_e164 = v_new.phone_e164, phone2 = v_new.phone2,
        gender = v_new.gender, birth_date = v_new.birth_date,
        birth_date_is_estimate = v_new.birth_date_is_estimate, area = v_new.area,
        notes = v_new.notes, family_id = v_new.family_id, source = v_new.source,
        lifecycle = v_new.lifecycle, first_branch_id = v_new.first_branch_id,
        deleted_at = v_new.deleted_at, updated_at = v_new.updated_at,
        device_id = v_new.device_id, updated_by = v_member, field_times = v_times
    where c.id = p_id;

    update public.contacts c
    set search_text = public.contact_search_text(c.full_name, c.code, c.phone_e164, c.phone2)
    where c.id = p_id;
  end if;

  return now();
end;
$$;

revoke all on function public.merge_contact(uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_contact(uuid, text, jsonb, timestamptz) to authenticated;
