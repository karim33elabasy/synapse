-- Doctor absence (specs/011, US3, M6): one call per patient, with outcomes and prices.
--
-- `call_items` stays one row per booking (the told logic and the keep-closed trigger depend on it).
-- New columns:
-- - `absence_id`: the absence the call is about (null for the old "Dr X today" calls, which keep
--   `source_id` = the day row);
-- - `group_key`: `<absence>|<contact>`; the call list shows one row per group (one per patient);
-- - `outcome`: `told | no_answer | wrong_number | could_not_reach | not_needed` (null while open);
-- - `old_price_minor`, `new_price_minor`: copied from the decision.
-- `change` gains `substitute` and `starts_later`.
--
-- A final outcome (`told`, `wrong_number`, `could_not_reach`, `not_needed`) is kept: a late
-- `no_answer` from another PC never overwrites it (trigger, silent, like the closed status).
--
-- Permission: working the call list is lowered from `appointments.manage` to "the reception that
-- books or runs the queue" (`appointments.manage` or `queue.manage`; the catalogue has no
-- `appointments.view` key, see docs/SUPABASE.md), with the branch in the member's reach
-- (`call_branch_scope`): `call_items`, and the `reminder_calls` attempts of a call item (rule
-- `doctor_absent`). "Wrong number" writes the built-in patient flag `check_phone` (`contact_flags`),
-- which such a member may set without `patients.edit`. In merge_row this is the internal permission
-- name `call_list`.
--
-- `reminder_calls.outcome` gains `wrong_number` (the attempt of a "Wrong number").
--
-- The built-in flag `check_phone` ("Check phone") is seeded for every clinic with the deterministic
-- id `_uuid_v5(org || 'flag' || 'check_phone')`, also for new clinics (`seed_patient_flags`).
--
-- `set_clinic_rules` accepts `patient_whatsapp`: the clinic's WhatsApp number (E.164) or null.
--
-- Live functions are patched at exact anchors; the migration stops when an anchor moved and skips a
-- patch that is already there.

alter table public.call_items add column if not exists absence_id uuid;
alter table public.call_items add column if not exists group_key text;
alter table public.call_items add column if not exists outcome text;
alter table public.call_items add column if not exists old_price_minor bigint;
alter table public.call_items add column if not exists new_price_minor bigint;

do $do$
declare
  v_def text;
begin
  if not exists (select 1 from pg_constraint where conname = 'call_items_absence_fk') then
    alter table public.call_items add constraint call_items_absence_fk
      foreign key (absence_id, org_id) references public.doctor_absences (id, org_id);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'call_items_group_key_check') then
    alter table public.call_items add constraint call_items_group_key_check
      check (group_key is null or char_length(group_key) between 1 and 120);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'call_items_outcome_check') then
    alter table public.call_items add constraint call_items_outcome_check
      check (outcome is null or outcome in ('told', 'no_answer', 'wrong_number', 'could_not_reach', 'not_needed'));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'call_items_prices_check') then
    alter table public.call_items add constraint call_items_prices_check
      check ((old_price_minor is null or old_price_minor >= 0) and (new_price_minor is null or new_price_minor >= 0));
  end if;
  -- `change`: compared with the live check before it is replaced.
  select pg_get_constraintdef(c.oid) into v_def from pg_constraint c
  where c.conrelid = 'public.call_items'::regclass and c.conname = 'call_items_change_check';
  if v_def is null or v_def not like '%starts_later%' then
    if v_def is distinct from
       'CHECK ((change = ANY (ARRAY[''cancelled''::text, ''sent_home''::text, ''other_doctor''::text, ''later''::text, ''not_changed''::text])))' then
      raise exception 'call_items_change_check differs from the expected definition: %', v_def;
    end if;
    alter table public.call_items drop constraint call_items_change_check;
    alter table public.call_items add constraint call_items_change_check check (
      change in ('cancelled', 'sent_home', 'other_doctor', 'later', 'not_changed', 'substitute', 'starts_later'));
  end if;
  -- `reminder_calls.outcome`: a "Wrong number" attempt is kept as such.
  select pg_get_constraintdef(c.oid) into v_def from pg_constraint c
  where c.conrelid = 'public.reminder_calls'::regclass and c.conname = 'reminder_calls_outcome_check';
  if v_def is null or v_def not like '%wrong_number%' then
    if v_def is distinct from
       'CHECK ((outcome = ANY (ARRAY[''reached''::text, ''no_answer''::text, ''changed''::text, ''cancelled''::text])))' then
      raise exception 'reminder_calls_outcome_check differs from the expected definition: %', v_def;
    end if;
    alter table public.reminder_calls drop constraint reminder_calls_outcome_check;
    alter table public.reminder_calls add constraint reminder_calls_outcome_check check (
      outcome in ('reached', 'no_answer', 'changed', 'cancelled', 'wrong_number'));
  end if;
end
$do$;

create index if not exists call_items_absence_fk_idx on public.call_items (absence_id, org_id);
create index if not exists call_items_group_idx on public.call_items (org_id, group_key);

-- A closed item stays closed, and a final outcome stays as it is.
create or replace function public._call_items_keep_closed()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if old.status = 'closed' and new.status is distinct from 'closed' then
    new.status := 'closed';
  end if;
  if old.outcome in ('told', 'wrong_number', 'could_not_reach', 'not_needed')
     and new.outcome is distinct from old.outcome then
    -- Told beats everything; any other final outcome only gives way to told.
    if not (new.outcome = 'told' and old.outcome <> 'told') then
      new.outcome := old.outcome;
    end if;
  end if;
  return new;
end;
$$;

revoke all on function public._call_items_keep_closed() from public, anon, authenticated;

-- The built-in flag "Check phone".
do $mig$
declare
  v_def text := pg_get_functiondef('public.seed_patient_flags(uuid)'::regprocedure);
  v_anchor constant text := $a$    ('often_late', 'Often late', 'يتأخر عادة', 4, 1)
$a$;
  v_new constant text := $a$    ('often_late', 'Often late', 'يتأخر عادة', 4, 1),
    ('check_phone', 'Check phone', 'مراجعة رقم التليفون', 1, 2)
$a$;
begin
  if v_def like '%check_phone%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'seed_patient_flags anchor not found exactly once';
  end if;
  execute replace(v_def, v_anchor, v_new);
end;
$mig$;

revoke all on function public.seed_patient_flags(uuid) from public, anon, authenticated;

select public.seed_patient_flags(o.id) from public.organizations o;

-- merge_row: the new columns, the lowered permission with the branch check, and "Check phone".
do $mig$
declare
  v_def text := pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamptz)'::regprocedure);
  v_new text := v_def;
  pairs text[][] := array[
    array[$a$      'device_id', 'was_date', 'was_starts_min']$a$,
          $a$      'device_id', 'was_date', 'was_starts_min', 'absence_id', 'group_key', 'outcome', 'old_price_minor',
      'new_price_minor']$a$],
    array[$a$    when p_table in ('reminder_calls', 'call_items') then 'appointments.manage'
$a$,
          $a$    when p_table = 'call_items'
         or (p_table = 'reminder_calls'
             and (p_data ->> 'rule_key' = 'doctor_absent' or nullif(p_data ->> 'call_item_id', '') is not null))
      then 'call_list'
    when p_table = 'reminder_calls' then 'appointments.manage'
    when p_table = 'contact_flags' and exists (
        select 1 from public.patient_flags f
        where f.id = coalesce(nullif(p_data ->> 'flag_id', '')::uuid,
                              (select cf.flag_id from public.contact_flags cf where cf.id = p_id))
          and f.id = public._uuid_v5(f.org_id::text || 'flag' || 'check_phone')
          and not public.has_permission(f.org_id, 'patients.edit'))
      then 'call_list'
$a$],
    array[$a$  elsif not public.has_permission(v_org, v_perm) then
    if not (p_table = 'appointments' and public.has_permission(v_org, 'queue.manage')) then$a$,
          $a$  elsif v_perm = 'call_list'
        and (public.has_permission(v_org, 'appointments.manage') or public.has_permission(v_org, 'queue.manage')) then
    null;
  elsif not public.has_permission(v_org, v_perm) then
    if not (p_table = 'appointments' and public.has_permission(v_org, 'queue.manage')) then$a$],
    array[$a$  if p_table = 'doctor_absences' then
    perform public._doctor_absence_guard($a$,
          $a$  -- specs/011 US3: a call item and its attempts stay within the member's branches.
  if p_table = 'call_items' or (p_table = 'reminder_calls' and v_perm = 'call_list') then
    execute format('select branch_id from public.%I where id = $1', p_table) into v_branch using p_id;
    v_branch := coalesce(nullif(p_data ->> 'branch_id', '')::uuid, v_branch);
    if v_branch is not null and not public._member_in_branch(v_org, v_member, v_branch) then
      raise exception 'call_branch_scope' using errcode = 'P0001';
    end if;
    v_branch := null;
  end if;

  if p_table = 'doctor_absences' then
    perform public._doctor_absence_guard($a$]
  ];
  i int;
begin
  if v_def like '%call_branch_scope%' then
    return;
  end if;
  for i in 1 .. array_length(pairs, 1) loop
    if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
      raise exception 'merge_row anchor % not found exactly once (call_items groups)', i;
    end if;
    v_new := replace(v_new, pairs[i][1], pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;

revoke all on function public.merge_row(text, uuid, text, jsonb, timestamptz) from public, anon;
grant execute on function public.merge_row(text, uuid, text, jsonb, timestamptz) to authenticated;

-- set_clinic_rules: `patient_whatsapp`, an E.164 number or null.
do $mig$
declare
  v_def text := pg_get_functiondef('public.set_clinic_rules(uuid,jsonb)'::regprocedure);
  v_new text := v_def;
  pairs text[][] := array[
    array[$a$'when_closed', 'not_here_after') then$a$,
          $a$'when_closed', 'not_here_after', 'patient_whatsapp') then$a$],
    array[$a$  if p_patch ? 'timezone' then
    v_tz := p_patch ->> 'timezone';$a$,
          $a$  if p_patch ? 'patient_whatsapp' and jsonb_typeof(p_patch -> 'patient_whatsapp') <> 'null'
     and (jsonb_typeof(p_patch -> 'patient_whatsapp') <> 'string'
          or (p_patch ->> 'patient_whatsapp') !~ '^\+[1-9][0-9]{7,14}$') then
    raise exception 'invalid_value' using errcode = 'P0001';
  end if;

  if p_patch ? 'timezone' then
    v_tz := p_patch ->> 'timezone';$a$]
  ];
  i int;
begin
  if v_def like '%patient_whatsapp%' then
    return;
  end if;
  for i in 1 .. array_length(pairs, 1) loop
    if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
      raise exception 'set_clinic_rules anchor % not found exactly once', i;
    end if;
    v_new := replace(v_new, pairs[i][1], pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;
