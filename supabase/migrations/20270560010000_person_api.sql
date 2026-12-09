-- specs/031 Person API: ONE person record (public.contacts) for leads and patients.
--  * phone_e164(text, region): one normaliser for every source (+20 / 0020 / 0 prefixes, spaces, Arabic digits, Gulf).
--  * contacts.stage: the person's lifecycle stage, worked out from real events (booking, attendance, treatment),
--    never from the screen that created the record. Manual "lost" / "contacted" with a reason, audited.
--  * person_touch(org, touch): the single ingestion entry point. Every source (website form, online booking,
--    WhatsApp / Messenger / Instagram message, comment, Meta lead form, phone call, walk-in) calls it with what it
--    knows and gets the person id back. Idempotent.
--  * person_card(contact): the person's CRM summary for server-side callers and the app.
-- Additive only: new columns, new functions, new triggers. `lifecycle` keeps its meaning (lead / active / ...).

-- ── 1. Phone ────────────────────────────────────────────────────────────────────────────────────────────────
create or replace function public.phone_e164(p_text text, p_region text default 'EG')
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_raw text := translate(coalesce(p_text, ''), U&'\0660\0661\0662\0663\0664\0665\0666\0667\0668\0669\06F0\06F1\06F2\06F3\06F4\06F5\06F6\06F7\06F8\06F9',
                          '01234567890123456789');
  v_plus boolean := btrim(v_raw) like '+%';
  d text := regexp_replace(v_raw, '\D', '', 'g');
  r text := upper(coalesce(nullif(btrim(p_region), ''), 'EG'));
  v_dial text;
begin
  if d = '' then return null; end if;
  if d like '00%' then
    d := substr(d, 3);
    v_plus := true;
  end if;
  if not v_plus then
    -- A full international number typed without "+": the known dial codes of the markets served.
    if d ~ '^20(1[0125][0-9]{8}|[2-9][0-9]{7,8})$' or d ~ '^966[1-9][0-9]{7,8}$' or d ~ '^971[1-9][0-9]{7,8}$'
       or d ~ '^(965|974|973|968)[0-9]{8}$' then
      v_plus := true;
    end if;
  end if;
  if v_plus then
    -- "+20 010..." (the trunk 0 kept by mistake).
    if d ~ '^200?1[0125][0-9]{8}$' then return '+20' || right(d, 10); end if;
    if d ~ '^(966|971)0[1-9][0-9]{7,8}$' then d := substr(d, 1, 3) || substr(d, 5); end if;
    if char_length(d) between 8 and 15 and d !~ '^0' then return '+' || d; end if;
    return null;
  end if;
  v_dial := case r when 'EG' then '20' when 'SA' then '966' when 'AE' then '971' when 'KW' then '965'
                   when 'QA' then '974' when 'BH' then '973' when 'OM' then '968' end;
  if r = 'EG' or v_dial is null then
    if d ~ '^01[0125][0-9]{8}$' then return '+20' || substr(d, 2); end if;
    if d ~ '^1[0125][0-9]{8}$' then return '+20' || d; end if;
    if d ~ '^0[2-9][0-9]{7,8}$' then return '+20' || substr(d, 2); end if;
    if d ~ '^05[0-9]{8}$' then return '+966' || substr(d, 2); end if;
    return null;
  end if;
  if r in ('SA', 'AE') then
    if d ~ '^0[1-9][0-9]{7,8}$' then return '+' || v_dial || substr(d, 2); end if;
    if d ~ '^5[0-9]{8}$' then return '+' || v_dial || d; end if;
    return null;
  end if;
  if d ~ '^[0-9]{8}$' then return '+' || v_dial || d; end if;
  return null;
end;
$$;

-- Whether two names can be the same person: one is missing or a placeholder (a phone, a channel word), the first
-- words match, or one holds the other. "Sara" and "Ahmed" on one phone are two people.
create or replace function public.person_same_name(p_a text, p_b text)
returns boolean
language plpgsql
immutable
set search_path = ''
as $$
declare
  a text := btrim(public.search_normalize(coalesce(p_a, '')));
  b text := btrim(public.search_normalize(coalesce(p_b, '')));
begin
  if a = '' or b = '' or a ~ '^[+0-9 ]+$' or b ~ '^[+0-9 ]+$'
     or a in ('whatsapp', 'messenger', 'instagram', 'website', 'phone', 'facebook')
     or b in ('whatsapp', 'messenger', 'instagram', 'website', 'phone', 'facebook') then
    return true;
  end if;
  if a = b or split_part(a, ' ', 1) = split_part(b, ' ', 1) then return true; end if;
  return char_length(a) >= 4 and char_length(b) >= 4 and (position(a in b) > 0 or position(b in a) > 0);
end;
$$;

-- ── 2. The stage ────────────────────────────────────────────────────────────────────────────────────────────
alter table public.contacts
  add column if not exists stage text not null default 'new',
  add column if not exists stage_at timestamptz,
  add column if not exists stage_manual text,
  add column if not exists stage_reason text,
  add column if not exists stage_note text,
  add column if not exists stage_set_by uuid,
  add column if not exists stage_set_at timestamptz,
  add column if not exists last_touch_id uuid,
  add column if not exists owner_member_id uuid;

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'contacts_stage_check') then
    alter table public.contacts
      add constraint contacts_stage_check check (stage in ('new', 'contacted', 'booked', 'patient', 'in_treatment',
                                                           'dormant', 'lost', 'archived')),
      add constraint contacts_stage_manual_check check (stage_manual is null or stage_manual in ('lost', 'contacted')),
      add constraint contacts_stage_reason_check check (stage_reason is null or stage_reason in (
        'price', 'other_clinic', 'far_or_timing', 'fear', 'later', 'no_answer', 'wrong_number', 'not_interested',
        'other')),
      add constraint contacts_stage_note_check check (stage_note is null or char_length(stage_note) <= 300),
      add constraint contacts_owner_member_fk foreign key (owner_member_id, org_id)
        references public.members (id, org_id);
  end if;
end $$;

create index if not exists contacts_org_stage_idx on public.contacts (org_id, stage) where deleted_at is null;
create index if not exists contacts_owner_member_idx on public.contacts (owner_member_id, org_id)
  where owner_member_id is not null;
create index if not exists contacts_phone2_idx on public.contacts (org_id, phone2) where phone2 is not null;

-- The stage of one person from what really happened. Order: archived, lost by hand, in treatment, patient /
-- dormant (came at least once), booked, lost, contacted, new. specs/031 "Person API" holds the same table.
create or replace function public.person_stage(p_contact uuid)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  c public.contacts;
  v_ids uuid[];
  v_today date;
  v_months int;
  v_last timestamptz;
  v_upcoming boolean;
  v_booked boolean;
  v_plan boolean;
begin
  select * into c from public.contacts where id = p_contact;
  if c.id is null then return null; end if;
  if c.lifecycle in ('merged', 'archived') or c.deleted_at is not null then return 'archived'; end if;
  if c.stage_manual = 'lost' then return 'lost'; end if;

  select array_agg(x.id) into v_ids from public.contacts x
   where x.org_id = c.org_id and (x.id = c.id or x.merged_into_id = c.id);
  select (now() at time zone coalesce(o.timezone, 'Africa/Cairo'))::date,
         coalesce(nullif(o.settings #>> '{crm,dormant_months}', '')::int, 12)
    into v_today, v_months
    from public.organizations o where o.id = c.org_id;

  select max(t) into v_last from (
    select max(v.visited_at) t from public.visits v
     where v.org_id = c.org_id and v.contact_id = any (v_ids) and v.deleted_at is null
    union all
    select max(coalesce(q.done_at, q.in_room_at, q.arrived_at)) from public.queue_tickets q
     where q.org_id = c.org_id and q.contact_id = any (v_ids) and q.deleted_at is null
       and q.status in ('in_room', 'done')) s;
  select exists (select 1 from public.appointments a
                  where a.org_id = c.org_id and a.contact_id = any (v_ids) and a.deleted_at is null
                    and a.status in ('booked', 'confirmed', 'arrived', 'in_room') and a.date >= v_today),
         exists (select 1 from public.appointments a
                  where a.org_id = c.org_id and a.contact_id = any (v_ids) and a.deleted_at is null
                    and a.status <> 'requested')
    into v_upcoming, v_booked;
  v_plan := public._person_in_treatment(c.org_id, v_ids);

  if v_plan and (v_last is not null or v_booked) then return 'in_treatment'; end if;
  if v_last is not null then
    if v_upcoming or v_last >= now() - make_interval(months => v_months) then return 'patient'; end if;
    return 'dormant';
  end if;
  if v_upcoming then return 'booked'; end if;
  if c.temperature = 'not_interested'
     or (exists (select 1 from public.opportunities o where o.org_id = c.org_id and o.contact_id = any (v_ids)
                  and o.deleted_at is null and o.stage = 'lost')
         and not exists (select 1 from public.opportunities o where o.org_id = c.org_id
                  and o.contact_id = any (v_ids) and o.deleted_at is null and o.stage <> 'lost')) then
    return 'lost';
  end if;
  if v_plan then return 'in_treatment'; end if;
  if c.stage_manual = 'contacted' or c.talked_at is not null or v_booked then return 'contacted'; end if;
  return 'new';
end;
$$;

-- Whether the person has treatment still to do. Replaced by the treatment-plans migration (accepted plans with
-- steps left); until then an open journey at the stage "plan".
create or replace function public._person_in_treatment(p_org uuid, p_ids uuid[])
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.opportunities o
                  where o.org_id = p_org and o.contact_id = any (p_ids) and o.deleted_at is null and o.stage = 'plan')
$$;

create or replace function public.person_stage_refresh(p_contact uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_root uuid;
  v text;
begin
  if p_contact is null then return null; end if;
  select coalesce(c.merged_into_id, c.id) into v_root from public.contacts c where c.id = p_contact;
  if v_root is null then return null; end if;
  v := public.person_stage(v_root);
  update public.contacts c set stage = v, stage_at = now() where c.id = v_root and c.stage is distinct from v;
  return v;
end;
$$;

-- A real event after "lost by hand" reopens the person: events in any order end on the same stage.
create or replace function public._person_stage_event()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_status text := to_jsonb(new) ->> 'status';
begin
  if new.contact_id is null then return null; end if;
  if tg_table_name = 'appointments' and v_status = 'requested' then
    return null;
  end if;
  -- a booking made, an arrival, a visit: the person is back
  if (tg_table_name = 'appointments' and ((tg_op = 'INSERT' and v_status in ('booked', 'confirmed'))
                                          or v_status in ('arrived', 'in_room', 'done')))
     or (tg_table_name in ('queue_tickets', 'visits') and tg_op = 'INSERT') then
    update public.contacts c set stage_manual = null
     where c.id in (new.contact_id, (select x.merged_into_id from public.contacts x where x.id = new.contact_id))
       and c.stage_manual = 'lost';
  end if;
  perform public.person_stage_refresh(new.contact_id);
  return null;
end;
$$;

drop trigger if exists appointments_person_stage on public.appointments;
create trigger appointments_person_stage after insert or update of status, date, contact_id, deleted_at
  on public.appointments for each row execute function public._person_stage_event();
drop trigger if exists queue_tickets_person_stage on public.queue_tickets;
create trigger queue_tickets_person_stage after insert or update of status, contact_id, deleted_at
  on public.queue_tickets for each row execute function public._person_stage_event();
drop trigger if exists visits_person_stage on public.visits;
create trigger visits_person_stage after insert or update of contact_id, deleted_at
  on public.visits for each row execute function public._person_stage_event();
drop trigger if exists opportunities_person_stage on public.opportunities;
create trigger opportunities_person_stage after insert or update of stage, contact_id, deleted_at
  on public.opportunities for each row execute function public._person_stage_event();

create or replace function public._person_stage_self()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.person_stage_refresh(new.id);
  if tg_op = 'UPDATE' and old.merged_into_id is distinct from new.merged_into_id and new.merged_into_id is not null then
    perform public.person_stage_refresh(new.merged_into_id);
  end if;
  return null;
end;
$$;

drop trigger if exists contacts_person_stage on public.contacts;
create trigger contacts_person_stage
  after insert or update of lifecycle, talked_at, temperature, stage_manual, merged_into_id, deleted_at
  on public.contacts for each row execute function public._person_stage_self();

-- Nightly: people whose last visit crossed the dormant line, and bookings whose day passed.
create or replace function public.person_stage_nightly()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  r record;
  n integer := 0;
begin
  for r in select c.id, c.stage from public.contacts c
            where c.deleted_at is null and c.merged_into_id is null and c.stage in ('patient', 'booked', 'in_treatment')
  loop
    if public.person_stage_refresh(r.id) is distinct from r.stage then n := n + 1; end if;
  end loop;
  return n;
end;
$$;

-- Set or clear the stage by hand: 'lost' (with a reason), 'contacted', or null to go back to the worked-out one.
create or replace function public.person_set_stage(p_contact uuid, p_stage text, p_reason text default null,
                                                   p_note text default null)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.contacts;
  v_member uuid;
  v text;
begin
  select * into c from public.contacts where id = p_contact;
  if c.id is null then raise exception 'not_found' using errcode = 'P0001'; end if;
  v_member := public.my_member_id(c.org_id);
  if v_member is null or not public.has_permission(c.org_id, 'patients.edit') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_stage is not null and p_stage not in ('lost', 'contacted') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  if p_stage = 'lost' and p_reason is null then
    raise exception 'reason_needed' using errcode = 'P0001';
  end if;
  update public.contacts set stage_manual = p_stage,
         stage_reason = case when p_stage = 'lost' then p_reason end,
         stage_note = case when p_stage is null then null else left(nullif(btrim(coalesce(p_note, '')), ''), 300) end,
         stage_set_by = v_member, stage_set_at = now(), updated_at = now(), updated_by = v_member
   where id = c.id;
  v := public.person_stage_refresh(c.id);
  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
  values (c.org_id, v_member, 'contacts', c.id, 'person_stage_set',
          jsonb_strip_nulls(jsonb_build_object('from', c.stage, 'to', v, 'manual', p_stage, 'reason', p_reason)),
          v_member, v_member);
  insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, actor_member_id, data, source)
  values (gen_random_uuid(), c.org_id, c.id, 'stage_set', now(), v_member,
          jsonb_strip_nulls(jsonb_build_object('from', c.stage, 'to', v, 'reason', p_reason, 'note', p_note)), 'manual');
  return v;
end;
$$;

-- Who looks after this person (null = nobody in particular).
create or replace function public.person_assign(p_contact uuid, p_member uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.contacts;
  v_member uuid;
begin
  select * into c from public.contacts where id = p_contact;
  if c.id is null then raise exception 'not_found' using errcode = 'P0001'; end if;
  v_member := public.my_member_id(c.org_id);
  if v_member is null or not public.has_permission(c.org_id, 'patients.edit') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_member is not null and not exists (select 1 from public.members m where m.id = p_member and m.org_id = c.org_id) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  update public.contacts set owner_member_id = p_member, updated_at = now(), updated_by = v_member where id = c.id;
  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
  values (c.org_id, v_member, 'contacts', c.id, 'person_assigned',
          jsonb_build_object('from', c.owner_member_id, 'to', p_member), v_member, v_member);
end;
$$;

-- ── 3. The single entry point ───────────────────────────────────────────────────────────────────────────────
-- p_touch keys (all optional except channel):
--   channel        'whatsapp' | 'messenger' | 'instagram' | 'comment' | 'form' | 'online_booking' | 'lead_form' |
--                  'call' | 'walk_in' | 'import' | 'other'
--   phone          as typed, any format;  region  'EG' | 'SA' | 'AE' | ... (default: the clinic's country, then EG)
--   platform_user_id   the person's id on the platform (PSID, IGSID, WhatsApp BSUID) for whatsapp / messenger /
--                  instagram / comment (a comment's channel identity is messenger or instagram: pass
--                  identity_channel)
--   identity_channel   'whatsapp' | 'messenger' | 'instagram' when channel is 'comment' or 'lead_form'
--   name, email
--   source         { ad_id, click_id, campaign, headline, url, type ('ad' | 'post' | 'page' | 'direct'),
--                    utm_source, utm_medium, utm_campaign, utm_content, utm_term }
--   consent        { channel ('whatsapp' | 'sms' | 'call' | 'email'), status ('agreed' | 'refused') }
--   event          { key (event_type_key, default 'person_touched'), data {...} }
--   idempotency_key    the source's own id of this touch (message id, leadgen id, submission id). A repeat with the
--                  same key changes nothing and answers the same person.
--   occurred_at    when it happened (default now)
-- Answers { person_id, is_new, matched_by ('identity' | 'phone' | 'new' | 'seen'), stage, lifecycle, touch_id,
--           same_phone: [ids of other people on that phone] }.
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
  v_email text := lower(nullif(btrim(coalesce(p_touch ->> 'email', '')), ''));
  v_src jsonb := case when jsonb_typeof(p_touch -> 'source') = 'object' then p_touch -> 'source' else '{}'::jsonb end;
  v_key text := nullif(p_touch ->> 'idempotency_key', '');
  v_event_key text := coalesce(nullif(p_touch #>> '{event,key}', ''), 'person_touched');
  v_region text;
  v_phone text;
  v_at timestamptz;
  v_event uuid;
  v_contact uuid;
  v_identity uuid;
  v_by text;
  v_new boolean := false;
  v_touch uuid;
  v_others uuid[];
  v_label text;
  v_prefix text;
  v_ad text;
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
      select * into c from public.contacts where id = v_contact;
      if c.merged_into_id is not null then
        select * into c from public.contacts where id = c.merged_into_id;
      end if;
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

  -- 1. The platform identity.
  if v_puid is not null and v_ichannel in ('whatsapp', 'messenger', 'instagram') then
    select i.id, i.contact_id into v_identity, v_contact from public.channel_identities i
     where i.org_id = p_org and i.channel = v_ichannel and i.deleted_at is null
       and (i.address = v_puid or i.platform_user_id = v_puid)
     order by (i.contact_id is null) limit 1;
    if v_contact is not null then v_by := 'identity'; end if;
  end if;
  if v_contact is null and v_phone is not null and v_ichannel = 'whatsapp' then
    select i.id, i.contact_id into v_identity, v_contact from public.channel_identities i
     where i.org_id = p_org and i.channel = 'whatsapp' and i.address = v_phone and i.deleted_at is null;
    if v_contact is not null then v_by := 'identity'; end if;
  end if;

  -- 2. The phone: the person on it whose name can be the same (a registered patient before a lead, the oldest
  --    first). Different names on one phone stay different people (a family phone).
  if v_phone is not null then
    select array_agg(x.id) into v_others from public.contacts x
     where x.org_id = p_org and x.deleted_at is null and x.merged_into_id is null
       and x.lifecycle not in ('merged', 'archived') and (x.phone_e164 = v_phone or x.phone2 = v_phone);
    if v_contact is null then
      select x.id into v_contact from public.contacts x
       where x.id = any (coalesce(v_others, '{}'::uuid[])) and public.person_same_name(v_name, x.full_name)
       order by (x.lifecycle = 'lead'), x.created_at limit 1;
      if v_contact is not null then v_by := 'phone'; end if;
    end if;
  end if;

  -- 3. Nobody: a new person, as a lead.
  if v_contact is null then
    v_label := case v_channel when 'messenger' then 'Messenger' when 'instagram' then 'Instagram'
                 when 'whatsapp' then 'WhatsApp' when 'comment' then 'Facebook' when 'call' then 'Phone'
                 when 'walk_in' then 'Phone' else 'Website' end;
    v_prefix := case v_channel when 'messenger' then 'FB-' when 'instagram' then 'IG-' when 'whatsapp' then 'WA-'
                  when 'comment' then 'CM-' when 'call' then 'TEL-' when 'walk_in' then 'WI-'
                  when 'lead_form' then 'AD-' when 'import' then 'IMP-' else 'WEB-' end;
    v_contact := gen_random_uuid();
    insert into public.contacts (id, org_id, code, full_name, phone_e164, email, source, lifecycle)
    values (v_contact, p_org, v_prefix || upper(substr(md5(v_contact::text), 1, 8)),
            case when char_length(coalesce(v_name, '')) >= 2 then v_name else coalesce(v_phone, v_label) end,
            coalesce(v_phone, ''), v_email,
            case when v_channel in ('online_booking', 'lead_form') then 'form' else v_channel end, 'lead');
    insert into public.opportunities (id, org_id, contact_id, subject_kind, stage, opened_at, stage_at)
    values (gen_random_uuid(), p_org, v_contact, 'free', 'lead', v_at, v_at);
    insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, data, source)
    values (gen_random_uuid(), p_org, v_contact, 'lead_created', v_at, jsonb_build_object('channel', v_channel),
            'system');
    v_new := true;
    v_by := 'new';
  end if;

  select * into c from public.contacts where id = v_contact;
  if c.merged_into_id is not null then
    select * into c from public.contacts where id = c.merged_into_id;
    v_contact := c.id;
  end if;
  v_others := array_remove(coalesce(v_others, '{}'::uuid[]), v_contact);

  -- What the touch teaches about a person who had a placeholder: the phone, the e-mail, a real name.
  update public.contacts x
     set phone_e164 = case when coalesce(x.phone_e164, '') = '' and v_phone is not null then v_phone else x.phone_e164 end,
         email = coalesce(x.email, v_email),
         full_name = case when x.lifecycle = 'lead' and char_length(coalesce(v_name, '')) >= 2
                               and (x.full_name ~ '^[+0-9 ]+$'
                                    or x.full_name in ('WhatsApp', 'Messenger', 'Instagram', 'Website', 'Phone', 'Facebook'))
                          then v_name else x.full_name end,
         updated_at = now()
   where x.id = v_contact
     and ((coalesce(x.phone_e164, '') = '' and v_phone is not null) or (x.email is null and v_email is not null)
          or (x.lifecycle = 'lead' and char_length(coalesce(v_name, '')) >= 2
              and (x.full_name ~ '^[+0-9 ]+$'
                   or x.full_name in ('WhatsApp', 'Messenger', 'Instagram', 'Website', 'Phone', 'Facebook'))));

  -- The platform identity belongs to this person from now on.
  if v_puid is not null and v_ichannel in ('whatsapp', 'messenger', 'instagram') then
    if v_identity is null then
      insert into public.channel_identities (id, org_id, channel, address, platform_user_id, profile_name, contact_id,
                                             wa_state)
      values (gen_random_uuid(), p_org, v_ichannel, v_puid, v_puid, v_name, v_contact,
              case when v_ichannel = 'whatsapp' then 'unknown' else 'confirmed' end)
      on conflict do nothing
      returning id into v_identity;
    else
      update public.channel_identities set contact_id = v_contact, updated_at = now()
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

  -- Consent, when the source asked for it.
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

  -- The touch on the person's timeline (also the idempotency record).
  insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, data, source)
  values (v_event, p_org, v_contact, left(v_event_key, 60), v_at,
          jsonb_strip_nulls(coalesce(case when jsonb_typeof(p_touch #> '{event,data}') = 'object'
                                          then p_touch #> '{event,data}' end, '{}'::jsonb)
            || jsonb_build_object('channel', v_channel, 'name_given', v_name, 'touch_id', v_touch,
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

  return jsonb_build_object('person_id', v_contact, 'is_new', v_new, 'matched_by', v_by, 'stage', c.stage,
                            'lifecycle', c.lifecycle, 'touch_id', v_touch, 'identity_id', v_identity,
                            'same_phone', to_jsonb(v_others));
end;
$$;

-- ── 4. Leads and patients on one phone are one person ───────────────────────────────────────────────────────
-- When a patient is registered (or their phone changes) and exactly one registered person holds that phone, the
-- leads on it whose name can be the same are folded into the patient, with the shared fold (ledger, audit, event).
-- Different names, or several patients on the phone, are left for reception's explicit choice.
create or replace function public._person_fold_leads()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  l record;
begin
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
  loop
    perform public._fold_contact(new.org_id, new.id, l.id, null, 'auto_wa',
      'auto: the lead''s phone and name matched a patient', '[]'::jsonb, now(),
      public._uuid_v5('merge' || least(new.id, l.id)::text || greatest(new.id, l.id)::text));
  end loop;
  return null;
end;
$$;

drop trigger if exists contacts_person_fold_leads on public.contacts;
create trigger contacts_person_fold_leads after insert or update of phone_e164, lifecycle
  on public.contacts for each row execute function public._person_fold_leads();

-- People who look like the same person twice: one phone, names that can be the same (family members with
-- different names are not listed). For the "possible duplicates" list and its one-click merge.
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
     and public.person_same_name(x.full_name, y.full_name)
   order by greatest(x.updated_at, y.updated_at) desc
   limit least(greatest(coalesce(p_limit, 100), 1), 500)
$$;

-- ── 5. The person's card ────────────────────────────────────────────────────────────────────────────────────
-- A compact 360 summary (no money): who, stage, where from, what is next. The app builds its own card from the
-- local database; this is for server-side callers (AI replies, flows) and online tools.
create or replace function public.person_card(p_contact uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  c public.contacts;
  v_ids uuid[];
  v_today date;
  v_next record;
  v_last timestamptz;
  v_no_shows int;
  v_first jsonb;
  v_lasttouch jsonb;
  v_action text;
begin
  select * into c from public.contacts where id = p_contact;
  if c.id is null then return null; end if;
  if c.merged_into_id is not null then
    select * into c from public.contacts where id = c.merged_into_id;
  end if;
  if coalesce(auth.role(), '') <> 'service_role' and c.org_id not in (select public.my_org_ids()) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  select array_agg(x.id) into v_ids from public.contacts x
   where x.org_id = c.org_id and (x.id = c.id or x.merged_into_id = c.id);
  select (now() at time zone coalesce(o.timezone, 'Africa/Cairo'))::date into v_today
    from public.organizations o where o.id = c.org_id;
  select a.id, a.date, a.starts, a.status, a.confirm_state, a.doctor_id into v_next from public.appointments a
   where a.org_id = c.org_id and a.contact_id = any (v_ids) and a.deleted_at is null
     and a.status in ('requested', 'booked', 'confirmed') and a.date >= v_today
   order by a.date, a.starts limit 1;
  select max(v.visited_at) into v_last from public.visits v
   where v.org_id = c.org_id and v.contact_id = any (v_ids) and v.deleted_at is null;
  select count(*) into v_no_shows from public.appointments a
   where a.org_id = c.org_id and a.contact_id = any (v_ids) and a.deleted_at is null and a.status = 'no_show';
  select jsonb_strip_nulls(jsonb_build_object('channel', t.channel, 'type', t.source_type, 'ad_id', t.ad_id,
           'headline', t.headline, 'url', t.source_url, 'at', t.touched_at)) into v_first
    from public.ad_touches t where t.id = c.first_touch_id;
  select jsonb_strip_nulls(jsonb_build_object('channel', t.channel, 'type', t.source_type, 'ad_id', t.ad_id,
           'headline', t.headline, 'url', t.source_url, 'at', t.touched_at)) into v_lasttouch
    from public.ad_touches t where t.id = coalesce(c.last_touch_id, c.first_touch_id);

  v_action := case
    when v_next.id is not null and v_next.status = 'requested' then 'confirm_request'
    when v_next.id is not null and v_next.date <= v_today + 1 and coalesce(v_next.confirm_state, '') <> 'confirmed'
      then 'confirm_booking'
    when v_next.id is not null then 'none'
    when c.stage = 'new' then 'call_lead'
    when c.stage = 'contacted' then 'book'
    when c.stage = 'in_treatment' then 'book_next_step'
    when c.stage = 'dormant' then 'recall'
    when c.stage = 'patient' and v_last < now() - interval '6 months' then 'recall'
    else 'none' end;

  return jsonb_strip_nulls(jsonb_build_object(
    'person_id', c.id, 'code', c.code, 'name', c.full_name, 'phone', nullif(c.phone_e164, ''), 'phone2', c.phone2,
    'email', c.email, 'lifecycle', c.lifecycle, 'stage', c.stage, 'stage_at', c.stage_at,
    'stage_reason', c.stage_reason, 'temperature', c.temperature, 'do_not_message', c.do_not_message,
    'owner_member_id', c.owner_member_id, 'source', c.source, 'first_touch', v_first, 'last_touch', v_lasttouch,
    'last_visit_at', v_last, 'no_shows', v_no_shows,
    'next_booking', case when v_next.id is not null then jsonb_build_object('id', v_next.id, 'date', v_next.date,
                         'starts', v_next.starts, 'status', v_next.status, 'doctor_id', v_next.doctor_id) end,
    'next_action', v_action,
    'identities', (select jsonb_agg(jsonb_build_object('channel', i.channel, 'address', i.address,
                                                       'name', i.profile_name))
                     from public.channel_identities i
                    where i.org_id = c.org_id and i.contact_id = any (v_ids) and i.deleted_at is null)));
end;
$$;

revoke all on function public.phone_e164(text, text) from public, anon;
grant execute on function public.phone_e164(text, text) to authenticated, service_role;
revoke all on function public.person_same_name(text, text) from public, anon;
grant execute on function public.person_same_name(text, text) to authenticated, service_role;
revoke all on function public.person_stage(uuid) from public, anon, authenticated;
revoke all on function public._person_in_treatment(uuid, uuid[]) from public, anon, authenticated;
revoke all on function public.person_stage_refresh(uuid) from public, anon, authenticated;
revoke all on function public._person_stage_event() from public, anon, authenticated;
revoke all on function public._person_stage_self() from public, anon, authenticated;
revoke all on function public._person_fold_leads() from public, anon, authenticated;
revoke all on function public.person_stage_nightly() from public, anon, authenticated;
revoke all on function public.person_touch(uuid, jsonb) from public, anon, authenticated;
grant execute on function public.person_touch(uuid, jsonb) to service_role;
grant execute on function public.person_stage(uuid) to service_role;
grant execute on function public.person_stage_refresh(uuid) to service_role;
revoke all on function public.person_set_stage(uuid, text, text, text) from public, anon;
grant execute on function public.person_set_stage(uuid, text, text, text) to authenticated;
revoke all on function public.person_assign(uuid, uuid) from public, anon;
grant execute on function public.person_assign(uuid, uuid) to authenticated;
revoke all on function public.person_duplicates(uuid, integer) from public, anon;
grant execute on function public.person_duplicates(uuid, integer) to authenticated;
revoke all on function public.person_card(uuid) from public, anon;
grant execute on function public.person_card(uuid) to authenticated, service_role;

-- Every person gets their stage once.
update public.contacts c set stage = public.person_stage(c.id), stage_at = now()
 where c.stage is distinct from public.person_stage(c.id);

select cron.schedule('person-stage-nightly', '50 1 * * *', 'select public.person_stage_nightly()')
 where not exists (select 1 from cron.job where jobname = 'person-stage-nightly');
