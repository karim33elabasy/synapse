-- Doctor absence (specs/011, US1, M1): one record per absence above the per-day rows.
--
-- `doctor_absences` holds the doctor, the branches (`branch_ids`, a jsonb array; null = all of the
-- doctor's branches), the dates, an optional part-of-a-day window, the reason and note, an optional
-- default substitute and the state (open / ended). The app writes it together with one
-- `doctor_day_status` row per branch and day (they stay the booking guard), in one local transaction.
--
-- New permission `doctors.absence` ("Record doctor absence"): in the catalogue, in the receptionist
-- and branch-manager presets (the owner holds every key), and given to every existing role that holds
-- `appointments.manage`, so nobody loses what they could do.
--
-- merge_row: the table is whitelisted (permission `doctors.absence`) and checked by
-- `_doctor_absence_guard`: branch reach (`absence_branch_scope`), no start in the past
-- (`absence_in_past`), dates in order (`absence_dates`), at most 90 days (`absence_too_long`), the
-- window rules (`absence_window`), and which fields an update may change. Every patch of the live
-- definitions uses exact anchors and raises when an anchor moved.

create table if not exists public.doctor_absences (
  id                    uuid primary key,
  org_id                uuid not null references public.organizations (id),
  doctor_id             uuid not null,
  branch_ids            jsonb,
  from_date             date not null,
  to_date               date not null,
  from_min              smallint,
  to_min                smallint,
  period_id             uuid,
  reason_code           text not null default 'sick'
                        check (reason_code in ('sick', 'travel', 'conference', 'personal', 'emergency', 'other')),
  reason_text           text check (reason_text is null or char_length(reason_text) <= 200),
  default_substitute_id uuid,
  state                 text not null default 'open' check (state in ('open', 'ended')),
  ended_at              timestamptz,
  ended_reason          text check (ended_reason is null or char_length(ended_reason) <= 200),
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  created_by            uuid references public.members (id),
  updated_by            uuid references public.members (id),
  device_id             uuid references public.devices (id),
  deleted_at            timestamptz,
  server_received_at    timestamptz not null default now(),
  field_times           jsonb not null default '{}'::jsonb,
  constraint doctor_absences_id_org_key unique (id, org_id),
  constraint doctor_absences_doctor_fk foreign key (doctor_id, org_id) references public.doctors (id, org_id),
  constraint doctor_absences_substitute_fk foreign key (default_substitute_id, org_id)
    references public.doctors (id, org_id),
  constraint doctor_absences_period_fk foreign key (period_id, org_id) references public.doctor_periods (id, org_id),
  -- `to_date >= from_date`
  constraint doctor_absences_dates check (to_date >= from_date),
  -- `0 <= from_min < to_min <= 1440`, both or neither
  constraint doctor_absences_window check (
    (from_min is null and to_min is null)
    or (from_min is not null and to_min is not null and 0 <= from_min and from_min < to_min and to_min <= 1440)),
  -- Part of a day only when `from_date = to_date`
  constraint doctor_absences_window_one_day check (from_min is null or from_date = to_date),
  -- `reason_text` ≤ 200, required when the reason is `other`
  constraint doctor_absences_other_text check (
    reason_code <> 'other' or char_length(btrim(coalesce(reason_text, ''))) > 0),
  -- `default_substitute_id` must not be `doctor_id`
  constraint doctor_absences_substitute_not_self check (default_substitute_id is distinct from doctor_id),
  constraint doctor_absences_branch_ids_array check (
    branch_ids is null or jsonb_typeof(branch_ids) in ('array', 'null'))
);

create index if not exists doctor_absences_doctor_from_idx
  on public.doctor_absences (org_id, doctor_id, from_date);
create index if not exists doctor_absences_doctor_fk_idx on public.doctor_absences (doctor_id, org_id);
create index if not exists doctor_absences_substitute_fk_idx
  on public.doctor_absences (default_substitute_id, org_id);
create index if not exists doctor_absences_period_fk_idx on public.doctor_absences (period_id, org_id);
create index if not exists doctor_absences_created_by_idx on public.doctor_absences (created_by);
create index if not exists doctor_absences_updated_by_idx on public.doctor_absences (updated_by);
create index if not exists doctor_absences_device_idx on public.doctor_absences (device_id);

create trigger doctor_absences_stamp before insert or update on public.doctor_absences
  for each row execute function public.stamp_server_received_at();

alter table public.doctor_absences enable row level security;
create policy doctor_absences_select on public.doctor_absences
  for select to authenticated
  using (org_id in (select public.my_org_ids()));
-- No insert/update/delete policies: written only through merge_row (doctors.absence).

do $do$
begin
  if not exists (select 1 from pg_publication_tables
                 where pubname = 'powersync' and schemaname = 'public' and tablename = 'doctor_absences') then
    alter publication powersync add table public.doctor_absences;
  end if;
end
$do$;

-- The absence rules merge_row applies (security definer, not callable by clients). [p_eff] is the
-- write's effective time (device time, never after now), so an absence recorded offline yesterday
-- for yesterday is judged by the day it was recorded on.
create or replace function public._doctor_absence_guard(
  p_org uuid, p_member uuid, p_id uuid, p_data jsonb, p_eff timestamptz)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_old public.doctor_absences;
  v_today date := public._clinic_date(p_org, p_eff);
  v_doctor uuid;
  v_branches jsonb;
  v_from date;
  v_to date;
  v_fm integer;
  v_tm integer;
  v_state text;
  v_branch uuid;
  v_key text;
begin
  select * into v_old from public.doctor_absences a where a.id = p_id and a.org_id = p_org;

  v_doctor := case when p_data ? 'doctor_id' then nullif(p_data ->> 'doctor_id', '')::uuid else v_old.doctor_id end;
  v_branches := case when p_data ? 'branch_ids' then p_data -> 'branch_ids' else v_old.branch_ids end;
  if v_branches is not null and jsonb_typeof(v_branches) = 'null' then
    v_branches := null;
  end if;
  v_from := case when p_data ? 'from_date' then nullif(p_data ->> 'from_date', '')::date else v_old.from_date end;
  v_to := case when p_data ? 'to_date' then nullif(p_data ->> 'to_date', '')::date else v_old.to_date end;
  v_fm := case when p_data ? 'from_min' then nullif(p_data ->> 'from_min', '')::integer else v_old.from_min end;
  v_tm := case when p_data ? 'to_min' then nullif(p_data ->> 'to_min', '')::integer else v_old.to_min end;
  v_state := case when p_data ? 'state' then p_data ->> 'state' else v_old.state end;

  if v_doctor is null or v_from is null or v_to is null then
    raise exception 'absence_dates' using errcode = 'P0001';
  end if;

  -- Branch reach: every named branch, or every branch of the doctor (all branches when his list is
  -- empty), must be reachable by the writer.
  for v_branch in
    select x::uuid from jsonb_array_elements_text(
      case when jsonb_typeof(v_branches) = 'array' then v_branches else '[]'::jsonb end) as x
    union
    select b.id from public.branches b
    where v_branches is null and b.org_id = p_org and b.is_active
      and (coalesce(jsonb_typeof((select d.branch_ids from public.doctors d where d.id = v_doctor)), 'null') <> 'array'
           or (select d.branch_ids from public.doctors d where d.id = v_doctor) ? b.id::text)
  loop
    if not public._member_in_branch(p_org, p_member, v_branch) then
      raise exception 'absence_branch_scope' using errcode = 'P0001';
    end if;
  end loop;

  if v_old.id is null then
    if v_from < v_today then
      raise exception 'absence_in_past' using errcode = 'P0001';
    end if;
  else
    -- Only the end, the note, the default substitute and the ending change after it is recorded.
    foreach v_key in array array['doctor_id', 'branch_ids', 'from_min', 'to_min', 'period_id', 'reason_code'] loop
      if p_data ? v_key and (p_data -> v_key) is distinct from (to_jsonb(v_old) -> v_key)
         and not (jsonb_typeof(p_data -> v_key) = 'null' and (to_jsonb(v_old) -> v_key) is null) then
        raise exception 'immutable_field' using errcode = 'P0001';
      end if;
    end loop;
    if v_from is distinct from v_old.from_date
       and (v_from < v_old.from_date or v_old.from_date < v_today) then
      raise exception 'absence_in_past' using errcode = 'P0001';
    end if;
    if v_to is distinct from v_old.to_date and v_to < v_today then
      raise exception 'absence_in_past' using errcode = 'P0001';
    end if;
    if v_old.state = 'ended' and v_state is distinct from 'ended' then
      raise exception 'bad_transition' using errcode = 'P0001';
    end if;
  end if;

  if v_to < v_from then
    raise exception 'absence_dates' using errcode = 'P0001';
  end if;
  if v_to - v_from + 1 > 90 then
    raise exception 'absence_too_long' using errcode = 'P0001';
  end if;
  if (v_fm is null) <> (v_tm is null)
     or (v_fm is not null and (v_fm < 0 or v_fm >= v_tm or v_tm > 1440 or v_from <> v_to)) then
    raise exception 'absence_window' using errcode = 'P0001';
  end if;
end;
$$;

revoke all on function public._doctor_absence_guard(uuid, uuid, uuid, jsonb, timestamptz)
  from public, anon, authenticated;

-- merge_row: whitelist doctor_absences, its permission, and call the guard before the foreign-key
-- checks. Three exact anchors on the live definition.
do $do$
declare
  v_def text;
  v_new text;
  v_cols_anchor text := E'    when ''doctor_day_status'' then array[''branch_id'', ''doctor_id'', ''date'', ''status'',';
  v_perm_anchor text := E'    when p_table = ''doctor_day_status'' then ''appointments.manage''\n';
  v_guard_anchor text := E'  for v_i in 1 .. array_length(v_fk_cols, 1) loop\n';
begin
  select pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure) into v_def;
  if position('''doctor_absences''' in v_def) > 0 then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_cols_anchor, ''))) / length(v_cols_anchor) <> 1
     or (length(v_def) - length(replace(v_def, v_perm_anchor, ''))) / length(v_perm_anchor) <> 1
     or (length(v_def) - length(replace(v_def, v_guard_anchor, ''))) / length(v_guard_anchor) <> 1 then
    raise exception 'merge_row anchor not found exactly once (doctor_absences)';
  end if;
  v_new := replace(v_def, v_cols_anchor,
    E'    when ''doctor_absences'' then array[''doctor_id'', ''branch_ids'', ''from_date'', ''to_date'',\n'
    || E'      ''from_min'', ''to_min'', ''period_id'', ''reason_code'', ''reason_text'', ''default_substitute_id'',\n'
    || E'      ''state'', ''ended_at'', ''ended_reason'', ''deleted_at'', ''updated_at'', ''device_id'']\n'
    || v_cols_anchor);
  v_new := replace(v_new, v_perm_anchor,
    E'    when p_table = ''doctor_absences'' then ''doctors.absence''\n' || v_perm_anchor);
  v_new := replace(v_new, v_guard_anchor,
    E'  if p_table = ''doctor_absences'' then\n'
    || E'    perform public._doctor_absence_guard(v_org, v_member, p_id, p_data, v_eff);\n'
    || E'  end if;\n\n'
    || v_guard_anchor);
  execute v_new;
end
$do$;

-- The permission catalogue gains doctors.absence (needs appointments.manage).
do $mig$
declare
  v_def text := pg_get_functiondef('public.permission_catalogue()'::regprocedure);
  v_anchor constant text := E'    (\'queue.manage\',';
  v_new constant text := E'    (\'doctors.absence\',          \'appointments\', array[\'appointments.manage\'],   false),\n'
                      || E'    (\'queue.manage\',';
begin
  if v_def not like '%doctors.absence%' then
    if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
      raise exception 'permission_catalogue anchor not found exactly once';
    end if;
    execute replace(v_def, v_anchor, v_new);
  end if;
end;
$mig$;

-- role_templates: the receptionist and the branch manager presets (the owner has every key).
do $mig$
declare
  v_def text := pg_get_functiondef('public.role_templates()'::regprocedure);
  v_rec constant text := E'"cash.manage": true}''::jsonb\n  union all\n  select ''accountant''';
  v_mgr constant text := '"tasks.manage": true}''::jsonb';
begin
  if v_def not like '%doctors.absence%' then
    if (length(v_def) - length(replace(v_def, v_rec, ''))) / length(v_rec) <> 1
       or (length(v_def) - length(replace(v_def, v_mgr, ''))) / length(v_mgr) <> 1 then
      raise exception 'role_templates anchor not found exactly once';
    end if;
    v_def := replace(v_def, v_rec,
      E'"cash.manage": true, "doctors.absence": true}''::jsonb\n  union all\n  select ''accountant''');
    v_def := replace(v_def, v_mgr, '"tasks.manage": true, "doctors.absence": true}''::jsonb');
    execute v_def;
  end if;
end;
$mig$;

revoke all on function public.role_templates() from public, anon, authenticated;

-- Existing roles: everyone who could manage appointments keeps recording absences.
update public.roles
set permissions = permissions || '{"doctors.absence": true}'::jsonb
where deleted_at is null
  and (permissions ->> 'appointments.manage') = 'true'
  and coalesce(permissions ->> 'doctors.absence', '') <> 'true';

-- audit_log: entity doctor_absences and the three actions, added to the live checks.
do $do$
declare
  v_vals text[];
begin
  select array_agg(m[1]) into v_vals
  from pg_constraint c,
       regexp_matches(pg_get_constraintdef(c.oid), '''([^'']+)''::text', 'g') as m
  where c.conrelid = 'public.audit_log'::regclass and c.conname = 'audit_log_entity_check';
  if v_vals is null or array_length(v_vals, 1) < 10 then
    -- The entity check is written as one array literal ('{a,b}'::text[]).
    select string_to_array(substring(pg_get_constraintdef(c.oid) from '''\{([^}]*)\}'''), ',') into v_vals
    from pg_constraint c
    where c.conrelid = 'public.audit_log'::regclass and c.conname = 'audit_log_entity_check';
  end if;
  if v_vals is null or array_length(v_vals, 1) < 10 then
    raise exception 'audit_log_entity_check not readable';
  end if;
  if not ('doctor_absences' = any (v_vals)) then
    v_vals := v_vals || array['doctor_absences'];
    alter table public.audit_log drop constraint audit_log_entity_check;
    execute format('alter table public.audit_log add constraint audit_log_entity_check check (entity = any (%L::text[]))', v_vals);
  end if;

  select array_agg(m[1]) into v_vals
  from pg_constraint c,
       regexp_matches(pg_get_constraintdef(c.oid), '''([^'']+)''::text', 'g') as m
  where c.conrelid = 'public.audit_log'::regclass and c.conname = 'audit_log_action_check';
  if v_vals is null or array_length(v_vals, 1) < 10 then
    raise exception 'audit_log_action_check not readable';
  end if;
  if not ('doctor_absence_set' = any (v_vals)) then
    v_vals := v_vals || array['doctor_absence_set', 'doctor_absence_changed', 'doctor_absence_ended'];
    alter table public.audit_log drop constraint audit_log_action_check;
    execute format('alter table public.audit_log add constraint audit_log_action_check check (action = any (%L::text[]))', v_vals);
  end if;
end
$do$;
