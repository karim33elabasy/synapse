-- A doctor's schedules (specs/003 data-model "doctor_schedules"). One regular schedule per doctor
-- (its id is derived, so two PCs make the same row); dated schedules cover a range of days.

create table public.doctor_schedules (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  doctor_id          uuid not null,
  kind               text not null check (kind in ('regular', 'dated')),
  valid_from         date,
  valid_to           date,
  label              text check (char_length(label) <= 40),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint doctor_schedules_id_org_key unique (id, org_id),
  constraint doctor_schedules_doctor_fk foreign key (doctor_id, org_id)
    references public.doctors (id, org_id),
  constraint doctor_schedules_dates check (
    (kind = 'regular' and valid_from is null and valid_to is null)
    or (kind = 'dated' and valid_from is not null and valid_to is not null and valid_from <= valid_to))
);

create index doctor_schedules_doctor_idx on public.doctor_schedules (org_id, doctor_id);

create trigger doctor_schedules_stamp before insert or update on public.doctor_schedules
  for each row execute function public.stamp_server_received_at();

alter table public.doctor_schedules enable row level security;

create policy doctor_schedules_select on public.doctor_schedules
  for select to authenticated
  using (org_id in (select public.my_org_ids()));
