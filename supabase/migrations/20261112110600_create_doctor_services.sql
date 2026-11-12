-- Services a doctor offers beyond or instead of the specialty (specs/003 data-model "doctor_services").
-- rule 'include' adds a service, 'exclude' removes one. Soft delete removes the exception.

create table public.doctor_services (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  doctor_id          uuid not null,
  item_id            uuid not null,
  rule               text not null check (rule in ('include', 'exclude')),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint doctor_services_id_org_key unique (id, org_id),
  constraint doctor_services_doctor_fk foreign key (doctor_id, org_id)
    references public.doctors (id, org_id),
  constraint doctor_services_item_fk foreign key (item_id, org_id)
    references public.catalog_items (id, org_id)
);

create unique index doctor_services_live_key on public.doctor_services (org_id, doctor_id, item_id)
  where deleted_at is null;

create trigger doctor_services_stamp before insert or update on public.doctor_services
  for each row execute function public.stamp_server_received_at();

alter table public.doctor_services enable row level security;

create policy doctor_services_select on public.doctor_services
  for select to authenticated
  using (org_id in (select public.my_org_ids()));
