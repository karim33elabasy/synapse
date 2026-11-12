-- One working period of a doctor: a weekday, a start and an end in one branch (specs/003
-- data-model "doctor_periods"). Times are 'HH:MM' on five-minute steps; an end at or before the
-- start means the period ends the next day.

create table public.doctor_periods (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  schedule_id        uuid not null,
  doctor_id          uuid not null,
  branch_id          uuid not null,
  weekday            smallint not null check (weekday between 1 and 7),
  starts             text not null check (starts ~ '^([01][0-9]|2[0-3]):[0-5][05]$'),
  ends               text not null check (ends ~ '^([01][0-9]|2[0-3]):[0-5][05]$'),
  room               text check (char_length(room) <= 20),
  label              text check (char_length(label) <= 20),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint doctor_periods_id_org_key unique (id, org_id),
  constraint doctor_periods_schedule_fk foreign key (schedule_id, org_id)
    references public.doctor_schedules (id, org_id),
  constraint doctor_periods_doctor_fk foreign key (doctor_id, org_id)
    references public.doctors (id, org_id),
  constraint doctor_periods_branch_fk foreign key (branch_id, org_id)
    references public.branches (id, org_id)
);

create index doctor_periods_doctor_idx on public.doctor_periods (org_id, doctor_id);

create trigger doctor_periods_stamp before insert or update on public.doctor_periods
  for each row execute function public.stamp_server_received_at();

alter table public.doctor_periods enable row level security;

create policy doctor_periods_select on public.doctor_periods
  for select to authenticated
  using (org_id in (select public.my_org_ids()));
