-- Setup wizard (specs/012, US1/US2, M5): the setup guide's progress belongs to the clinic, and the
-- clinic identity page writes the clinic's name.
--
-- `set_clinic_rules` accepts two more top-level keys:
-- - `setup`: `{kind?, accepted?, finished?}` (data-model §1).
--   - `kind` is one of solo, polyclinic, dental, sessions, with_cashier, charity, other.
--   - `accepted` is a list of page names; it is merged with the stored list as a set.
--   - `finished: true` sets `finished_at` and `finished_by` once; `finished: false` is ignored (a finished
--     guide is never reopened).
-- - `name`: the clinic's name as patients know it (`organizations.name`, 2–60 characters).
-- `brand` also accepts `name_en` (the clinic's English name, up to 60 characters, or null).
--
-- Live functions are patched at exact anchors; the migration stops when an anchor moved and skips a patch
-- that is already there.

do $mig$
declare
  v_def text := pg_get_functiondef('public.set_clinic_rules(uuid,jsonb)'::regprocedure);
  v_new text := v_def;
  pairs text[][] := array[
    -- 1. The two new top-level keys.
    array[$a$'when_closed', 'not_here_after', 'patient_whatsapp') then$a$,
          $a$'when_closed', 'not_here_after', 'patient_whatsapp', 'setup', 'name') then$a$],
    -- 2. The English name in the brand.
    array[$a$if v_mk not in ('logo_path', 'logo_version', 'phone', 'address') then$a$,
          $a$if v_mk not in ('logo_path', 'logo_version', 'phone', 'address', 'name_en') then$a$],
    -- 3. Validate `name_en`, `name` and `setup`, before the time zone.
    array[$a$  if p_patch ? 'timezone' then
    v_tz := p_patch ->> 'timezone';$a$,
          $a$  if p_patch ? 'brand' and (p_patch -> 'brand') ? 'name_en'
     and jsonb_typeof(p_patch -> 'brand' -> 'name_en') <> 'null'
     and (jsonb_typeof(p_patch -> 'brand' -> 'name_en') <> 'string'
          or char_length(p_patch -> 'brand' ->> 'name_en') > 60) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;

  if p_patch ? 'name' and (jsonb_typeof(p_patch -> 'name') <> 'string'
      or char_length(btrim(p_patch ->> 'name')) not between 2 and 60) then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;

  if p_patch ? 'setup' then
    v_item := p_patch -> 'setup';
    if jsonb_typeof(v_item) <> 'object' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    for v_mk in select jsonb_object_keys(v_item) loop
      if v_mk not in ('kind', 'accepted', 'finished') then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
    end loop;
    if v_item ? 'kind' and not coalesce((v_item ->> 'kind') = any (array['solo', 'polyclinic', 'dental',
        'sessions', 'with_cashier', 'charity', 'other']), false) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'accepted' and (jsonb_typeof(v_item -> 'accepted') <> 'array'
        or exists (select 1 from jsonb_array_elements(v_item -> 'accepted') e
                   where jsonb_typeof(e) <> 'string'
                      or (e #>> '{}') not in ('identity', 'branches', 'specialties', 'prices', 'doctors',
                                               'booking_style', 'money', 'staff', 'finish'))) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if v_item ? 'finished' and jsonb_typeof(v_item -> 'finished') <> 'boolean' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
  end if;

  if p_patch ? 'timezone' then
    v_tz := p_patch ->> 'timezone';$a$],
    -- 4. `setup` and `name` are not copied into settings as they are.
    array[$a$- 'approvals' - 'patients' - 'calling');$a$,
          $a$- 'approvals' - 'patients' - 'calling' - 'setup' - 'name');
  if p_patch ? 'setup' then
    v_settings := jsonb_set(v_settings, '{setup}', public._setup_merge(v_old -> 'setup', p_patch -> 'setup', v_member));
  end if;$a$],
    -- 5. The name column.
    array[$a$      currency = coalesce(v_cur, currency)
  where id = p_org$a$,
          $a$      currency = coalesce(v_cur, currency),
      name = case when p_patch ? 'name' then btrim(p_patch ->> 'name') else name end
  where id = p_org$a$]
  ];
  i int;
begin
  if v_def like '%_setup_merge%' then
    return;
  end if;
  for i in 1 .. array_length(pairs, 1) loop
    if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
      raise exception 'set_clinic_rules anchor % not found exactly once', i;
    end if;
    v_new := replace(v_new, pairs[i][1], pairs[i][2]);
  end loop;
  -- The helper must exist before the patched function is compiled.
  execute $f$
create or replace function public._setup_merge(p_old jsonb, p_patch jsonb, p_member uuid)
returns jsonb
language sql
stable
set search_path = ''
as $b$
  select jsonb_strip_nulls(jsonb_build_object(
    'kind', coalesce(p_patch ->> 'kind', p_old ->> 'kind'),
    'accepted', (
      select coalesce(jsonb_agg(distinct x order by x), '[]'::jsonb)
      from (
        select jsonb_array_elements_text(coalesce(p_old -> 'accepted', '[]'::jsonb)) as x
        union
        select jsonb_array_elements_text(coalesce(p_patch -> 'accepted', '[]'::jsonb))
      ) a
    ),
    'finished_at', coalesce(p_old ->> 'finished_at',
      case when (p_patch ->> 'finished')::boolean is true then to_jsonb(now())#>>'{}' end),
    'finished_by', coalesce(p_old ->> 'finished_by',
      case when (p_patch ->> 'finished')::boolean is true then p_member::text end)
  ));
$b$;
$f$;
  execute v_new;
end;
$mig$;

revoke all on function public._setup_merge(jsonb, jsonb, uuid) from public, anon, authenticated;
