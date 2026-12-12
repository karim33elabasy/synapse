-- Spec 030 + spec 031: agent core's `person_touch` now understands `for_other` / `person_name` / `relation` (migration
-- 20270560011000: a phone has ONE primary owner, people on it are reached through it). The website follows:
--   * `_site_touch` is a plain forward (the interim "someone else" bypass of 20270550100200 is gone): the booker's own name
--     is `name` (the holder of the phone, may be empty), the visit's person is `person_name`, `relation` is core's list.
--   * `_site_person_view` reads the owner of the phone from the answer (`phone_owner_id` / `holder_id`).
--   * `site_form_submit` / `site_book` accept core's relation words (son daughter husband wife father mother brother sister
--     relative companion other).
create or replace function public._site_touch(p_org uuid, p_touch jsonb, p_for_other boolean default false,
                                              p_relation text default null, p_booker text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_res jsonb;
  v_phone text := p_touch ->> 'phone';
begin
  if coalesce(p_for_other, false) then
    v_res := public.person_touch(p_org, (p_touch - 'name') || jsonb_strip_nulls(jsonb_build_object(
      'for_other', true, 'person_name', p_touch ->> 'name', 'name', nullif(btrim(coalesce(p_booker, '')), ''),
      'relation', p_relation)));
  else
    v_res := public.person_touch(p_org, p_touch);
  end if;
  perform public._site_consent(p_org, v_phone, now());
  return v_res;
end;
$$;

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
  v_owner uuid := coalesce(nullif(p_res ->> 'phone_owner_id', '')::uuid, nullif(p_res ->> 'holder_id', '')::uuid);
  v_owner_name text;
  v_n integer;
  v_file text;
  v_life text;
begin
  select c.lifecycle into v_life from public.contacts c where c.id = v_contact;
  select c.full_name into v_owner_name from public.contacts c where c.id = v_owner and c.id <> v_contact;
  select count(*) into v_n from public.contacts c
   where c.org_id = p_org and c.deleted_at is null and c.merged_into_id is null and c.lifecycle not in ('merged', 'archived')
     and (c.phone_e164 = p_phone or c.phone2 = p_phone);
  select c.full_name into v_file from public.contacts c
   where c.org_id = p_org and c.deleted_at is null and c.merged_into_id is null and c.lifecycle not in ('merged', 'archived')
     and (c.phone_e164 = p_phone or c.phone2 = p_phone) and c.id <> v_contact
   order by (c.id = v_owner) desc, (c.lifecycle = 'lead'), c.created_at limit 1;
  return jsonb_strip_nulls(jsonb_build_object(
    'person', case when v_new then 'new' when v_life = 'lead' then 'lead' else 'patient' end,
    'name_differs', case when not coalesce(p_for_other, false) and not v_new and p_prev ->> 'name_differs' = 'true' then true end,
    'same_phone', case when v_new then v_n - 1 else v_n end,
    'file_name', coalesce(v_owner_name, v_file),
    'for_other', case when coalesce(p_for_other, false) then true end,
    'relation', case when coalesce(p_for_other, false) then coalesce(p_res ->> 'relation', p_relation) end,
    'owner_id', v_owner, 'owner_name', v_owner_name,
    'ask_reception', case when (p_res ->> 'ask_reception') = 'true' then true end));
end;
$$;

do $patch$
declare
  v_def text;
  v_fn text;
  v_old text := $a$p_payload ->> 'relation' in ('child', 'spouse', 'parent', 'other')$a$;
  v_new text := $a$p_payload ->> 'relation' in ('son', 'daughter', 'husband', 'wife', 'father', 'mother', 'brother', 'sister', 'relative', 'companion', 'other')$a$;
begin
  foreach v_fn in array array['site_form_submit', 'site_book'] loop
    select pg_get_functiondef(p.oid) into v_def from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname = v_fn;
    if v_def like '%''companion''%' then continue; end if;
    if strpos(v_def, v_old) = 0 then raise exception 'site touch core patch: relation anchor missing in %', v_fn; end if;
    execute replace(v_def, v_old, v_new);
  end loop;
end
$patch$;

-- The Desk line carries core's "ask reception" (a different name on a shared number: who is this?).
do $patch$
declare
  v_def text := pg_get_functiondef('public._site_web_task(uuid,uuid,jsonb,text,text,text,timestamptz,text,jsonb)'::regprocedure);
begin
  if v_def like '%ask_reception%' then return; end if;
  if strpos(v_def, $a$'owner_name', p_person ->> 'owner_name'));$a$) = 0
     or strpos(v_def, $b$ - 'owner_name') || v_data$b$) = 0 then
    raise exception 'site touch core patch: web task anchors missing';
  end if;
  v_def := replace(v_def, $a$'owner_name', p_person ->> 'owner_name'));$a$,
                   $a$'owner_name', p_person ->> 'owner_name',
    'ask_reception', case when p_person ->> 'ask_reception' = 'true' then true end));$a$);
  v_def := replace(v_def, $b$ - 'owner_name') || v_data$b$, $b$ - 'owner_name' - 'ask_reception') || v_data$b$);
  execute v_def;
end
$patch$;
