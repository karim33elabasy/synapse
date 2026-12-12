-- specs/031 Person API fixes (findings of the sites agent's run):
-- 1. Names: the same FIRST word is not the same person ("محمد علي" and "محمد حسن" on the father's number are two
--    brothers). Names are compared as tokens after normalising (hamza / ya / ta marbuta, diacritics, tatweel,
--    spaces; titles such as د. / أ. / الحاج / Dr dropped; "عبد X" and "أبو X" / "أم X" read as one token). Two names
--    can be one person only when one is a token-prefix of the other ("احمد" / "أحمد محمود", "منى" / "مني",
--    "عبدالله سعيد" / "عبد الله سعيد"). Latin and Arabic spellings stay different. A one-word name that fits several
--    people on the number lands on the best one and asks reception to confirm. A messaging profile name is never
--    evidence: a message from a known number opens the number's primary owner.
-- 2. "Attended" has one definition, used by the stage and by reports: a visit, a queue ticket that reached the room,
--    or an appointment marked arrived / in room / done. public.person_attended_at(contact, 'first' | 'last').
-- Additive only (create or replace, exact-anchor rewrites skipped when already applied).

create or replace function public.person_name_tokens(p_name text)
returns text[]
language plpgsql
immutable
set search_path = ''
as $$
declare
  v text := public.search_normalize(coalesce(p_name, ''));
  t text[];
  out text[] := '{}';
  i int := 1;
begin
  v := btrim(regexp_replace(v, '[.,_()\-/]+', ' ', 'g'));
  v := regexp_replace(v, '\s+', ' ', 'g');
  if v = '' then return '{}'; end if;
  t := string_to_array(v, ' ');
  -- Titles in front of the name.
  while i <= coalesce(array_length(t, 1), 0)
        and t[i] in ('د', 'دكتور', 'دكتوره', 'دكتورة', 'ا', 'استاذ', 'استاذه', 'الاستاذ', 'الاستاذه', 'م', 'مهندس',
                     'مهندسه', 'الحاج', 'الحاجه', 'حاج', 'حاجه', 'السيد', 'السيده', 'سيد', 'مدام', 'dr', 'mr', 'mrs',
                     'ms', 'miss', 'eng') loop
    i := i + 1;
  end loop;
  while i <= coalesce(array_length(t, 1), 0) loop
    if t[i] in ('عبد', 'ابو', 'ام', 'ابن', 'بنت') and i < array_length(t, 1) then
      out := out || (t[i] || t[i + 1]);
      i := i + 2;
    else
      out := out || t[i];
      i := i + 1;
    end if;
  end loop;
  return out;
end;
$$;

-- Whether two names can be the same person: one missing or a placeholder (a phone, a channel word), or one is a
-- token-prefix of the other. "محمد علي" and "محمد حسن" are two people.
create or replace function public.person_same_name(p_a text, p_b text)
returns boolean
language plpgsql
immutable
set search_path = ''
as $$
declare
  a text[] := public.person_name_tokens(p_a);
  b text[] := public.person_name_tokens(p_b);
  n int;
begin
  if cardinality(a) = 0 or cardinality(b) = 0
     or array_to_string(a, ' ') ~ '^[+0-9 ]+$' or array_to_string(b, ' ') ~ '^[+0-9 ]+$'
     or array_to_string(a, ' ') in ('whatsapp', 'messenger', 'instagram', 'website', 'phone', 'facebook')
     or array_to_string(b, ' ') in ('whatsapp', 'messenger', 'instagram', 'website', 'phone', 'facebook') then
    return true;
  end if;
  n := least(cardinality(a), cardinality(b));
  return a[1:n] = b[1:n];
end;
$$;

-- The times a group of records (a person and the records merged into them) attended.
create or replace function public._person_attended(p_org uuid, p_ids uuid[])
returns table (first_at timestamptz, last_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  with tz as (select coalesce(o.timezone, 'Africa/Cairo') z from public.organizations o where o.id = p_org),
  t as (
    select v.visited_at at_ from public.visits v
     where v.org_id = p_org and v.contact_id = any (p_ids) and v.deleted_at is null
    union all
    select coalesce(q.done_at, q.in_room_at, q.arrived_at) from public.queue_tickets q
     where q.org_id = p_org and q.contact_id = any (p_ids) and q.deleted_at is null
       and q.status in ('in_room', 'done')
    union all
    select (a.date + case when coalesce(a.starts, '') ~ '^[0-9]{1,2}:[0-9]{2}' then a.starts::time else '00:00'::time end) at time zone (select z from tz) from public.appointments a
     where a.org_id = p_org and a.contact_id = any (p_ids) and a.deleted_at is null
       and a.status in ('arrived', 'in_room', 'done'))
  select min(at_), max(at_) from t
$$;
revoke all on function public._person_attended(uuid, uuid[]) from public, anon, authenticated;

-- The one definition of "attended" for reports (sites, ads, growth): the first or last time the person came
-- (visit, ticket in the room, appointment arrived / in room / done), merged records included; null = never came.
create or replace function public.person_attended_at(p_contact uuid, p_which text default 'last')
returns timestamptz
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  c public.contacts;
  v_ids uuid[];
  r record;
begin
  select * into c from public.contacts where id = public._contact_root(p_contact);
  if c.id is null then return null; end if;
  if coalesce(auth.role(), '') <> 'service_role' and c.org_id not in (select public.my_org_ids()) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  select array_agg(x.id) into v_ids from public.contacts x
   where x.org_id = c.org_id and (x.id = c.id or x.merged_into_id = c.id);
  select * into r from public._person_attended(c.org_id, v_ids);
  return case when p_which = 'first' then r.first_at else r.last_at end;
end;
$$;
revoke all on function public.person_attended_at(uuid, text) from public, anon;
grant execute on function public.person_attended_at(uuid, text) to authenticated, service_role;

-- person_stage and person_touch use them (exact anchors on the live definitions).
do $mig$
declare
  r record;
  v_def text;
  v_new text;
  i int;
begin
  for r in select * from (values
      ('public.person_stage(uuid)', 'public._person_attended',
       array[$a$  select max(t) into v_last from (
    select max(v.visited_at) t from public.visits v
     where v.org_id = c.org_id and v.contact_id = any (v_ids) and v.deleted_at is null
    union all
    select max(coalesce(q.done_at, q.in_room_at, q.arrived_at)) from public.queue_tickets q
     where q.org_id = c.org_id and q.contact_id = any (v_ids) and q.deleted_at is null
       and q.status in ('in_room', 'done')) s;$a$],
       array[$a$  select a.last_at into v_last from public._person_attended(c.org_id, v_ids) a;$a$]),
      ('public.person_touch(uuid,jsonb)', 'phone_ambiguous',
       array[$a$       where x.id = any (coalesce(v_others, '{}'::uuid[])) and char_length(coalesce(v_name, '')) >= 2
         and public.person_same_name(v_name, x.full_name)
       order by (x.id = v_owner) desc, (x.lifecycle = 'lead'), x.created_at limit 1;
      if v_holder is not null then
        v_by := 'phone';$a$],
       array[$a$       where x.id = any (coalesce(v_others, '{}'::uuid[])) and char_length(coalesce(v_name, '')) >= 2
         and not v_nick and public.person_same_name(v_name, x.full_name)
       order by (x.id = v_owner) desc, (x.lifecycle = 'lead'), x.created_at limit 1;
      if v_holder is not null then
        v_by := 'phone';
        -- A one-word name that fits several people on the number: the best one, and reception confirms.
        if cardinality(public.person_name_tokens(v_name)) = 1
           and (select count(*) from public.contacts x where x.id = any (v_others)
                 and public.person_same_name(v_name, x.full_name)) > 1 then
          v_by := 'phone_ambiguous';
          v_ask := true;
        end if;$a$])
    ) as x(fn, marker, olds, news)
  loop
    v_def := pg_get_functiondef(r.fn::regprocedure);
    if v_def like '%' || r.marker || '%' then
      continue;
    end if;
    v_new := v_def;
    for i in 1 .. array_length(r.olds, 1) loop
      if (length(v_new) - length(replace(v_new, r.olds[i], ''))) / length(r.olds[i]) <> 1 then
        raise exception 'anchor % of % not found exactly once', i, r.fn;
      end if;
      v_new := replace(v_new, r.olds[i], r.news[i]);
    end loop;
    execute v_new;
  end loop;
end;
$mig$;

revoke all on function public.person_name_tokens(text) from public, anon;
grant execute on function public.person_name_tokens(text) to authenticated, service_role;
revoke all on function public.person_same_name(text, text) from public, anon;
grant execute on function public.person_same_name(text, text) to authenticated, service_role;
revoke all on function public.person_stage(uuid) from public, anon, authenticated;
grant execute on function public.person_stage(uuid) to service_role;
revoke all on function public.person_touch(uuid, jsonb) from public, anon, authenticated;
grant execute on function public.person_touch(uuid, jsonb) to service_role;

-- Stages follow the wider "attended" once.
update public.contacts c set stage = public.person_stage(c.id), stage_at = now()
 where c.deleted_at is null and c.stage is distinct from public.person_stage(c.id);
