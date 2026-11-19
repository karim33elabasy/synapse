-- Guided steps engine (specs/013, G2): the Help switch follows the person, and the owner shapes the
-- clinic's guided steps.
--
-- members.help_mode: null = automatic (on for the member's first 10 sign-in days), 'on' or 'off'.
-- members.help_days: the sign-in days counted so far; members.help_last_day: the last one counted.
-- set_my_help(p_mode): the caller's own choice, on every active member row of the account (like
--   set_my_language). Errors: invalid_input, not_allowed.
-- note_help_day(p_day): counts one sign-in day once (p_day must be within a day of the clinic's date).
--   Returns the new count. Errors: invalid_input, not_allowed.
-- set_clinic_rules accepts `guide`:
--   {off_flows[], off_steps[], long_wait_min 5–240, close_warn_min 0–180, close_at 'HH:MM'|null,
--    offline_warn_h 1–48, doctor_late_min 5–120}
--   merged key by key; `off_steps` may not hold a step of _guide_required_steps(); anything else is
--   `invalid_value` (the clinic rules' existing error key).

alter table public.members add column if not exists help_mode text;
alter table public.members add column if not exists help_days smallint not null default 0;
alter table public.members add column if not exists help_last_day date;

do $do$
begin
  if not exists (select 1 from pg_constraint where conname = 'members_help_mode_check') then
    alter table public.members add constraint members_help_mode_check
      check (help_mode is null or help_mode in ('on', 'off'));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'members_help_days_check') then
    alter table public.members add constraint members_help_days_check check (help_days between 0 and 999);
  end if;
end
$do$;

create or replace function public.set_my_help(p_mode text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_mode is not null and p_mode not in ('on', 'off') then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.members m where m.user_id = (select auth.uid()) and m.is_active) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  update public.members m
     set help_mode = p_mode, updated_at = now()
   where m.user_id = (select auth.uid())
     and m.help_mode is distinct from p_mode;
end;
$$;

create or replace function public.note_help_day(p_day date)
returns smallint
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_today date;
  v_days smallint;
begin
  select (now() at time zone coalesce(o.timezone, 'Africa/Cairo'))::date into v_today
  from public.members m join public.organizations o on o.id = m.org_id
  where m.user_id = (select auth.uid()) and m.is_active
  order by m.created_at
  limit 1;
  if v_today is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_day is null or abs(p_day - v_today) > 1 then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  update public.members m
     set help_days = least(m.help_days + 1, 999), help_last_day = p_day, updated_at = now()
   where m.user_id = (select auth.uid())
     and m.is_active
     and m.help_last_day is distinct from p_day;
  select max(m.help_days) into v_days from public.members m
  where m.user_id = (select auth.uid()) and m.is_active;
  return coalesce(v_days, 0);
end;
$$;

revoke all on function public.set_my_help(text) from public, anon;
revoke all on function public.note_help_day(date) from public, anon;
grant execute on function public.set_my_help(text) to authenticated;
grant execute on function public.note_help_day(date) to authenticated;

-- set_clinic_rules: the `guide` key.
do $mig$
declare
  v_def text := pg_get_functiondef('public.set_clinic_rules(uuid,jsonb)'::regprocedure);
  v_new text := v_def;
  pairs text[][] := array[
    array[$a$'patient_whatsapp', 'setup', 'name') then$a$,
          $a$'patient_whatsapp', 'setup', 'name', 'guide') then$a$],
    array[$a$  if p_patch ? 'setup' then
    v_item := p_patch -> 'setup';$a$,
          $a$  -- specs/013 G2: the clinic's guided steps.
  if p_patch ? 'guide' then
    v_item := p_patch -> 'guide';
    if jsonb_typeof(v_item) <> 'object' then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    for v_mk in select jsonb_object_keys(v_item) loop
      if v_mk not in ('off_flows', 'off_steps', 'long_wait_min', 'close_warn_min', 'close_at',
                      'offline_warn_h', 'doctor_late_min') then
        raise exception 'invalid_value' using errcode = 'P0001';
      end if;
    end loop;
    if (v_item ? 'off_flows' and (jsonb_typeof(v_item -> 'off_flows') <> 'array'
          or exists (select 1 from jsonb_array_elements(v_item -> 'off_flows') e
                     where jsonb_typeof(e) <> 'string' or (e #>> '{}') !~ '^[a-z_]{2,40}$')))
       or (v_item ? 'off_steps' and (jsonb_typeof(v_item -> 'off_steps') <> 'array'
          or exists (select 1 from jsonb_array_elements(v_item -> 'off_steps') e
                     where jsonb_typeof(e) <> 'string'
                        or (e #>> '{}') !~ '^[a-z_]{2,40}\.[a-z_]{2,40}$'
                        or (e #>> '{}') = any (public._guide_required_steps())))) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
    if (v_item ? 'long_wait_min' and not coalesce((v_item ->> 'long_wait_min') ~ '^[0-9]{1,3}$'
          and (v_item ->> 'long_wait_min')::int between 5 and 240, false))
       or (v_item ? 'close_warn_min' and not coalesce((v_item ->> 'close_warn_min') ~ '^[0-9]{1,3}$'
          and (v_item ->> 'close_warn_min')::int between 0 and 180, false))
       or (v_item ? 'offline_warn_h' and not coalesce((v_item ->> 'offline_warn_h') ~ '^[0-9]{1,2}$'
          and (v_item ->> 'offline_warn_h')::int between 1 and 48, false))
       or (v_item ? 'doctor_late_min' and not coalesce((v_item ->> 'doctor_late_min') ~ '^[0-9]{1,3}$'
          and (v_item ->> 'doctor_late_min')::int between 5 and 120, false))
       or (v_item ? 'close_at' and jsonb_typeof(v_item -> 'close_at') <> 'null'
          and not coalesce((v_item ->> 'close_at') ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$', false)) then
      raise exception 'invalid_value' using errcode = 'P0001';
    end if;
  end if;

  if p_patch ? 'setup' then
    v_item := p_patch -> 'setup';$a$],
    array[$a$- 'approvals' - 'patients' - 'calling' - 'setup' - 'name');$a$,
          $a$- 'approvals' - 'patients' - 'calling' - 'setup' - 'name' - 'guide');
  if p_patch ? 'guide' then
    v_settings := jsonb_set(v_settings, '{guide}',
      -- A null value (close_at cleared) removes the key.
      jsonb_strip_nulls(coalesce(v_old -> 'guide', '{}'::jsonb) || (p_patch -> 'guide')));
  end if;$a$]
  ];
  i int;
begin
  if v_def like '%specs/013 G2%' then
    return;
  end if;
  for i in 1 .. array_length(pairs, 1) loop
    if (length(v_new) - length(replace(v_new, pairs[i][1], ''))) / length(pairs[i][1]) <> 1 then
      raise exception 'set_clinic_rules anchor % not found exactly once (guide)', i;
    end if;
    v_new := replace(v_new, pairs[i][1], pairs[i][2]);
  end loop;
  execute v_new;
end;
$mig$;
