-- specs/016 T037: the screens read and write tags now; patient flags are no longer shown.
--
-- 1. Flags made since the first copy (new clinics get "Check phone" from seed_patient_flags, and older PCs may still
--    write flags) are copied again, with their ids.
-- 2. While older PCs still write `patient_flags` / `contact_flags`, each such write is mirrored into `tags` /
--    `contact_tags` (a flag switched off removes the tag, with history). The flag tables stay synced until every PC
--    runs this version; then they leave the sync streams and these triggers go.
-- 3. "Wrong number" on a call puts the built-in "Check phone" tag on the patient (specs/011 US3). That was allowed to
--    call-list members (`appointments.manage` or `queue.manage`) on the flag; it stays allowed on the tag, for that
--    one tag only. Every other tag still takes `tags.manage` or `patients.edit`.

select public.copy_flags_to_tags();

create or replace function public._flag_to_tag()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_table_name = 'patient_flags' then
    insert into public.tags (id, org_id, key, name_en, name_ar, color_index, kind, owner, sort, archived_at,
                             created_at, updated_at, created_by, updated_by, deleted_at)
    values (new.id, new.org_id,
            left('flag_' || regexp_replace(lower(coalesce(new.name_i18n ->> 'en', new.name)), '[^a-z0-9]+', '_', 'g'), 50)
              || '_' || left(replace(new.id::text, '-', ''), 6),
            coalesce(nullif(new.name_i18n ->> 'en', ''), new.name),
            coalesce(nullif(new.name_i18n ->> 'ar', ''), case when new.name ~ '[؀-ۿ]' then new.name end),
            new.color_index, 'normal', 'clinic', new.sort,
            case when new.is_active then null else new.updated_at end,
            new.created_at, new.updated_at, new.created_by, new.updated_by, new.deleted_at)
    on conflict (id) do nothing;
    return new;
  end if;
  -- contact_flags
  if new.deleted_at is null then
    if exists (select 1 from public.tags g where g.id = new.flag_id and g.org_id = new.org_id) then
      insert into public.contact_tags (id, org_id, contact_id, tag_id, added_by_kind, added_by, added_at,
                                       created_at, updated_at, created_by, updated_by)
      values (public._uuid_v5(new.org_id::text || 'contact_tag|' || new.contact_id || '|' || new.flag_id),
              new.org_id, new.contact_id, new.flag_id, 'member', new.updated_by::text, now(),
              now(), now(), new.updated_by, new.updated_by)
      on conflict (org_id, contact_id, tag_id) do nothing;
    end if;
  else
    perform public._untag(new.org_id, new.contact_id, new.flag_id, 'removed', 'member', new.updated_by::text);
  end if;
  return new;
end;
$$;
revoke all on function public._flag_to_tag() from public, anon, authenticated;

drop trigger if exists patient_flags_to_tags on public.patient_flags;
create trigger patient_flags_to_tags after insert on public.patient_flags
  for each row execute function public._flag_to_tag();
drop trigger if exists contact_flags_to_tags on public.contact_flags;
create trigger contact_flags_to_tags after insert or update of deleted_at on public.contact_flags
  for each row execute function public._flag_to_tag();

-- Who may put [p_tag] on a person or take it off: `tags.manage` or `patients.edit`, and call-list members for the
-- built-in "Check phone".
create or replace function public._may_tag(p_org uuid, p_tag uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.has_permission(p_org, 'tags.manage') or public.has_permission(p_org, 'patients.edit')
      or (p_tag = public._uuid_v5(p_org::text || 'flag' || 'check_phone')
          and (public.has_permission(p_org, 'appointments.manage') or public.has_permission(p_org, 'queue.manage')));
$$;
revoke all on function public._may_tag(uuid, uuid) from public, anon;
grant execute on function public._may_tag(uuid, uuid) to authenticated;

create or replace function public.tag_contact(p_contact uuid, p_tag uuid, p_expires timestamptz default null)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org uuid;
  v_member uuid;
  v_system boolean;
begin
  select org_id into v_org from public.contacts where id = p_contact;
  v_member := public.my_member_id(v_org);
  if v_member is null or not public._may_tag(v_org, p_tag) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  select is_system into v_system from public.members where id = v_member;
  return public._tag(v_org, p_contact, p_tag, case when v_system then 'synapse' else 'member' end, v_member::text,
                     p_expires, v_member);
end;
$$;

create or replace function public.untag_contact_row(p_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  ct public.contact_tags;
  v_member uuid;
  v_system boolean;
begin
  select * into ct from public.contact_tags where id = p_id;
  if ct.id is null then
    return;
  end if;
  v_member := public.my_member_id(ct.org_id);
  if v_member is null or not public._may_tag(ct.org_id, ct.tag_id) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  select is_system into v_system from public.members where id = v_member;
  perform public._untag(ct.org_id, ct.contact_id, ct.tag_id, 'removed',
                        case when v_system then 'synapse' else 'member' end, v_member::text);
end;
$$;
revoke all on function public.untag_contact_row(uuid) from public, anon;
grant execute on function public.untag_contact_row(uuid) to authenticated;
