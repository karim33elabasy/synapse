-- Slice 010 / T022: booking_conflicts (DM 7). Written only by detect_booking_conflicts() and the cron job.
create table public.booking_conflicts (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  kind               text not null check (kind in ('time_clash', 'same_number', 'over_limit', 'patient_twice', 'period_gone')),
  branch_id          uuid not null,
  doctor_id          uuid not null,
  date               date not null,
  period_id          uuid,
  appointment_ids    uuid[] not null check (cardinality(appointment_ids) >= 1),
  detail             jsonb not null default '{}'::jsonb,
  status             text not null default 'open' check (status in ('open', 'closed')),
  opened_at          timestamptz not null default now(),
  closed_at          timestamptz,
  closed_reason      text check (closed_reason in ('resolved', 'day_passed')),
  resolved_by        uuid references public.members (id),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint booking_conflicts_id_org_key unique (id, org_id),
  constraint booking_conflicts_branch_fk foreign key (branch_id, org_id) references public.branches (id, org_id),
  constraint booking_conflicts_doctor_fk foreign key (doctor_id, org_id) references public.doctors (id, org_id),
  constraint booking_conflicts_period_fk foreign key (period_id, org_id) references public.doctor_periods (id, org_id)
);

create index booking_conflicts_branch_status_idx on public.booking_conflicts (org_id, branch_id, status, date);
create index booking_conflicts_doctor_date_idx on public.booking_conflicts (org_id, doctor_id, date);
create index booking_conflicts_branch_fk_idx on public.booking_conflicts (branch_id, org_id);
create index booking_conflicts_doctor_fk_idx on public.booking_conflicts (doctor_id, org_id);
create index booking_conflicts_period_fk_idx on public.booking_conflicts (period_id, org_id) where period_id is not null;
create index booking_conflicts_resolved_by_idx on public.booking_conflicts (resolved_by);
create index booking_conflicts_created_by_idx on public.booking_conflicts (created_by);
create index booking_conflicts_updated_by_idx on public.booking_conflicts (updated_by);
create index booking_conflicts_device_idx on public.booking_conflicts (device_id);

create trigger booking_conflicts_stamp before insert or update on public.booking_conflicts
  for each row execute function public.stamp_server_received_at();

alter table public.booking_conflicts enable row level security;
create policy booking_conflicts_select on public.booking_conflicts
  for select to authenticated
  using (org_id in (select public.my_org_ids()));

alter publication powersync add table public.booking_conflicts;
