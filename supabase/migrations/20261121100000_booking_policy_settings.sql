-- Booking policy settings at four levels (specs/010 data-model §1). One row per (level, scope, key).
-- Written only through set_booking_policy() / merge_row. A soft-deleted row means "follow the level above".
-- Replaces doctor_booking_settings (demo data only, so no copy).

create or replace function public._booking_policy_value_ok(p_key text, p_value jsonb)
returns boolean
language plpgsql
immutable
set search_path = ''
as $$
declare
  v jsonb;
  t text;
  n numeric;
begin
  if p_value is null or jsonb_typeof(p_value) <> 'object' or not (p_value ? 'v') then
    return false;
  end if;
  v := p_value -> 'v';
  t := jsonb_typeof(v);
  if t = 'number' then
    n := (v #>> '{}')::numeric;
  end if;

  return case p_key
    when 'policy' then t = 'string' and (v #>> '{}') in ('fixed_time', 'mixed', 'period', 'booking_order', 'walk_in')
    when 'slot_minutes' then t = 'number' and n = trunc(n) and n between 5 and 480 and n % 5 = 0
    when 'period_max' then t = 'null' or (t = 'number' and n = trunc(n) and n between 1 and 500)
    when 'allow_over' then t = 'boolean'
    when 'walk_ins_between' then t = 'boolean'
    when 'over_max' then t = 'number' and n = trunc(n) and n between 1 and 50
    when 'late_after_min' then t = 'number' and n = trunc(n) and n between 0 and 240
    when 'follow_up_days' then t = 'number' and n = trunc(n) and n between 0 and 365
    when 'queue_rule' then t = 'string' and (v #>> '{}') in ('first_due', 'booked_when_due', 'booked_always')
    when 'work_mode' then t = 'string' and (v #>> '{}') in ('reception_all', 'doctor_records')
    when 'wait_limit_min' then t = 'number' and n = trunc(n) and n between 5 and 180
    else false
  end;
end;
$$;

revoke all on function public._booking_policy_value_ok(text, jsonb) from public, anon, authenticated;

create table public.booking_policy_settings (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  level              text not null check (level in ('institution', 'branch', 'department', 'doctor')),
  branch_id          uuid,
  department_id      uuid,
  doctor_id          uuid,
  key                text not null check (key in (
                       'policy', 'slot_minutes', 'period_max', 'allow_over', 'over_max', 'late_after_min',
                       'follow_up_days', 'queue_rule', 'walk_ins_between', 'work_mode', 'wait_limit_min')),
  value              jsonb not null,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint booking_policy_settings_id_org_key unique (id, org_id),
  constraint booking_policy_settings_branch_fk foreign key (branch_id, org_id)
    references public.branches (id, org_id),
  constraint booking_policy_settings_department_fk foreign key (department_id, org_id)
    references public.departments (id, org_id),
  constraint booking_policy_settings_doctor_fk foreign key (doctor_id, org_id)
    references public.doctors (id, org_id),
  constraint booking_policy_settings_scope check (
    (level = 'institution' and branch_id is null and department_id is null and doctor_id is null)
    or (level = 'branch' and branch_id is not null and department_id is null and doctor_id is null)
    or (level = 'department' and department_id is not null and branch_id is null and doctor_id is null)
    or (level = 'doctor' and doctor_id is not null and branch_id is null and department_id is null)),
  constraint booking_policy_settings_key_level check (
    (key <> 'work_mode' or level <> 'department')
    and (key <> 'wait_limit_min' or level in ('institution', 'branch'))),
  constraint booking_policy_settings_value_ok check (public._booking_policy_value_ok(key, value))
);

create unique index booking_policy_settings_live_key
  on public.booking_policy_settings (org_id, level, coalesce(branch_id, department_id, doctor_id), key)
  where deleted_at is null;

create index booking_policy_settings_key_level
  on public.booking_policy_settings (org_id, key, level) where deleted_at is null;
create index booking_policy_settings_branch_idx on public.booking_policy_settings (branch_id, org_id)
  where branch_id is not null;
create index booking_policy_settings_department_idx on public.booking_policy_settings (department_id, org_id)
  where department_id is not null;
create index booking_policy_settings_doctor_idx on public.booking_policy_settings (doctor_id, org_id)
  where doctor_id is not null;
create index booking_policy_settings_created_by_idx on public.booking_policy_settings (created_by);
create index booking_policy_settings_updated_by_idx on public.booking_policy_settings (updated_by);
create index booking_policy_settings_device_idx on public.booking_policy_settings (device_id);

create trigger booking_policy_settings_stamp before insert or update on public.booking_policy_settings
  for each row execute function public.stamp_server_received_at();

alter table public.booking_policy_settings enable row level security;

create policy booking_policy_settings_select on public.booking_policy_settings
  for select to authenticated
  using (org_id in (select public.my_org_ids()));

-- The old per-doctor table is replaced by this one.
drop table public.doctor_booking_settings;
