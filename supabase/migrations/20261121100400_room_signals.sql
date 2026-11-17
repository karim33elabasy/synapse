-- Slice 010 / T021: room_signals (DM 6). One row per (branch, doctor, date): the "Ready / Next in" signal.
-- Written through merge_row; the id is computed by the app (_uuid_v5 of org||branch||doctor||date).
create table public.room_signals (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  branch_id          uuid not null,
  doctor_id          uuid not null,
  date               date not null,
  ready_at           timestamptz,
  ready_by           uuid references public.members (id),
  cleared_at         timestamptz,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint room_signals_id_org_key unique (id, org_id),
  constraint room_signals_branch_fk foreign key (branch_id, org_id) references public.branches (id, org_id),
  constraint room_signals_doctor_fk foreign key (doctor_id, org_id) references public.doctors (id, org_id)
);

create unique index room_signals_live_key
  on public.room_signals (org_id, branch_id, doctor_id, date) where deleted_at is null;
create index room_signals_branch_date_idx on public.room_signals (org_id, branch_id, date);
create index room_signals_branch_fk_idx on public.room_signals (branch_id, org_id);
create index room_signals_doctor_fk_idx on public.room_signals (doctor_id, org_id);
create index room_signals_ready_by_idx on public.room_signals (ready_by);
create index room_signals_created_by_idx on public.room_signals (created_by);
create index room_signals_updated_by_idx on public.room_signals (updated_by);
create index room_signals_device_idx on public.room_signals (device_id);

create trigger room_signals_stamp before insert or update on public.room_signals
  for each row execute function public.stamp_server_received_at();

alter table public.room_signals enable row level security;
create policy room_signals_select on public.room_signals
  for select to authenticated
  using (org_id in (select public.my_org_ids()));

alter publication powersync add table public.room_signals;
