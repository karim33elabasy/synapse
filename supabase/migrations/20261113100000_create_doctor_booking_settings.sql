-- How each doctor takes patients (specs/004 data-model §2). One row per doctor; its id is derived,
-- so two PCs that set it make the same row. A doctor without a row uses the clinic defaults kept in
-- organizations.settings. Written only through merge_row.

create table public.doctor_booking_settings (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  doctor_id          uuid not null,
  mode               text not null check (mode in ('fixed_time', 'walk_in', 'mixed')),
  queue_rule         text not null default 'first_due'
                       check (queue_rule in ('first_due', 'booked_when_due', 'booked_always')),
  default_minutes    smallint not null default 30
                       check (default_minutes between 5 and 480 and default_minutes % 5 = 0),
  max_per_period     smallint check (max_per_period is null or max_per_period between 1 and 500),
  allow_over         boolean not null default false,
  late_after_min     smallint not null default 15 check (late_after_min between 0 and 240),
  follow_up_days     smallint not null default 14 check (follow_up_days between 0 and 365),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint doctor_booking_settings_id_org_key unique (id, org_id),
  constraint doctor_booking_settings_doctor_fk foreign key (doctor_id, org_id)
    references public.doctors (id, org_id)
);

create unique index doctor_booking_settings_live_key
  on public.doctor_booking_settings (org_id, doctor_id) where deleted_at is null;

create trigger doctor_booking_settings_stamp before insert or update on public.doctor_booking_settings
  for each row execute function public.stamp_server_received_at();

alter table public.doctor_booking_settings enable row level security;

create policy doctor_booking_settings_select on public.doctor_booking_settings
  for select to authenticated
  using (org_id in (select public.my_org_ids()));
