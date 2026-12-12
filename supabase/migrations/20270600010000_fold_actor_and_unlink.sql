-- QA round, F1: a lead folded into a patient is never silent and can be undone.
--  1. The automatic fold names the member who registered the patient (actor on the ledger, audit row and event),
--     and no longer folds when a member registered the patient in the app: the app then asks "Link it to this
--     patient?" and sends the link itself (link_lead) only when reception says Link.
--  2. Every fold remembers which rows it moved (contact_merge_moves), so `unlink_lead` can restore the lead and its
--     conversation. Owner / `patients.merge` only, with a reason, written to the audit log.
--  3. `lead_folds_of(patient)` lists the folds that can still be undone (for the patient file).

create table if not exists public.contact_merge_moves (
  merge_id uuid not null,
  org_id   uuid not null references public.organizations (id),
  kind     text not null check (kind in ('contacts', 'channel_identities', 'conversations', 'ad_touches', 'opportunities')),
  row_id   uuid not null,
  prev     text,
  primary key (merge_id, kind, row_id)
);
alter table public.contact_merge_moves enable row level security;
revoke all on public.contact_merge_moves from public, anon, authenticated;

-- The shared fold keeps its body under a new name; the same-named wrapper snapshots what will move.
do $$
begin
  if to_regprocedure('public._fold_contact_core(uuid,uuid,uuid,uuid,text,text,jsonb,timestamptz,uuid)') is null then
    alter function public._fold_contact(uuid, uuid, uuid, uuid, text, text, jsonb, timestamptz, uuid)
      rename to _fold_contact_core;
  end if;
end $$;

create or replace function public._fold_contact(
  p_org uuid, p_survivor uuid, p_merged uuid, p_actor uuid, p_mode text, p_reason text, p_fields jsonb,
  p_at timestamptz, p_merge_id uuid
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_mode in ('lead_link', 'auto_wa')
     and not exists (select 1 from public.contact_merge_moves where merge_id = p_merge_id) then
    insert into public.contact_merge_moves (merge_id, org_id, kind, row_id, prev)
    select p_merge_id, p_org, 'contacts', c.id, c.lifecycle from public.contacts c
     where c.id = p_merged and c.org_id = p_org and c.lifecycle = 'lead'
    on conflict do nothing;
    insert into public.contact_merge_moves (merge_id, org_id, kind, row_id)
    select p_merge_id, p_org, 'channel_identities', x.id from public.channel_identities x
     where x.org_id = p_org and x.contact_id = p_merged on conflict do nothing;
    insert into public.contact_merge_moves (merge_id, org_id, kind, row_id)
    select p_merge_id, p_org, 'conversations', x.id from public.conversations x
     where x.org_id = p_org and x.contact_id = p_merged on conflict do nothing;
    insert into public.contact_merge_moves (merge_id, org_id, kind, row_id)
    select p_merge_id, p_org, 'ad_touches', x.id from public.ad_touches x
     where x.org_id = p_org and x.contact_id = p_merged on conflict do nothing;
    insert into public.contact_merge_moves (merge_id, org_id, kind, row_id)
    select p_merge_id, p_org, 'opportunities', x.id from public.opportunities x
     where x.org_id = p_org and x.contact_id = p_merged on conflict do nothing;
  end if;
  -- Folding the same pair again after an unlink revives the ledger row.
  update public.contact_merges set deleted_at = null, merged_at = p_at, mode = p_mode, updated_at = now()
   where id = p_merge_id and deleted_at is not null;
  perform public._fold_contact_core(p_org, p_survivor, p_merged, p_actor, p_mode, p_reason, p_fields, p_at, p_merge_id);
end;
$$;
revoke all on function public._fold_contact(uuid, uuid, uuid, uuid, text, text, jsonb, timestamptz, uuid)
  from public, anon, authenticated;

-- The automatic fold: names its actor; a patient registered by a member in the app is not folded silently;
-- a pair that was unlinked on purpose is not folded again.
create or replace function public._person_fold_leads()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  l record;
  v_actor uuid := case when tg_op = 'INSERT' then new.created_by else coalesce(new.updated_by, new.created_by) end;
begin
  if tg_op = 'UPDATE' and old.phone_e164 is not distinct from new.phone_e164
     and old.lifecycle is not distinct from new.lifecycle then
    return null;
  end if;
  if pg_trigger_depth() > 4 then return null; end if;
  -- Registered by a person at the desk: the register sheet asks first and links with link_lead.
  if tg_op = 'INSERT' and new.created_by is not null and new.lifecycle not in ('lead') then
    return null;
  end if;
  if new.lifecycle in ('lead', 'merged', 'archived') or new.deleted_at is not null or new.merged_into_id is not null
     or coalesce(new.phone_e164, '') = '' then
    return null;
  end if;
  if (select count(*) from public.contacts x
       where x.org_id = new.org_id and x.deleted_at is null and x.merged_into_id is null
         and x.lifecycle not in ('lead', 'merged', 'archived')
         and (x.phone_e164 = new.phone_e164 or x.phone2 = new.phone_e164)) <> 1 then
    return null;
  end if;
  for l in select x.id from public.contacts x
            where x.org_id = new.org_id and x.deleted_at is null and x.merged_into_id is null and x.id <> new.id
              and x.lifecycle = 'lead' and x.phone_e164 = new.phone_e164
              and public.person_same_name(x.full_name, new.full_name)
              and not exists (select 1 from public.contact_merges m
                               where m.org_id = new.org_id and m.survivor_id = new.id and m.merged_id = x.id
                                 and m.deleted_at is not null)
  loop
    perform public._fold_contact(new.org_id, new.id, l.id, v_actor, 'auto_wa',
      'auto: the lead''s phone and name matched a patient', '[]'::jsonb, now(),
      public._uuid_v5('merge' || least(new.id, l.id)::text || greatest(new.id, l.id)::text));
  end loop;
  return null;
end;
$$;
revoke all on function public._person_fold_leads() from public, anon, authenticated;

-- Undo a lead fold made in error.
create or replace function public.unlink_lead(p_merge_id uuid, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  m public.contact_merges;
  v_member uuid;
  v_reason text := left(btrim(coalesce(p_reason, '')), 200);
  v_conv int := 0;
begin
  select * into m from public.contact_merges where id = p_merge_id;
  if m.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_member := public.my_member_id(m.org_id);
  if v_member is null or not public.has_permission(m.org_id, 'patients.merge') then
    raise exception 'not_allowed' using errcode = '42501';
  end if;
  if char_length(v_reason) < 3 then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;
  if m.deleted_at is not null then
    return jsonb_build_object('lead_id', m.merged_id, 'already', true);
  end if;
  if m.mode not in ('lead_link', 'auto_wa')
     or not exists (select 1 from public.contact_merge_moves where merge_id = m.id and kind = 'contacts') then
    raise exception 'unlink_unavailable' using errcode = 'P0001';
  end if;

  update public.contacts set lifecycle = coalesce((select prev from public.contact_merge_moves
                                                    where merge_id = m.id and kind = 'contacts' limit 1), 'lead'),
         merged_into_id = null, updated_at = now(), updated_by = v_member
   where id = m.merged_id and org_id = m.org_id;
  update public.channel_identities set contact_id = m.merged_id, updated_at = now()
   where org_id = m.org_id and contact_id = m.survivor_id
     and id in (select row_id from public.contact_merge_moves where merge_id = m.id and kind = 'channel_identities');
  update public.conversations set contact_id = m.merged_id, updated_at = now()
   where org_id = m.org_id and contact_id = m.survivor_id
     and id in (select row_id from public.contact_merge_moves where merge_id = m.id and kind = 'conversations');
  get diagnostics v_conv = row_count;
  update public.ad_touches set contact_id = m.merged_id, updated_at = now()
   where org_id = m.org_id and contact_id = m.survivor_id
     and id in (select row_id from public.contact_merge_moves where merge_id = m.id and kind = 'ad_touches');
  update public.opportunities set contact_id = m.merged_id, updated_at = now(), updated_by = v_member
   where org_id = m.org_id and contact_id = m.survivor_id
     and id in (select row_id from public.contact_merge_moves where merge_id = m.id and kind = 'opportunities');

  update public.contact_merges set deleted_at = now(), updated_at = now(), updated_by = v_member
   where id = m.id;
  delete from public.contact_merge_moves where merge_id = m.id;

  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, reason, created_by, updated_by)
  values (m.org_id, v_member, 'contacts', m.survivor_id, 'lead_unlinked',
          jsonb_build_object('survivor', m.survivor_id, 'lead', m.merged_id, 'merge_id', m.id, 'mode', m.mode,
                             'conversations', v_conv, 'reason', v_reason),
          v_reason, v_member, v_member);
  insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, actor_member_id, data, source,
                             created_by, updated_by)
  values (public._uuid_v5('unlink_event' || m.id::text), m.org_id, m.survivor_id, 'lead_unlinked', now(), v_member,
          jsonb_build_object('lead_id', m.merged_id), 'system', v_member, v_member)
  on conflict (id) do nothing;
  return jsonb_build_object('lead_id', m.merged_id, 'conversations', v_conv, 'already', false);
end;
$$;
revoke all on function public.unlink_lead(uuid, text) from public, anon;
grant execute on function public.unlink_lead(uuid, text) to authenticated;

-- The folds of a patient that can still be undone (their lead, when, by whom).
create or replace function public.lead_folds_of(p_patient uuid)
returns table (merge_id uuid, lead_id uuid, lead_name text, mode text, merged_at timestamptz, by_member uuid)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_org uuid;
begin
  select org_id into v_org from public.contacts where id = p_patient;
  if v_org is null or public.my_member_id(v_org) is null or not public.has_permission(v_org, 'patients.view') then
    return;
  end if;
  return query
    select m.id, m.merged_id, c.full_name, m.mode, m.merged_at, m.created_by
      from public.contact_merges m
      join public.contacts c on c.id = m.merged_id and c.org_id = m.org_id
     where m.org_id = v_org and m.survivor_id = p_patient and m.deleted_at is null
       and m.mode in ('lead_link', 'auto_wa')
       and exists (select 1 from public.contact_merge_moves x where x.merge_id = m.id and x.kind = 'contacts')
     order by m.merged_at desc;
end;
$$;
revoke all on function public.lead_folds_of(uuid) from public, anon;
grant execute on function public.lead_folds_of(uuid) to authenticated;
