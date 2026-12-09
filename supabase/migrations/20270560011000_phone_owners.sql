-- specs/031 Person API, owner refinement: one number can belong to several people (a mother and her children, a
-- husband and wife), and one person can have several numbers. Same number is NOT same person.
--  * phone_owners: one row per number of the clinic, naming its PRIMARY OWNER (the person who holds the phone).
--    Kept by the server (trigger on contacts + phone_set_owner); synced down, read-only on the PC.
--  * contacts.phone_relation: how a person whose main number (phone_e164) belongs to someone else is related to that
--    owner (son, daughter, husband, wife, father, mother, brother, sister, relative, companion, other), or `unknown`
--    when a source gave a different name on a known number and reception has to answer "same person / who?".
--    Null = they hold their main number themselves. phone2 is always the person's own other number.
--  * contacts.phone_preferred: `phone` (default) or `phone2`: the number to call / message first.
-- person_touch learns three optional keys (backward compatible, same signature): `for_other`, `relation`,
-- `person_name`. Additive only (no DROP).

alter table public.contacts
  add column if not exists phone_relation text,
  add column if not exists phone_preferred text;

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'contacts_phone_relation_check') then
    alter table public.contacts
      add constraint contacts_phone_relation_check check (phone_relation is null or phone_relation in (
        'son', 'daughter', 'husband', 'wife', 'father', 'mother', 'brother', 'sister', 'relative', 'companion',
        'other', 'unknown')),
      add constraint contacts_phone_preferred_check check (phone_preferred is null
                                                           or phone_preferred in ('phone', 'phone2'));
  end if;
end $$;

create table if not exists public.phone_owners (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  phone_e164         text not null check (char_length(phone_e164) between 3 and 40),
  contact_id         uuid not null,
  set_at             timestamptz not null default now(),
  set_by             uuid,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint phone_owners_id_org_key unique (id, org_id),
  constraint phone_owners_contact_fk foreign key (contact_id, org_id) references public.contacts (id, org_id),
  constraint phone_owners_set_by_fk foreign key (set_by, org_id) references public.members (id, org_id)
);

create unique index if not exists phone_owners_org_phone_key on public.phone_owners (org_id, phone_e164)
  where deleted_at is null;
create index if not exists phone_owners_contact_idx on public.phone_owners (contact_id, org_id);
create index if not exists phone_owners_set_by_idx on public.phone_owners (set_by, org_id);
create index if not exists phone_owners_created_by_idx on public.phone_owners (created_by);
create index if not exists phone_owners_updated_by_idx on public.phone_owners (updated_by);
create index if not exists phone_owners_device_idx on public.phone_owners (device_id);

create or replace trigger phone_owners_stamp before insert or update on public.phone_owners
  for each row execute function public.stamp_server_received_at();

alter table public.phone_owners enable row level security;
do $$
begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'phone_owners'
                 and policyname = 'phone_owners_select') then
    create policy phone_owners_select on public.phone_owners
      for select to authenticated
      using (org_id in (select public.my_org_ids()));
  end if;
end $$;

-- The owner of a number (live people only), or null.
create or replace function public.phone_owner_of(p_org uuid, p_phone text)
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(c.merged_into_id, c.id)
    from public.phone_owners o join public.contacts c on c.id = o.contact_id
   where o.org_id = p_org and o.phone_e164 = p_phone and o.deleted_at is null and c.deleted_at is null
   limit 1
$$;

-- Makes sure a number has an owner; the first holder who holds it themselves becomes the owner.
create or replace function public._phone_owner_claim(p_org uuid, p_phone text, p_contact uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid := public._uuid_v5(p_org::text || 'phone_owner|' || p_phone);
begin
  if coalesce(p_phone, '') = '' or p_contact is null then return; end if;
  insert into public.phone_owners (id, org_id, phone_e164, contact_id)
  values (v_id, p_org, p_phone, p_contact)
  on conflict (id) do update set contact_id = excluded.contact_id, deleted_at = null, set_at = now(),
                                 set_by = null, updated_at = now()
    where public.phone_owners.deleted_at is not null;
end;
$$;

-- Keeps phone_owners right when people change: a new person on an unowned number takes it, a merged-away owner hands
-- it to the survivor, an owner who no longer has the number hands it to the oldest other holder (or nobody).
create or replace function public._phone_owner_keep()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_phone text;
  v_next uuid;
  o record;
begin
  if new.merged_into_id is not null and (tg_op = 'INSERT' or old.merged_into_id is null) then
    update public.phone_owners set contact_id = new.merged_into_id, set_at = now(), updated_at = now()
     where org_id = new.org_id and contact_id = new.id and deleted_at is null;
    return null;
  end if;
  -- Numbers this person owns but no longer holds (number changed, deleted, archived).
  for o in select p.id, p.phone_e164 from public.phone_owners p
            where p.org_id = new.org_id and p.contact_id = new.id and p.deleted_at is null
              and (new.deleted_at is not null or new.lifecycle in ('merged', 'archived')
                   or p.phone_e164 not in (coalesce(new.phone_e164, ''), coalesce(new.phone2, ''))) loop
    select x.id into v_next from public.contacts x
     where x.org_id = new.org_id and x.id <> new.id and x.deleted_at is null and x.merged_into_id is null
       and x.lifecycle not in ('merged', 'archived')
       and (x.phone2 = o.phone_e164 or (x.phone_e164 = o.phone_e164 and x.phone_relation is null))
     order by (x.lifecycle = 'lead'), x.created_at limit 1;
    if v_next is null then
      update public.phone_owners set deleted_at = now(), updated_at = now() where id = o.id;
    else
      update public.phone_owners set contact_id = v_next, set_at = now(), set_by = null, updated_at = now()
       where id = o.id;
    end if;
  end loop;
  if new.deleted_at is null and new.merged_into_id is null and new.lifecycle not in ('merged', 'archived') then
    if new.phone_relation is null then
      perform public._phone_owner_claim(new.org_id, nullif(new.phone_e164, ''), new.id);
    end if;
    v_phone := nullif(new.phone2, '');
    perform public._phone_owner_claim(new.org_id, v_phone, new.id);
  end if;
  return null;
end;
$$;

create or replace trigger contacts_phone_owner_keep
  after insert or update of phone_e164, phone2, phone_relation, merged_into_id, deleted_at, lifecycle
  on public.contacts for each row execute function public._phone_owner_keep();

-- Audit every change of owner (by phone_set_owner or the keeper).
create or replace function public._phone_owner_audit()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.contact_id is distinct from old.contact_id then
    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
    values (new.org_id, new.set_by, 'phone_owners', new.id, 'phone_owner_changed',
            jsonb_build_object('phone', new.phone_e164, 'from', old.contact_id, 'to', new.contact_id),
            new.set_by, new.set_by);
  end if;
  return null;
end;
$$;

create or replace trigger phone_owners_audit after update of contact_id on public.phone_owners
  for each row execute function public._phone_owner_audit();

-- Everyone on a number, the owner first (then people reached through them, then people who have it as phone2).
create or replace function public.phone_people(p_org uuid, p_phone text)
returns table (person_id uuid, name text, is_owner boolean, relation text, stage text, lifecycle text)
language sql
stable
security definer
set search_path = ''
as $$
  with n as (select public.phone_e164(p_phone, coalesce((select nullif(o.settings ->> 'country', '')
                                                          from public.organizations o where o.id = p_org), 'EG')) p),
       w as (select public.phone_owner_of(p_org, (select p from n)) owner)
  select x.id, x.full_name, x.id = (select owner from w), case when x.id = (select owner from w) then null
                                                               else x.phone_relation end,
         x.stage, x.lifecycle
    from public.contacts x
   where x.org_id = p_org
     and (coalesce(auth.role(), '') = 'service_role' or p_org in (select public.my_org_ids()))
     and x.deleted_at is null and x.merged_into_id is null and x.lifecycle not in ('merged', 'archived')
     and (x.phone_e164 = (select p from n) or x.phone2 = (select p from n))
   order by (x.id = (select owner from w)) desc, (x.phone_e164 = (select p from n)) desc, x.created_at
$$;

-- How to reach a person: their preferred number, its owner and how they are related. A reminder about a child goes
-- to the owner's number and names the child; one message per number (group people on one number).
create or replace function public.person_reach(p_contact uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  c public.contacts;
  v_phone text;
  v_owner uuid;
  v_owner_name text;
begin
  select * into c from public.contacts where id = public._contact_root(p_contact);
  if c.id is null then return null; end if;
  if coalesce(auth.role(), '') <> 'service_role' and c.org_id not in (select public.my_org_ids()) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  v_phone := case when c.phone_preferred = 'phone2' and coalesce(c.phone2, '') <> '' then c.phone2
                  else coalesce(nullif(c.phone_e164, ''), c.phone2) end;
  if v_phone is null then return jsonb_build_object('person_id', c.id); end if;
  v_owner := public.phone_owner_of(c.org_id, v_phone);
  select full_name into v_owner_name from public.contacts where id = v_owner;
  return jsonb_strip_nulls(jsonb_build_object(
    'person_id', c.id, 'phone', v_phone, 'owner_id', v_owner, 'owner_name', v_owner_name,
    'through_owner', v_owner is not null and v_owner <> c.id,
    'relation', case when v_owner is not null and v_owner <> c.id then coalesce(c.phone_relation, 'other') end));
end;
$$;

-- Change the primary owner of a number (one action, audited).
--  p_mode 'family' (default): the number stays with everyone on it; [p_contact] becomes its owner and the previous
--    owner is now reached through them with [p_old_relation] (default 'other').
--  p_mode 'changed_hands': the number now belongs to [p_contact] only; everyone else on it loses it (the main
--    number is emptied, a phone2 is removed) and their timeline says so.
create or replace function public.phone_set_owner(p_contact uuid, p_phone text, p_mode text default 'family',
                                                  p_old_relation text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.contacts;
  v_phone text;
  v_old uuid;
  v_member uuid;
  x record;
begin
  select * into c from public.contacts where id = public._contact_root(p_contact);
  if c.id is null or c.deleted_at is not null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if coalesce(auth.role(), '') <> 'service_role' and not public.has_permission(c.org_id, 'patients.edit') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if coalesce(p_mode, '') not in ('family', 'changed_hands')
     or (p_old_relation is not null and p_old_relation not in ('son', 'daughter', 'husband', 'wife', 'father',
         'mother', 'brother', 'sister', 'relative', 'companion', 'other')) then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  v_member := public.my_member_id(c.org_id);
  v_phone := public.phone_e164(p_phone, coalesce((select nullif(o.settings ->> 'country', '')
                                                  from public.organizations o where o.id = c.org_id), 'EG'));
  if v_phone is null then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(c.org_id::text || v_phone, 0));
  v_old := public.phone_owner_of(c.org_id, v_phone);

  if p_mode = 'changed_hands' then
    for x in select y.id, y.phone_e164, y.phone2 from public.contacts y
              where y.org_id = c.org_id and y.id <> c.id and y.deleted_at is null and y.merged_into_id is null
                and (y.phone_e164 = v_phone or y.phone2 = v_phone) loop
      update public.contacts
         set phone_e164 = case when phone_e164 = v_phone then coalesce(nullif(phone2, ''), '') else phone_e164 end,
             phone2 = case when phone2 = v_phone or phone_e164 = v_phone then null else phone2 end,
             phone_relation = case when phone_e164 = v_phone then null else phone_relation end,
             updated_at = now()
       where id = x.id;
      insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, data, source)
      values (gen_random_uuid(), c.org_id, x.id, 'phone_released', now(),
              jsonb_build_object('phone', v_phone, 'to', c.id), 'system');
    end loop;
  elsif v_old is not null and v_old <> c.id then
    update public.contacts set phone_relation = coalesce(p_old_relation, 'other'), updated_at = now()
     where id = v_old and phone_e164 = v_phone;
  end if;

  -- The new owner holds the number: as their main number when they have none or it is this one, else as phone2.
  update public.contacts
     set phone_e164 = case when coalesce(phone_e164, '') in ('', v_phone) then v_phone else phone_e164 end,
         phone2 = case when coalesce(phone_e164, '') in ('', v_phone) then phone2
                       when coalesce(phone2, '') in ('', v_phone) then v_phone else phone2 end,
         phone_relation = case when coalesce(phone_e164, '') in ('', v_phone) then null else phone_relation end,
         updated_at = now()
   where id = c.id;
  if not exists (select 1 from public.contacts where id = c.id and v_phone in (phone_e164, coalesce(phone2, ''))) then
    raise exception 'phone_full' using errcode = 'P0001';  -- both numbers taken: free one first
  end if;
  insert into public.phone_owners (id, org_id, phone_e164, contact_id, set_by)
  values (public._uuid_v5(c.org_id::text || 'phone_owner|' || v_phone), c.org_id, v_phone, c.id, v_member)
  on conflict (id) do update set contact_id = excluded.contact_id, set_by = excluded.set_by, set_at = now(),
                                 deleted_at = null, updated_at = now();
  if v_old is null or v_old <> c.id then
    insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
    select c.org_id, v_member, 'contacts', c.id, 'phone_owner_set',
           jsonb_build_object('phone', v_phone, 'from', v_old, 'mode', p_mode), v_member, v_member
     where v_member is not null;
  end if;
  return jsonb_build_object('phone', v_phone, 'owner_id', c.id, 'previous_owner_id', v_old);
end;
$$;

-- ── person_touch: the shared-number rules ──────────────────────────────────────────────────────────────────
-- New optional keys in p_touch:
--   for_other   true when the source says the booking / request is for someone else (a trustworthy source:
--               reception, or a form's "booking for someone else"); `name` is then the person writing / calling
--               (the number's holder) and `person_name` the person it is for.
--   relation    that person's relation to the holder (son, daughter, husband, wife, father, mother, brother, sister,
--               relative, companion, other).
--   person_name the name of the person the touch is about, with for_other.
-- Matching on a known number: a compatible name is that person; a messaging profile name (WhatsApp, Messenger,
-- Instagram, comment) is a nickname and lands on the number's PRIMARY OWNER; another name from a form / call /
-- booking is a new person on that number with phone_relation 'unknown' (reception answers "same person, or who?").
-- An unknown number makes a new person who becomes its primary owner.
create or replace function public.person_touch(p_org uuid, p_touch jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_channel text := lower(coalesce(p_touch ->> 'channel', ''));
  v_ichannel text := lower(coalesce(nullif(p_touch ->> 'identity_channel', ''), v_channel));
  v_puid text := left(nullif(btrim(coalesce(p_touch ->> 'platform_user_id', '')), ''), 64);
  v_name text := left(nullif(regexp_replace(btrim(coalesce(p_touch ->> 'name', '')), '[<>\s]+', ' ', 'g'), ''), 120);
  v_pname text := left(nullif(regexp_replace(btrim(coalesce(p_touch ->> 'person_name', '')), '[<>\s]+', ' ', 'g'),
                              ''), 120);
  v_for_other boolean := lower(coalesce(p_touch ->> 'for_other', '')) in ('true', '1', 'yes');
  v_relation text := case when lower(coalesce(p_touch ->> 'relation', '')) in ('son', 'daughter', 'husband', 'wife',
                            'father', 'mother', 'brother', 'sister', 'relative', 'companion', 'other')
                          then lower(p_touch ->> 'relation') end;
  v_nick boolean := v_channel in ('whatsapp', 'messenger', 'instagram', 'comment');
  v_email text := lower(nullif(btrim(coalesce(p_touch ->> 'email', '')), ''));
  v_src jsonb := case when jsonb_typeof(p_touch -> 'source') = 'object' then p_touch -> 'source' else '{}'::jsonb end;
  v_key text := nullif(p_touch ->> 'idempotency_key', '');
  v_event_key text := coalesce(nullif(p_touch #>> '{event,key}', ''), 'person_touched');
  v_region text;
  v_phone text;
  v_at timestamptz;
  v_event uuid;
  v_contact uuid;
  v_holder uuid;
  v_owner uuid;
  v_identity uuid;
  v_by text;
  v_new boolean := false;
  v_ask boolean := false;
  v_touch uuid;
  v_others uuid[];
  v_label text;
  v_prefix text;
  v_ad text;
  v_src_key text;
  c public.contacts;
begin
  if jsonb_typeof(p_touch) is distinct from 'object'
     or v_channel not in ('whatsapp', 'messenger', 'instagram', 'comment', 'form', 'online_booking', 'lead_form',
                          'call', 'walk_in', 'import', 'other') then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.organizations o where o.id = p_org) then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if v_for_other and char_length(coalesce(v_pname, '')) < 2 then
    v_for_other := false;  -- nobody named: an ordinary touch
  end if;
  begin
    v_at := (p_touch ->> 'occurred_at')::timestamptz;
  exception when others then
    v_at := null;
  end;
  v_at := least(coalesce(v_at, now()), now());

  -- A repeat of the same touch: answer the same person, write nothing.
  if v_key is not null then
    v_event := public._uuid_v5(p_org::text || 'touch' || v_channel || v_key);
    select e.contact_id into v_contact from public.events e where e.id = v_event;
    if v_contact is not null then
      select * into c from public.contacts where id = public._contact_root(v_contact);
      return jsonb_build_object('person_id', c.id, 'is_new', false, 'matched_by', 'seen', 'stage', c.stage,
                                'lifecycle', c.lifecycle);
    end if;
  else
    v_event := gen_random_uuid();
  end if;

  select coalesce(nullif(p_touch ->> 'region', ''), nullif(o.settings ->> 'country', ''), 'EG') into v_region
    from public.organizations o where o.id = p_org;
  v_phone := case when char_length(coalesce(p_touch ->> 'phone', '')) <= 40
                  then public.phone_e164(p_touch ->> 'phone', v_region) end;
  if v_email is not null and (v_email !~ '^[^@\s]+@[^@\s]+$' or char_length(v_email) > 254) then
    v_email := null;
  end if;

  -- One touch at a time per phone / platform id, so two sources arriving together make one person.
  perform pg_advisory_xact_lock(hashtextextended(p_org::text || coalesce(v_phone, v_puid, v_event::text), 0));

  -- 1. The platform identity: the person writing (the holder of the number).
  if v_puid is not null and v_ichannel in ('whatsapp', 'messenger', 'instagram') then
    select i.id, i.contact_id into v_identity, v_holder from public.channel_identities i
     where i.org_id = p_org and i.channel = v_ichannel and i.deleted_at is null
       and (i.address = v_puid or i.platform_user_id = v_puid)
     order by (i.contact_id is null) limit 1;
    if v_holder is not null then v_by := 'identity'; end if;
  end if;
  if v_holder is null and v_phone is not null and v_ichannel = 'whatsapp' then
    select i.id, i.contact_id into v_identity, v_holder from public.channel_identities i
     where i.org_id = p_org and i.channel = 'whatsapp' and i.address = v_phone and i.deleted_at is null;
    if v_holder is not null then v_by := 'identity'; end if;
  end if;
  v_holder := public._contact_root(v_holder);

  -- 2. The number: everyone on it, and its primary owner.
  if v_phone is not null then
    select array_agg(x.id) into v_others from public.contacts x
     where x.org_id = p_org and x.deleted_at is null and x.merged_into_id is null
       and x.lifecycle not in ('merged', 'archived') and (x.phone_e164 = v_phone or x.phone2 = v_phone);
    v_owner := public.phone_owner_of(p_org, v_phone);
    if v_owner is null and v_others is not null then
      select x.id into v_owner from public.contacts x where x.id = any (v_others)
       order by (x.phone2 = v_phone) desc, (x.phone_relation is null) desc, (x.lifecycle = 'lead'), x.created_at
       limit 1;
    end if;
    if v_holder is null then
      -- The person writing / calling: a compatible name, or (a nickname, no name, or writing for someone else) the
      -- owner of the number.
      select x.id into v_holder from public.contacts x
       where x.id = any (coalesce(v_others, '{}'::uuid[])) and char_length(coalesce(v_name, '')) >= 2
         and public.person_same_name(v_name, x.full_name)
       order by (x.id = v_owner) desc, (x.lifecycle = 'lead'), x.created_at limit 1;
      if v_holder is not null then
        v_by := 'phone';
      elsif v_owner is not null and (v_nick or v_for_other or char_length(coalesce(v_name, '')) < 2
                                     or v_name ~ '^[+0-9 ]+$') then
        v_holder := v_owner;
        v_by := 'phone_owner';
      end if;
    end if;
  end if;

  v_label := case v_channel when 'messenger' then 'Messenger' when 'instagram' then 'Instagram'
               when 'whatsapp' then 'WhatsApp' when 'comment' then 'Facebook' when 'call' then 'Phone'
               when 'walk_in' then 'Phone' else 'Website' end;
  v_prefix := case v_channel when 'messenger' then 'FB-' when 'instagram' then 'IG-' when 'whatsapp' then 'WA-'
                when 'comment' then 'CM-' when 'call' then 'TEL-' when 'walk_in' then 'WI-'
                when 'lead_form' then 'AD-' when 'import' then 'IMP-' else 'WEB-' end;
  v_src_key := case when v_channel in ('online_booking', 'lead_form') then 'form' else v_channel end;

  -- 3. Nobody holds this touch yet: a new person. On a known number with another name they are on that number,
  --    waiting for reception's answer (phone_relation 'unknown'); else they own their number.
  if v_holder is null then
    v_holder := gen_random_uuid();
    insert into public.contacts (id, org_id, code, full_name, phone_e164, email, source, lifecycle, phone_relation)
    values (v_holder, p_org, v_prefix || upper(substr(md5(v_holder::text), 1, 8)),
            case when char_length(coalesce(v_name, '')) >= 2 then v_name else coalesce(v_phone, v_label) end,
            coalesce(v_phone, ''), v_email, v_src_key, 'lead',
            case when v_owner is not null and not v_for_other then 'unknown' end);
    insert into public.opportunities (id, org_id, contact_id, subject_kind, stage, opened_at, stage_at)
    values (gen_random_uuid(), p_org, v_holder, 'free', 'lead', v_at, v_at);
    insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, data, source)
    values (gen_random_uuid(), p_org, v_holder, 'lead_created', v_at,
            jsonb_build_object('channel', v_channel, 'shared_phone', v_owner is not null), 'system');
    v_new := true;
    v_ask := v_owner is not null and not v_for_other;
    v_by := case when v_ask then 'new_on_shared_phone' else 'new' end;
    if v_owner is null then v_owner := public.phone_owner_of(p_org, v_phone); end if;
  end if;

  -- 4. For someone else: the person it is about, on the holder's number.
  v_contact := v_holder;
  if v_for_other then
    v_owner := coalesce(v_owner, public.phone_owner_of(p_org, v_phone), v_holder);
    select x.id into v_contact from public.contacts x
     where x.org_id = p_org and x.deleted_at is null and x.merged_into_id is null
       and x.lifecycle not in ('merged', 'archived') and x.id <> v_holder
       and (x.id = any (coalesce(v_others, '{}'::uuid[]))
            or (x.phone_e164 = (select h.phone_e164 from public.contacts h where h.id = v_holder)
                and coalesce(x.phone_e164, '') <> ''))
       and public.person_same_name(v_pname, x.full_name)
     order by (x.lifecycle = 'lead'), x.created_at limit 1;
    if v_contact is not null then
      v_by := 'phone';
      update public.contacts set phone_relation = coalesce(v_relation, phone_relation), updated_at = now()
       where id = v_contact and phone_relation is distinct from null and v_relation is not null
         and phone_relation = 'unknown';
      v_new := false;
    else
      v_contact := gen_random_uuid();
      insert into public.contacts (id, org_id, code, full_name, phone_e164, source, lifecycle, phone_relation)
      values (v_contact, p_org, v_prefix || upper(substr(md5(v_contact::text), 1, 8)), v_pname,
              coalesce((select h.phone_e164 from public.contacts h where h.id = v_owner), v_phone, ''), v_src_key,
              'lead', coalesce(v_relation, 'other'));
      insert into public.opportunities (id, org_id, contact_id, subject_kind, stage, opened_at, stage_at)
      values (gen_random_uuid(), p_org, v_contact, 'free', 'lead', v_at, v_at);
      insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, data, source)
      values (gen_random_uuid(), p_org, v_contact, 'lead_created', v_at,
              jsonb_build_object('channel', v_channel, 'for_other', true, 'by', v_holder), 'system');
      v_new := true;
      v_by := 'new_for_other';
    end if;
  end if;

  select * into c from public.contacts where id = public._contact_root(v_contact);
  v_contact := c.id;
  v_holder := public._contact_root(v_holder);
  v_others := array_remove(coalesce(v_others, '{}'::uuid[]), v_contact);

  -- What the touch teaches the holder who had a placeholder: the phone, the e-mail, a real name (never a nickname
  -- over a real name).
  update public.contacts x
     set phone_e164 = case when coalesce(x.phone_e164, '') = '' and v_phone is not null then v_phone else x.phone_e164 end,
         email = coalesce(x.email, v_email),
         full_name = case when x.lifecycle = 'lead' and char_length(coalesce(v_name, '')) >= 2
                               and (x.full_name ~ '^[+0-9 ]+$'
                                    or x.full_name in ('WhatsApp', 'Messenger', 'Instagram', 'Website', 'Phone', 'Facebook'))
                          then v_name else x.full_name end,
         updated_at = now()
   where x.id = v_holder
     and ((coalesce(x.phone_e164, '') = '' and v_phone is not null) or (x.email is null and v_email is not null)
          or (x.lifecycle = 'lead' and char_length(coalesce(v_name, '')) >= 2
              and (x.full_name ~ '^[+0-9 ]+$'
                   or x.full_name in ('WhatsApp', 'Messenger', 'Instagram', 'Website', 'Phone', 'Facebook'))));

  -- The platform identity belongs to the holder (the person writing), not to the person a booking is for.
  if v_puid is not null and v_ichannel in ('whatsapp', 'messenger', 'instagram') then
    if v_identity is null then
      insert into public.channel_identities (id, org_id, channel, address, platform_user_id, profile_name, contact_id,
                                             wa_state)
      values (gen_random_uuid(), p_org, v_ichannel, v_puid, v_puid, v_name, v_holder,
              case when v_ichannel = 'whatsapp' then 'unknown' else 'confirmed' end)
      on conflict do nothing
      returning id into v_identity;
    else
      update public.channel_identities set contact_id = v_holder, updated_at = now()
       where id = v_identity and contact_id is null;
    end if;
  end if;

  -- Where they came from: the first touch is kept for ever, the last one moves.
  v_ad := case when coalesce(v_src ->> 'ad_id', '') ~ '^[0-9]{1,30}$' then v_src ->> 'ad_id' end;
  if v_src <> '{}'::jsonb or v_new then
    v_touch := gen_random_uuid();
    insert into public.ad_touches (id, org_id, contact_id, identity_id, channel, ad_id, click_id, headline, source_url,
                                   source_type, touched_at)
    values (v_touch, p_org, v_contact, v_identity,
            case when v_ichannel in ('whatsapp', 'messenger', 'instagram') then v_ichannel
                 when v_channel in ('form', 'online_booking', 'lead_form') then 'form' else 'other' end,
            v_ad, left(nullif(v_src ->> 'click_id', ''), 300),
            left(coalesce(nullif(v_src ->> 'headline', ''), nullif(v_src ->> 'campaign', ''),
                          nullif(v_src ->> 'utm_campaign', ''), nullif(v_src ->> 'utm_source', '')), 300),
            left(nullif(v_src ->> 'url', ''), 1000),
            case when v_ad is not null then 'ad'
                 when coalesce(v_src ->> 'type', '') in ('ad', 'post', 'page', 'direct') then v_src ->> 'type'
                 when v_channel in ('form', 'online_booking') then 'page' else 'direct' end,
            v_at);
    update public.contacts set first_touch_id = coalesce(first_touch_id, v_touch), last_touch_id = v_touch
     where id = v_contact;
    update public.opportunities set touch_id = v_touch
     where contact_id = v_contact and org_id = p_org and touch_id is null and stage = 'lead';
  end if;

  -- Consent is per number (the owner's choice governs marketing to it), when the source asked for it.
  if coalesce(p_touch #>> '{consent,channel}', '') in ('whatsapp', 'sms', 'call', 'email')
     and coalesce(p_touch #>> '{consent,status}', '') in ('agreed', 'refused')
     and coalesce(case when p_touch #>> '{consent,channel}' = 'email' then v_email else v_phone end, '') <> '' then
    insert into public.channel_consents (id, org_id, channel, address, status, source, changed_at)
    values (gen_random_uuid(), p_org, p_touch #>> '{consent,channel}',
            case when p_touch #>> '{consent,channel}' = 'email' then v_email else v_phone end,
            p_touch #>> '{consent,status}', 'patient_request', v_at)
    on conflict (org_id, channel, address) do update
      set status = excluded.status, source = excluded.source, changed_at = excluded.changed_at, updated_at = now()
      where public.channel_consents.changed_at <= excluded.changed_at;
  end if;

  -- The touch on the timeline of the person it is about (also the idempotency record).
  insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, data, source)
  values (v_event, p_org, v_contact, left(v_event_key, 60), v_at,
          jsonb_strip_nulls(coalesce(case when jsonb_typeof(p_touch #> '{event,data}') = 'object'
                                          then p_touch #> '{event,data}' end, '{}'::jsonb)
            || jsonb_build_object('channel', v_channel, 'name_given', v_name, 'touch_id', v_touch,
                                  'for_other', case when v_for_other then true end,
                                  'by', case when v_holder <> v_contact then v_holder end,
                                  'utm', nullif(jsonb_strip_nulls(jsonb_build_object(
                                    'source', v_src ->> 'utm_source', 'medium', v_src ->> 'utm_medium',
                                    'campaign', v_src ->> 'utm_campaign', 'content', v_src ->> 'utm_content',
                                    'term', v_src ->> 'utm_term')), '{}'::jsonb))),
          'system')
  on conflict (id) do nothing;

  -- An inbound touch reopens a person who was "lost by hand".
  update public.contacts set stage_manual = null
   where id = v_contact and stage_manual = 'lost' and v_channel not in ('import', 'other');
  perform public.person_stage_refresh(v_contact);
  select * into c from public.contacts where id = v_contact;

  return jsonb_strip_nulls(jsonb_build_object(
    'person_id', v_contact, 'is_new', v_new, 'matched_by', v_by, 'stage', c.stage,
    'lifecycle', c.lifecycle, 'touch_id', v_touch, 'identity_id', v_identity,
    'same_phone', to_jsonb(v_others),
    'phone_owner_id', coalesce(public.phone_owner_of(p_org, nullif(c.phone_e164, '')), v_owner),
    'holder_id', case when v_holder <> v_contact then v_holder end,
    'relation', c.phone_relation,
    'ask_reception', v_ask));
end;
$$;

-- Possible duplicates leave out people already known to be family on the number.
create or replace function public.person_duplicates(p_org uuid, p_limit integer default 100)
returns table (a uuid, b uuid, phone text, a_name text, b_name text, a_lifecycle text, b_lifecycle text)
language sql
stable
security definer
set search_path = ''
as $$
  select x.id, y.id, x.phone_e164, x.full_name, y.full_name, x.lifecycle, y.lifecycle
    from public.contacts x
    join public.contacts y on y.org_id = x.org_id and y.phone_e164 = x.phone_e164 and y.id > x.id
   where x.org_id = p_org and p_org in (select public.my_org_ids())
     and coalesce(x.phone_e164, '') <> ''
     and x.deleted_at is null and y.deleted_at is null and x.merged_into_id is null and y.merged_into_id is null
     and x.lifecycle not in ('merged', 'archived') and y.lifecycle not in ('merged', 'archived')
     and coalesce(x.phone_relation, 'unknown') = 'unknown' and coalesce(y.phone_relation, 'unknown') = 'unknown'
     and public.person_same_name(x.full_name, y.full_name)
   order by greatest(x.updated_at, y.updated_at) desc
   limit least(greatest(coalesce(p_limit, 100), 1), 500)
$$;

revoke all on function public.phone_owner_of(uuid, text) from public, anon, authenticated;
grant execute on function public.phone_owner_of(uuid, text) to service_role;
revoke all on function public._phone_owner_claim(uuid, text, uuid) from public, anon, authenticated;
revoke all on function public._phone_owner_keep() from public, anon, authenticated;
revoke all on function public._phone_owner_audit() from public, anon, authenticated;
revoke all on function public.phone_people(uuid, text) from public, anon;
grant execute on function public.phone_people(uuid, text) to authenticated, service_role;
revoke all on function public.person_reach(uuid) from public, anon;
grant execute on function public.person_reach(uuid) to authenticated, service_role;
revoke all on function public.phone_set_owner(uuid, text, text, text) from public, anon;
grant execute on function public.phone_set_owner(uuid, text, text, text) to authenticated, service_role;
revoke all on function public.person_touch(uuid, jsonb) from public, anon, authenticated;
grant execute on function public.person_touch(uuid, jsonb) to service_role;
revoke all on function public.person_duplicates(uuid, integer) from public, anon;
grant execute on function public.person_duplicates(uuid, integer) to authenticated;

-- Every number gets its owner once: a registered person who holds it (as phone2, or as main number), oldest first.
insert into public.phone_owners (id, org_id, phone_e164, contact_id)
select distinct on (x.org_id, n.p) public._uuid_v5(x.org_id::text || 'phone_owner|' || n.p), x.org_id, n.p, x.id
  from public.contacts x
  cross join lateral (values (nullif(x.phone_e164, ''), 1), (nullif(x.phone2, ''), 0)) n(p, main)
 where n.p is not null and x.deleted_at is null and x.merged_into_id is null
   and x.lifecycle not in ('merged', 'archived')
 order by x.org_id, n.p, (x.lifecycle = 'lead'), n.main, x.created_at
on conflict (id) do nothing;

do $$
begin
  if not exists (select 1 from pg_publication_tables where pubname = 'powersync' and tablename = 'phone_owners') then
    alter publication powersync add table public.phone_owners;
  end if;
end $$;

-- merge_contact (the PC's upload of a person) takes phone_relation and phone_preferred, last-wins like the others.
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_contact(uuid,text,jsonb,timestamptz)'::regprocedure);
  v_new text := v_def;
  pairs text[][] := array[
    array[$a$'payer_id', 'payer_member_no', 'spoken_name'];$a$,
          $a$'payer_id', 'payer_member_no', 'spoken_name', 'phone_relation', 'phone_preferred'];$a$],
    array[$a$guardian_phone_e164, guardian_relation, payer_id, payer_member_no)$a$,
          $a$guardian_phone_e164, guardian_relation, payer_id, payer_member_no, phone_relation, phone_preferred)$a$],
    array[$a$nullif(p_data ->> 'payer_member_no', ''))$a$,
          $a$nullif(p_data ->> 'payer_member_no', ''), nullif(p_data ->> 'phone_relation', ''),
      nullif(p_data ->> 'phone_preferred', ''))$a$],
    array[$a$spoken_name = nullif(btrim(v_new.spoken_name), '')$a$,
          $a$spoken_name = nullif(btrim(v_new.spoken_name), ''),
        phone_relation = v_new.phone_relation, phone_preferred = v_new.phone_preferred$a$]
  ];
  i int;
begin
  if v_def like '%phone_preferred%' then
    return;
  end if;
  for i in 1 .. array_length(pairs, 1) loop
    if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
      raise exception 'merge_contact anchor % not found exactly once', i;
    end if;
    v_new := replace(v_new, pairs[i][1], pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;

revoke all on function public.merge_contact(uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_contact(uuid, text, jsonb, timestamptz) to authenticated;
