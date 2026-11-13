-- What happened in a visit (specs/005 data-model §4–5). Mergeable, written only through merge_row.
-- A visit's notes, diagnoses or tooth number can be corrected later without touching money.

create table public.visits (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  contact_id         uuid not null,
  branch_id          uuid not null,
  doctor_id          uuid not null,
  department_id      uuid,
  appointment_id     uuid,
  visited_at         timestamptz not null,
  notes              text check (char_length(notes) <= 1000),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint visits_id_org_key unique (id, org_id),
  constraint visits_contact_fk foreign key (contact_id, org_id) references public.contacts (id, org_id),
  constraint visits_branch_fk foreign key (branch_id, org_id) references public.branches (id, org_id),
  constraint visits_doctor_fk foreign key (doctor_id, org_id) references public.doctors (id, org_id),
  constraint visits_department_fk foreign key (department_id, org_id)
    references public.departments (id, org_id),
  constraint visits_appointment_fk foreign key (appointment_id, org_id)
    references public.appointments (id, org_id)
);

create unique index visits_appointment_key on public.visits (org_id, appointment_id)
  where appointment_id is not null and deleted_at is null;
create index visits_contact_idx on public.visits (org_id, contact_id, visited_at desc);
create index visits_doctor_idx on public.visits (org_id, doctor_id, visited_at desc);

create table public.visit_items (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  visit_id           uuid not null,
  item_id            uuid not null,
  kind               text not null check (kind in ('service', 'diagnosis')),
  qty                smallint not null default 1 check (qty between 1 and 99),
  site               text check (char_length(site) <= 40),
  notes              text check (char_length(notes) <= 200),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint visit_items_id_org_key unique (id, org_id),
  constraint visit_items_visit_fk foreign key (visit_id, org_id) references public.visits (id, org_id),
  constraint visit_items_item_fk foreign key (item_id, org_id) references public.catalog_items (id, org_id)
);

create index visit_items_visit_idx on public.visit_items (org_id, visit_id);

create trigger visits_stamp before insert or update on public.visits
  for each row execute function public.stamp_server_received_at();
create trigger visit_items_stamp before insert or update on public.visit_items
  for each row execute function public.stamp_server_received_at();

alter table public.visits enable row level security;
alter table public.visit_items enable row level security;

create policy visits_select on public.visits
  for select to authenticated using (org_id in (select public.my_org_ids()));
create policy visit_items_select on public.visit_items
  for select to authenticated using (org_id in (select public.my_org_ids()));
