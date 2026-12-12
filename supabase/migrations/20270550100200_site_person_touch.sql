-- Spec 030 (builder round, person logic): the website goes through the ONE person entry point (`person_touch`, spec 031).
--
-- Before: `site_form_submit` and `site_book` resolved the person with a private matcher, wrote their own touch and
-- timeline line, never recorded consent, and a parent booking for a child on the family phone landed in the parent's
-- file. Now:
--   * `_site_phone(org, text)`       the one normaliser (`phone_e164`, the clinic's region) for every website phone.
--   * `_site_lookup(org, phone, name, for_other)`  read-only look-up with the SAME matching as `person_touch`
--                                    (phone, then `person_same_name`; for "someone else" the name must really match),
--                                    used for the booking rules and the Desk line.
--   * `_site_touch(...)`             ONE small wrapper around `person_touch`. It forwards `for_other` / `relation` /
--                                    `person_name` (the parameters agent core adds). Until `person_touch` itself
--                                    understands them, "for someone else" is resolved HERE: the person is a separate file
--                                    on the SAME phone, attached to the person who holds the phone (guardian link); the
--                                    holder stays the primary owner. The touch, the timeline line and the consent are
--                                    written the same way. Remove the bypass when core's parameters land.
--   * consent: the form's consent line is recorded for the phone (call + WhatsApp).
--   * the Desk line says: new / lead / patient, same phone as <file>, for <relation> of <owner>.
-- `site_form_submit` / `site_book` are patched in place; the patch stops loudly when a definition is not the one it
-- expects. Additive: create or replace only.

create or replace function public._site_phone(p_org uuid, p_text text)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v text;
begin
  v := public.phone_e164(case when char_length(coalesce(p_text, '')) <= 40 then p_text end,
                         coalesce(nullif((select o.settings ->> 'country' from public.organizations o where o.id = p_org), ''), 'EG'));
  return case when v ~ '^\+[0-9]{8,15}$' then v end;
end;
$$;

create or replace function public._site_placeholder(p_name text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select coalesce(btrim(p_name), '') = '' or btrim(p_name) ~ '^[+0-9 ]+$'
      or lower(btrim(p_name)) in ('whatsapp', 'messenger', 'instagram', 'website', 'phone', 'facebook')
$$;

-- Read-only: who is on this phone, the way `person_touch` would find them.
create or replace function public._site_lookup(p_org uuid, p_phone text, p_name text, p_for_other boolean default false)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r record;
  v_n integer := 0;
  v_file text;
begin
  if p_phone is null or p_phone !~ '^\+[0-9]{8,15}$' then
    return jsonb_build_object('person', 'new', 'same_phone', 0);
  end if;
  select count(*) into v_n from public.contacts c
   where c.org_id = p_org and c.deleted_at is null and c.merged_into_id is null
     and c.lifecycle not in ('merged', 'archived') and (c.phone_e164 = p_phone or c.phone2 = p_phone);
  if v_n = 0 then
    return jsonb_build_object('person', 'new', 'same_phone', 0);
  end if;
  select c.id, c.full_name, c.lifecycle into r from public.contacts c
   where c.org_id = p_org and c.deleted_at is null and c.merged_into_id is null
     and c.lifecycle not in ('merged', 'archived') and (c.phone_e164 = p_phone or c.phone2 = p_phone)
     and case when p_for_other then not public._site_placeholder(c.full_name) and public._site_name_like(c.full_name, p_name)
              else public.person_same_name(p_name, c.full_name) end
   order by (c.lifecycle = 'lead'), c.created_at
   limit 1;
  if r.id is null then
    select c.full_name into v_file from public.contacts c
     where c.org_id = p_org and c.deleted_at is null and c.merged_into_id is null
       and c.lifecycle not in ('merged', 'archived') and (c.phone_e164 = p_phone or c.phone2 = p_phone)
     order by (c.lifecycle = 'lead'), c.created_at limit 1;
    return jsonb_build_object('person', 'new', 'same_phone', v_n, 'file_name', v_file);
  end if;
  return jsonb_build_object('contact_id', r.id, 'person', case when r.lifecycle = 'lead' then 'lead' else 'patient' end,
                            'lifecycle', r.lifecycle,
                            'name_differs', not public._site_placeholder(r.full_name) and not public._site_placeholder(p_name)
                                            and not public._site_name_like(r.full_name, p_name),
                            'same_phone', v_n, 'file_name', r.full_name);
end;
$$;

-- The old three-argument entry keeps answering (the earlier migration's callers), through the same look-up.
create or replace function public._site_person(p_org uuid, p_phone text, p_name text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$ select public._site_lookup(p_org, p_phone, p_name, false) $$;

create or replace function public._site_source(p_source jsonb, p_ad text, p_click text, p_page text, p_url text)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select jsonb_strip_nulls(jsonb_build_object(
    'ad_id', p_ad, 'click_id', p_click,
    'headline', left(coalesce(p_source ->> 'utm_campaign', 'page:' || case when coalesce(p_page, '') = '' then 'home' else p_page end), 300),
    'url', p_url, 'type', case when p_ad is not null then 'ad' else 'page' end,
    'utm_source', p_source ->> 'utm_source', 'utm_medium', p_source ->> 'utm_medium',
    'utm_campaign', p_source ->> 'utm_campaign', 'utm_content', p_source ->> 'utm_content'))
$$;

-- The consent line of the form, kept on the phone: "the clinic contacts me by phone or WhatsApp about my request".
create or replace function public._site_consent(p_org uuid, p_phone text, p_at timestamptz)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.channel_consents (id, org_id, channel, address, status, source, changed_at)
  select gen_random_uuid(), p_org, ch, p_phone, 'agreed', 'patient_request', p_at
    from unnest(array['call', 'whatsapp']) ch
   where p_phone is not null
  on conflict (org_id, channel, address) do update
    set status = excluded.status, source = excluded.source, changed_at = excluded.changed_at, updated_at = now()
    where public.channel_consents.changed_at <= excluded.changed_at
$$;

create or replace function public._site_touch(p_org uuid, p_touch jsonb, p_for_other boolean default false,
                                              p_relation text default null, p_booker text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_phone text := p_touch ->> 'phone';
  v_name text := p_touch ->> 'name';
  v_channel text := coalesce(p_touch ->> 'channel', 'form');
  v_key text := nullif(p_touch ->> 'idempotency_key', '');
  v_src jsonb := case when jsonb_typeof(p_touch -> 'source') = 'object' then p_touch -> 'source' else '{}'::jsonb end;
  v_res jsonb;
  v_owner uuid;
  v_owner_name text;
  v_child uuid;
  v_new boolean := false;
  v_touch uuid;
  v_event uuid;
  v_others uuid[];
  v_ad text;
  v_at timestamptz := now();
  v_rel text := case when p_relation in ('child', 'spouse', 'parent', 'other') then p_relation end;
begin
  if not coalesce(p_for_other, false) then
    v_res := public.person_touch(p_org, p_touch);
    perform public._site_consent(p_org, v_phone, v_at);
    return v_res;
  end if;

  -- "For someone else": one person at a time per phone, like person_touch.
  perform pg_advisory_xact_lock(hashtextextended(p_org::text || coalesce(v_phone, ''), 0));

  -- 1. Who holds the phone: the booker when they gave their name, else the person already on it.
  if nullif(btrim(coalesce(p_booker, '')), '') is not null then
    v_res := public.person_touch(p_org, jsonb_build_object('channel', v_channel, 'phone', v_phone, 'name', p_booker,
                                                            'idempotency_key', coalesce(v_key, gen_random_uuid()::text) || ':owner'));
    v_owner := (v_res ->> 'person_id')::uuid;
  else
    select c.id into v_owner from public.contacts c
     where c.org_id = p_org and c.deleted_at is null and c.merged_into_id is null and c.lifecycle not in ('merged', 'archived')
       and (c.phone_e164 = v_phone or c.phone2 = v_phone) and not public._site_name_like(c.full_name, v_name)
     order by (c.lifecycle = 'lead'), c.created_at limit 1;
  end if;

  -- 2. The person the visit is for: a file on this phone that really carries the name, else a new one.
  select c.id into v_child from public.contacts c
   where c.org_id = p_org and c.deleted_at is null and c.merged_into_id is null and c.lifecycle not in ('merged', 'archived')
     and (c.phone_e164 = v_phone or c.phone2 = v_phone) and c.id is distinct from v_owner
     and not public._site_placeholder(c.full_name) and public._site_name_like(c.full_name, v_name)
   order by (c.lifecycle = 'lead'), c.created_at limit 1;
  if v_child is null then
    v_child := public._grow_new_lead(p_org, v_name, v_phone, 'form');
    v_new := true;
  end if;
  select c.full_name into v_owner_name from public.contacts c where c.id = v_owner;
  if v_owner is not null then
    update public.contacts n
       set guardian_contact_id = o.id, guardian_name = o.full_name, guardian_phone_e164 = v_phone,
           guardian_relation = coalesce(n.guardian_relation, v_rel), family_id = coalesce(n.family_id, o.family_id),
           updated_at = now()
      from public.contacts o
     where n.id = v_child and o.id = v_owner and n.guardian_contact_id is null;
  end if;

  -- 3. The touch, the timeline line (same ids as person_touch) and the stage.
  v_ad := case when coalesce(v_src ->> 'ad_id', '') ~ '^[0-9]{1,30}$' then v_src ->> 'ad_id' end;
  v_touch := gen_random_uuid();
  insert into public.ad_touches (id, org_id, contact_id, channel, ad_id, click_id, headline, source_url, source_type, touched_at)
  values (v_touch, p_org, v_child, 'form', v_ad, left(nullif(v_src ->> 'click_id', ''), 300),
          left(coalesce(nullif(v_src ->> 'headline', ''), nullif(v_src ->> 'utm_campaign', ''), nullif(v_src ->> 'utm_source', '')), 300),
          left(nullif(v_src ->> 'url', ''), 1000),
          case when v_ad is not null then 'ad' when coalesce(v_src ->> 'type', '') in ('ad', 'post', 'page', 'direct') then v_src ->> 'type' else 'page' end,
          v_at);
  update public.contacts set first_touch_id = coalesce(first_touch_id, v_touch), last_touch_id = v_touch where id = v_child;
  update public.opportunities set touch_id = v_touch
   where contact_id = v_child and org_id = p_org and touch_id is null and stage = 'lead';
  v_event := case when v_key is not null then public._uuid_v5(p_org::text || 'touch' || v_channel || v_key) else gen_random_uuid() end;
  insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, data, source)
  values (v_event, p_org, v_child, left(coalesce(nullif(p_touch #>> '{event,key}', ''), 'person_touched'), 60), v_at,
          jsonb_strip_nulls(coalesce(case when jsonb_typeof(p_touch #> '{event,data}') = 'object' then p_touch #> '{event,data}' end,
                                     '{}'::jsonb)
            || jsonb_build_object('channel', v_channel, 'name_given', v_name, 'touch_id', v_touch, 'for_other', true,
                                  'relation', v_rel, 'owner_id', v_owner)),
          'system')
  on conflict (id) do nothing;
  perform public._site_consent(p_org, v_phone, v_at);
  perform public.person_stage_refresh(v_child);

  select array_agg(c.id) into v_others from public.contacts c
   where c.org_id = p_org and c.deleted_at is null and c.merged_into_id is null and c.lifecycle not in ('merged', 'archived')
     and (c.phone_e164 = v_phone or c.phone2 = v_phone) and c.id <> v_child;
  return jsonb_build_object('person_id', v_child, 'is_new', v_new, 'matched_by', case when v_new then 'new' else 'family' end,
                            'owner_id', v_owner, 'owner_name', v_owner_name, 'touch_id', v_touch, 'for_other', true,
                            'same_phone', to_jsonb(coalesce(v_others, '{}'::uuid[])));
end;
$$;

-- The Desk line's "who is this": new / lead / patient, the file on the same phone, for whom.
create or replace function public._site_person_view(p_org uuid, p_phone text, p_prev jsonb, p_res jsonb,
                                                    p_for_other boolean, p_relation text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_contact uuid := (p_res ->> 'person_id')::uuid;
  v_new boolean := coalesce((p_res ->> 'is_new')::boolean, false);
  v_n integer;
  v_file text;
  v_life text;
begin
  select c.lifecycle into v_life from public.contacts c where c.id = v_contact;
  select count(*) into v_n from public.contacts c
   where c.org_id = p_org and c.deleted_at is null and c.merged_into_id is null and c.lifecycle not in ('merged', 'archived')
     and (c.phone_e164 = p_phone or c.phone2 = p_phone);
  select c.full_name into v_file from public.contacts c
   where c.org_id = p_org and c.deleted_at is null and c.merged_into_id is null and c.lifecycle not in ('merged', 'archived')
     and (c.phone_e164 = p_phone or c.phone2 = p_phone) and c.id <> v_contact
   order by (c.lifecycle = 'lead'), c.created_at limit 1;
  return jsonb_strip_nulls(jsonb_build_object(
    'person', case when v_new then 'new' when v_life = 'lead' then 'lead' else 'patient' end,
    'name_differs', case when not coalesce(p_for_other, false) and not v_new and p_prev ->> 'name_differs' = 'true' then true end,
    'same_phone', case when v_new then v_n - 1 else v_n end,
    'file_name', coalesce(case when p_res ->> 'owner_name' is not null then p_res ->> 'owner_name' end, v_file),
    'for_other', case when coalesce(p_for_other, false) then true end,
    'relation', case when coalesce(p_for_other, false) then p_relation end,
    'owner_id', p_res ->> 'owner_id', 'owner_name', p_res ->> 'owner_name'));
end;
$$;

revoke all on function public._site_phone(uuid, text) from public, anon, authenticated;
revoke all on function public._site_placeholder(text) from public, anon, authenticated;
revoke all on function public._site_lookup(uuid, text, text, boolean) from public, anon, authenticated;
revoke all on function public._site_person(uuid, text, text) from public, anon, authenticated;
revoke all on function public._site_source(jsonb, text, text, text, text) from public, anon, authenticated;
revoke all on function public._site_consent(uuid, text, timestamptz) from public, anon, authenticated;
revoke all on function public._site_touch(uuid, jsonb, boolean, text, text) from public, anon, authenticated;
revoke all on function public._site_person_view(uuid, text, jsonb, jsonb, boolean, text) from public, anon, authenticated;

-- The Desk line carries who it is for (the earlier version, plus for_other / relation / owner).
create or replace function public._site_web_task(p_org uuid, p_contact uuid, p_person jsonb, p_title_en text,
                                                 p_title_ar text, p_note text, p_due timestamptz, p_status text,
                                                 p_data jsonb)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid := gen_random_uuid();
  v_old uuid;
  v_tz text;
  v_up jsonb;
  v_differs boolean := coalesce((p_person ->> 'name_differs')::boolean, false);
  v_shared integer := coalesce((p_person ->> 'same_phone')::integer, 0);
  v_data jsonb;
begin
  select coalesce(nullif(o.timezone, ''), 'Africa/Cairo') into v_tz from public.organizations o where o.id = p_org;
  select jsonb_strip_nulls(jsonb_build_object('date', a.date, 'starts', a.starts, 'doctor_id', a.doctor_id, 'status', a.status))
    into v_up
    from public.appointments a
   where a.org_id = p_org and a.contact_id = p_contact and a.deleted_at is null
     and a.status in ('booked', 'confirmed', 'requested') and a.date >= (now() at time zone v_tz)::date
     and a.id::text is distinct from (p_data ->> 'appointment_id')
   order by a.date, a.starts nulls last
   limit 1;
  v_data := coalesce(p_data, '{}'::jsonb) || jsonb_strip_nulls(jsonb_build_object(
    'person', coalesce(p_person ->> 'person', 'new'),
    'name_differs', case when v_differs then true end,
    'file_name', case when v_differs or (p_person ->> 'person' = 'new' and v_shared > 0) then p_person ->> 'file_name' end,
    'same_phone', case when v_shared > 1 or (p_person ->> 'person' = 'new' and v_shared > 0) then v_shared end,
    'upcoming', v_up,
    'for_other', case when p_person ->> 'for_other' = 'true' then true end,
    'relation', p_person ->> 'relation',
    'owner_id', p_person ->> 'owner_id',
    'owner_name', p_person ->> 'owner_name'));

  if (v_data ->> 'appointment_id') is null then
    -- A plain request again from the same person: one Desk line, the newest wishes, the count of asks.
    select t.id into v_old from public.flow_tasks t
     where t.org_id = p_org and t.contact_id = p_contact and t.kind = 'web_request' and t.status = 'open'
       and t.deleted_at is null and (t.data ->> 'appointment_id') is null and t.created_at > now() - interval '7 days'
     order by t.created_at desc
     limit 1
     for update;
    if v_old is not null then
      update public.flow_tasks t
         set note = coalesce(p_note, t.note),
             data = (coalesce(t.data, '{}'::jsonb) - 'upcoming' - 'name_differs' - 'file_name' - 'same_phone' - 'for_other' - 'relation' - 'owner_id' - 'owner_name') || v_data
                    || jsonb_build_object('repeat', coalesce((t.data ->> 'repeat')::integer, 1) + 1,
                                          'first_submission_id', coalesce(t.data ->> 'first_submission_id', t.data ->> 'submission_id')),
             updated_at = now()
       where t.id = v_old;
      return v_old;
    end if;
  else
    -- An online booking (or a request that holds a place) says more than an earlier plain request: one line stays.
    update public.flow_tasks t
       set deleted_at = now(), updated_at = now(),
           data = coalesce(t.data, '{}'::jsonb) || jsonb_build_object('superseded_by', v_data ->> 'submission_id')
     where t.org_id = p_org and t.contact_id = p_contact and t.kind = 'web_request' and t.status = 'open'
       and t.deleted_at is null and (t.data ->> 'appointment_id') is null;
  end if;

  insert into public.flow_tasks (id, org_id, contact_id, kind, title_en, title_ar, note, due_at, status, data)
  values (v_id, p_org, p_contact, 'web_request', p_title_en, p_title_ar, p_note, p_due, p_status, v_data);
  return v_id;
end;
$$;


-- ------------------------------------------------------------------------------------------------ patch the two writers
create or replace function pg_temp._rep(t text, a text, b text) returns text language plpgsql as $f$
begin
  if t is null or strpos(t, a) = 0 or strpos(substr(t, strpos(t, a) + 1), a) > 0 then
    raise exception 'site person touch patch: anchor not found exactly once: %', left(a, 80);
  end if;
  return replace(t, a, b);
end $f$;

create or replace function pg_temp._splice(t text, a text, b text, n text) returns text language plpgsql as $f$
declare i integer := strpos(t, a); j integer;
begin
  if i = 0 then raise exception 'site person touch patch: start anchor not found: %', left(a, 80); end if;
  j := strpos(substr(t, i), b);
  if j = 0 then raise exception 'site person touch patch: end anchor not found: %', left(b, 80); end if;
  return left(t, i - 1) || n || substr(t, i + j - 1 + length(b));
end $f$;

do $patch$
declare
  v_def text;
  v_fn text;
  v_touch_form text := $x$
  v_url := 'https://' || s.subdomain || '.' || (cfg ->> 'root_domain') || '/' || case when v_page = '' then '' else v_page || '/' end;
  v_person := public._site_lookup(s.org_id, v_phone, v_name, v_for_other);
  v_tres := public._site_touch(s.org_id, jsonb_build_object(
      'channel', '@@CHANNEL@@', 'phone', v_phone, 'name', v_name,
      'source', public._site_source(v_source, v_ad, v_click, v_page, v_url),
      'event', jsonb_build_object('key', 'form_filled', 'data', jsonb_strip_nulls(jsonb_build_object(
          'site_id', s.id, 'page', v_page, 'submission_id', v_sub, 'doctor_id', v_doctor, 'item_id', v_item,
          'day', v_day, 'ad_id', v_ad, 'kind', @@KIND@@, 'utm_campaign', v_source ->> 'utm_campaign'))),
      'idempotency_key', v_sub::text), v_for_other, v_relation, v_booker);
  v_contact := (v_tres ->> 'person_id')::uuid;
  v_new := coalesce((v_tres ->> 'is_new')::boolean, false);
  v_touch := (v_tres ->> 'touch_id')::uuid;
  v_person := public._site_person_view(s.org_id, v_phone, v_person, v_tres, v_for_other, v_relation);
$x$;
  v_vars text := $x$  v_for_other boolean := false;
  v_relation text;
  v_booker text;
  v_tres jsonb;
$x$;
  v_parse text := $x$  v_consent := p_payload ->> 'consent';
  v_for_other := coalesce(p_payload ->> 'for_other' = '1', false);
  v_relation := case when p_payload ->> 'relation' in ('child', 'spouse', 'parent', 'other') then p_payload ->> 'relation' end;
  v_booker := nullif(regexp_replace(btrim(coalesce(p_payload ->> 'booker', '')), '\s+', ' ', 'g'), '');
  if v_booker is not null and (char_length(v_booker) not between 2 and 80 or v_booker ~ '[<>]') then
    v_booker := null;
  end if;
$x$;
begin
  foreach v_fn in array array['site_form_submit', 'site_book'] loop
    select pg_get_functiondef(p.oid) into v_def from pg_proc p
     where p.pronamespace = 'public'::regnamespace and p.proname = v_fn;
    if v_def is null then raise exception 'site person touch patch: % is missing', v_fn; end if;
    if v_def like '%_site_touch(%' then continue; end if;
    v_def := pg_temp._rep(v_def, $x$  v_person jsonb;
$x$, $x$  v_person jsonb;
$x$ || v_vars);
    v_def := pg_temp._rep(v_def, $x$  v_consent := p_payload ->> 'consent';
$x$, v_parse);
    v_def := pg_temp._rep(v_def, $x$public._grow_phone(p_payload ->> 'phone')$x$, $x$public._site_phone(s.org_id, p_payload ->> 'phone')$x$);
    if v_fn = 'site_form_submit' then
      v_def := pg_temp._splice(v_def, $x$  v_person := public._site_person(s.org_id, v_phone, v_name);$x$,
        $x$   where contact_id = v_contact and org_id = s.org_id and touch_id is null and stage = 'lead';
$x$, replace(replace(v_touch_form, '@@CHANNEL@@', 'form'), '@@KIND@@', 'null'));
      v_def := pg_temp._splice(v_def, $x$  insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, data, source)
  values (gen_random_uuid(), s.org_id, v_contact, 'form_filled', now(),$x$,
        $x$'utm_campaign', v_source ->> 'utm_campaign')), 'system');
$x$, '');
    else
      v_def := pg_temp._rep(v_def, $x$  v_person := public._site_person(s.org_id, v_phone, v_name);
  v_contact := (v_person ->> 'contact_id')::uuid;
  v_patient := v_person ->> 'lifecycle' = 'active';
  v_patient := coalesce(v_patient, false);
$x$, $x$  v_person := public._site_lookup(s.org_id, v_phone, v_name, v_for_other);
  v_contact := (v_person ->> 'contact_id')::uuid;
  v_patient := coalesce(v_person ->> 'person' = 'patient', false);
$x$);
      v_def := pg_temp._rep(v_def, $x$    if v_contact is null then
      v_contact := public._grow_new_lead(s.org_id, v_name, v_phone, 'form');
      v_new := true;
    end if;
$x$, replace(replace(v_touch_form, '@@CHANNEL@@', 'online_booking'), '@@KIND@@', $y$'booking'$y$));
      v_def := pg_temp._splice(v_def, $x$  v_url := 'https://' || s.subdomain || '.' || (cfg ->> 'root_domain') || '/' || case when v_page = '' then '' else v_page || '/' end;
  insert into public.ad_touches$x$,
        $x$  update public.contacts set first_touch_id = v_touch where id = v_contact and first_touch_id is null;
$x$, '');
      v_def := pg_temp._splice(v_def, $x$  insert into public.events (id, org_id, contact_id, event_type_key, occurred_at, data, source)
  values (gen_random_uuid(), s.org_id, v_contact, 'form_filled', now(),$x$,
        $x$'utm_campaign', v_source ->> 'utm_campaign')), 'system');
$x$, '');
    end if;
    if v_def not like '%_site_touch(%' or v_def like '%_grow_new_lead%' or v_def like '%into public.ad_touches%'
       or v_def like '%''form_filled'', now()%' then
      raise exception 'site person touch patch: % is not the definition this migration expects', v_fn;
    end if;
    execute v_def;
  end loop;
end;
$patch$;
