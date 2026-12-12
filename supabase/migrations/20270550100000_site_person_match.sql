-- Spec 030 (builder round, logic review): a website visitor and a clinic patient can be the same person, in any order.
--
-- Before: the form and the online booking took "the oldest non-lead contact with this phone" silently. A parent who
-- books for a child with the family's phone landed in the parent's file under the parent's name, a second fill of the
-- form opened a second Desk line, and nothing told reception whether the person was new, a lead or a patient.
--
-- Now (no parallel lead store: still the one `contacts` row per person, leads made by `_grow_new_lead`):
--   * `_site_person(org, phone, name)` finds the person by the normalised phone (`_grow_phone`: +20 / 0 / 00 prefixes,
--     spaces, Arabic digits) on the contact's own phone, its second phone and its guardian phone, prefers the file
--     whose name reads like the typed name (Arabic letters normalised), and says what it found:
--     person = new | lead | patient, name_differs, same_phone (how many files share the phone), file_name.
--     It never creates a duplicate by itself: one phone, one person, unless reception says otherwise.
--   * `_site_web_task(...)` writes the Desk line. A repeated plain request of the same person updates the open line
--     (data.repeat counts them) instead of adding one; an online booking or a held request replaces earlier plain
--     lines of the same person; the line carries the person's state and their next booked visit (data.upcoming).
--   * `site_request_other_person(task, name)` (reception, appointments.manage): «شخص تاني بنفس الرقم» — the request,
--     its held / booked visit, its submission, its touch and its timeline event move to another file with that phone
--     whose name matches, else to a new lead. Nothing of the first file is lost.
-- `site_form_submit` and `site_book` are patched in place (their other rules are untouched); the patch stops loudly
-- when a definition is not the one it expects.

create or replace function public._site_name_key(p_name text)
returns text
language sql
immutable
set search_path = ''
as $$
  select btrim(regexp_replace(
    translate(lower(regexp_replace(coalesce(p_name, ''), '[ًٌٍَُِّْٰـ]', '', 'g')),
              'أإآٱةىؤئ', 'ااااهيوي'),
    '(^|\s)(د|دكتور|دكتوره|dr|mr|mrs|ms|م|أ|ا)\.?(\s|$)|[^a-z0-9\u0621-\u064A]+', ' ', 'g'))
$$;

/** Do two names read like the same person? Same key, one inside the other, or the same first name with nothing
 *  that contradicts it (a second name on both sides must match). Latin against Arabic never matches: reception decides. */
create or replace function public._site_name_like(p_a text, p_b text)
returns boolean
language plpgsql
immutable
set search_path = ''
as $$
declare
  a text := public._site_name_key(p_a);
  b text := public._site_name_key(p_b);
  ta text[];
  tb text[];
begin
  if a = '' or b = '' then return false; end if;
  if a = b or position(a in b) = 1 or position(b in a) = 1 then return true; end if;
  ta := string_to_array(a, ' ');
  tb := string_to_array(b, ' ');
  if ta[1] <> tb[1] then return false; end if;
  return array_length(ta, 1) = 1 or array_length(tb, 1) = 1 or ta[2] = tb[2];
end;
$$;

create or replace function public._site_person(p_org uuid, p_phone text, p_name text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  r record;
  v_n integer := 0;
begin
  if p_phone is null or p_phone !~ '^\+[0-9]{8,15}$' then
    return jsonb_build_object('person', 'new', 'same_phone', 0);
  end if;
  select count(*) into v_n from (
    select c.id from public.contacts c
     where c.org_id = p_org and c.phone_e164 = p_phone and c.deleted_at is null and c.merged_into_id is null
    union
    select c.id from public.contacts c
     where c.org_id = p_org and c.guardian_phone_e164 = p_phone and c.deleted_at is null and c.merged_into_id is null
    union
    select c.id from public.contacts c
     where c.org_id = p_org and nullif(c.phone2, '') is not null and public._grow_phone(c.phone2) = p_phone
       and c.deleted_at is null and c.merged_into_id is null) x;
  if v_n = 0 then
    return jsonb_build_object('person', 'new', 'same_phone', 0);
  end if;
  -- The file whose name reads like the typed name first; then the person's own phone before a guardian's or a second
  -- phone; then a patient before a lead; then the oldest file.
  select c.id, c.full_name, c.lifecycle, public._site_name_like(c.full_name, p_name) as alike,
         c.phone_e164 = p_phone as own
    into r
    from public.contacts c
   where c.org_id = p_org and c.deleted_at is null and c.merged_into_id is null
     and (c.phone_e164 = p_phone or c.guardian_phone_e164 = p_phone
          or (nullif(c.phone2, '') is not null and public._grow_phone(c.phone2) = p_phone))
   order by public._site_name_like(c.full_name, p_name) desc, (c.phone_e164 = p_phone) desc, (c.lifecycle = 'lead'), c.created_at
   limit 1;
  -- Only children of this phone (a guardian's number) and none is named: a new person, flagged for reception.
  if not r.alike and not r.own then
    return jsonb_build_object('person', 'new', 'same_phone', v_n, 'file_name', r.full_name);
  end if;
  return jsonb_build_object('contact_id', r.id, 'person', case when r.lifecycle = 'lead' then 'lead' else 'patient' end,
                            'lifecycle', r.lifecycle, 'name_differs', not r.alike, 'same_phone', v_n,
                            'file_name', r.full_name);
end;
$$;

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
    'upcoming', v_up));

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
             data = (coalesce(t.data, '{}'::jsonb) - 'upcoming' - 'name_differs' - 'file_name' - 'same_phone') || v_data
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

revoke all on function public._site_person(uuid, text, text) from public, anon, authenticated;
revoke all on function public._site_web_task(uuid, uuid, jsonb, text, text, text, timestamptz, text, jsonb) from public, anon, authenticated;

-- ------------------------------------------------------------------------------------------------ reception
create or replace function public.site_request_other_person(p_task uuid, p_name text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  tk public.flow_tasks;
  v_member uuid;
  v_name text;
  v_phone text;
  v_new uuid;
  v_made boolean := false;
  v_sub uuid;
  v_touch uuid;
  v_appt uuid;
begin
  select * into tk from public.flow_tasks t where t.id = p_task for update;
  if tk.id is null or tk.kind <> 'web_request' or (select auth.uid()) is null
     or not public.has_permission(tk.org_id, 'appointments.manage') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  v_member := public.my_member_id(tk.org_id);
  perform public._licence_assert_write(tk.org_id, now());
  v_name := regexp_replace(btrim(coalesce(nullif(btrim(p_name), ''), tk.data ->> 'name', '')), '\s+', ' ', 'g');
  v_phone := tk.data ->> 'phone';
  if char_length(v_name) not between 2 and 80 or v_name ~ '[<>]' or coalesce(v_phone, '') !~ '^\+[0-9]{8,15}$' then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;
  if tk.status <> 'open' or tk.deleted_at is not null then
    raise exception 'not_open' using errcode = 'P0001';
  end if;

  -- Another file with this phone that carries the name: use it; otherwise a new lead with the typed name.
  select c.id into v_new from public.contacts c
   where c.org_id = tk.org_id and c.id <> tk.contact_id and c.deleted_at is null and c.merged_into_id is null
     and (c.phone_e164 = v_phone or c.guardian_phone_e164 = v_phone)
     and public._site_name_like(c.full_name, v_name)
   order by (c.lifecycle = 'lead'), c.created_at
   limit 1;
  if v_new is null then
    v_new := public._grow_new_lead(tk.org_id, v_name, v_phone, 'form');
    v_made := true;
    -- The same family: the first file is the one that answers this phone.
    update public.contacts n
       set family_id = o.family_id, guardian_contact_id = coalesce(o.guardian_contact_id, o.id),
           guardian_phone_e164 = v_phone, updated_at = now(), updated_by = v_member
      from public.contacts o
     where n.id = v_new and o.id = tk.contact_id;
  end if;

  v_sub := case when coalesce(tk.data ->> 'submission_id', '') ~ '^[0-9a-f-]{36}$' then (tk.data ->> 'submission_id')::uuid end;
  v_appt := case when coalesce(tk.data ->> 'appointment_id', '') ~ '^[0-9a-f-]{36}$' then (tk.data ->> 'appointment_id')::uuid end;
  if v_sub is not null then
    select x.touch_id into v_touch from public.site_submissions x where x.id = v_sub and x.org_id = tk.org_id;
    update public.site_submissions set contact_id = v_new, is_new_lead = v_made where id = v_sub and org_id = tk.org_id;
    if v_touch is not null then
      update public.ad_touches set contact_id = v_new where id = v_touch and org_id = tk.org_id;
      update public.contacts set first_touch_id = v_touch where id = v_new and first_touch_id is null;
      update public.contacts set first_touch_id = null where id = tk.contact_id and first_touch_id = v_touch;
      update public.opportunities set touch_id = v_touch
       where contact_id = v_new and org_id = tk.org_id and touch_id is null and stage in ('lead', 'booked');
    end if;
    begin
      update public.events set contact_id = v_new
       where org_id = tk.org_id and contact_id = tk.contact_id and event_type_key = 'form_filled'
         and data ->> 'submission_id' = v_sub::text;
    exception when others then
      null; -- the timeline is append-only on some installs: the request itself still moves.
    end;
  end if;
  if v_appt is not null then
    perform set_config('synapse.hold_settle', 'on', true);
    update public.appointments
       set contact_id = v_new, updated_at = now(), updated_by = v_member
     where id = v_appt and org_id = tk.org_id and contact_id = tk.contact_id and source = 'website'
       and status in ('requested', 'booked', 'confirmed');
    perform set_config('synapse.hold_settle', 'off', true);
    -- A booked visit makes a lead a patient (the same rule as a new booking).
    update public.contacts c set lifecycle = 'active', updated_at = now()
     where c.id = v_new and c.lifecycle = 'lead'
       and exists (select 1 from public.appointments a where a.id = v_appt and a.contact_id = v_new and a.status <> 'requested');
  end if;

  update public.flow_tasks
     set contact_id = v_new,
         data = (coalesce(data, '{}'::jsonb) - 'name_differs' - 'file_name' - 'upcoming')
                || jsonb_build_object('person', case when v_made then 'new' else 'patient' end, 'name', v_name,
                                      'split_from', tk.contact_id),
         updated_at = now(), updated_by = v_member
   where id = tk.id;
  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
  values (tk.org_id, v_member, 'flow_tasks', tk.id, 'web_request_other_person',
          jsonb_build_object('before', tk.contact_id, 'after', v_new, 'created', v_made), v_member, v_member);
  return jsonb_build_object('ok', true, 'contact_id', v_new, 'created', v_made, 'name', v_name);
end;
$$;

revoke all on function public.site_request_other_person(uuid, text) from public, anon;
grant execute on function public.site_request_other_person(uuid, text) to authenticated;

-- ------------------------------------------------------------------------------------------------ patch the two writers
do $patch$
declare
  v_def text;
  v_new text;
  v_fn text;
begin
  foreach v_fn in array array['site_form_submit', 'site_book'] loop
    select pg_get_functiondef(p.oid) into v_def from pg_proc p
     where p.pronamespace = 'public'::regnamespace and p.proname = v_fn;
    if v_def is null then
      raise exception 'site person patch: % is missing', v_fn;
    end if;
    if v_def like '%_site_person(%' then
      continue; -- already patched
    end if;
    v_new := v_def;
    if v_fn = 'site_form_submit' then
      v_new := replace(v_new, E'  v_answers jsonb;\n', E'  v_answers jsonb;\n  v_person jsonb;\n');
      v_new := regexp_replace(v_new,
        'select c\.id into v_contact from public\.contacts c\s+?where c\.org_id = s\.org_id and c\.phone_e164 = v_phone.*?limit 1;',
        E'v_person := public._site_person(s.org_id, v_phone, v_name);\n  v_contact := (v_person ->> ''contact_id'')::uuid;');
    else
      v_new := replace(v_new, E'  v_neutral boolean := false;\n', E'  v_neutral boolean := false;\n  v_person jsonb;\n');
      v_new := regexp_replace(v_new,
        'select x\.id, x\.lifecycle = ''active'' into v_contact, v_patient from public\.contacts x\s+?where x\.org_id = s\.org_id and x\.phone_e164 = v_phone.*?limit 1;',
        E'v_person := public._site_person(s.org_id, v_phone, v_name);\n  v_contact := (v_person ->> ''contact_id'')::uuid;\n  v_patient := v_person ->> ''lifecycle'' = ''active'';');
    end if;
    v_new := regexp_replace(v_new,
      'insert into public\.flow_tasks \(id, org_id, contact_id, kind, title_en, title_ar, note, due_at, status, data\)\s+values \(gen_random_uuid\(\), s\.org_id, v_contact, ''web_request'',',
      'perform public._site_web_task(s.org_id, v_contact, v_person,');
    if v_new not like '%v_person jsonb;%' or v_new not like '%public._site_person(s.org_id, v_phone, v_name)%'
       or v_new not like '%perform public._site_web_task(s.org_id, v_contact, v_person,%'
       or v_new like '%''web_request'',%' then
      raise exception 'site person patch: % is not the definition this migration expects', v_fn;
    end if;
    execute v_new;
  end loop;
end;
$patch$;
