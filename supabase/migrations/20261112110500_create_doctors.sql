-- Doctors of the clinic (specs/003 data-model "doctors"). Written only through merge_row.
-- branch_ids null = works in every branch of the clinic.

create table public.doctors (
  id                      uuid primary key,
  org_id                  uuid not null references public.organizations (id),
  name                    text not null check (char_length(name) between 2 and 80),
  title                   text check (char_length(title) <= 20),
  department_id           uuid not null,
  phone_e164              text check (phone_e164 is null or phone_e164 ~ '^\+[1-9][0-9]{7,14}$'),
  notes                   text check (char_length(notes) <= 1000),
  branch_ids              jsonb check (branch_ids is null or jsonb_typeof(branch_ids) = 'array'),
  offers_all_of_specialty boolean not null default true,
  is_active               boolean not null default true,
  search_text             text not null default '',
  created_at              timestamptz not null default now(),
  updated_at              timestamptz not null default now(),
  created_by              uuid references public.members (id),
  updated_by              uuid references public.members (id),
  device_id               uuid references public.devices (id),
  deleted_at              timestamptz,
  server_received_at      timestamptz not null default now(),
  field_times             jsonb not null default '{}'::jsonb,
  constraint doctors_id_org_key unique (id, org_id),
  constraint doctors_department_fk foreign key (department_id, org_id)
    references public.departments (id, org_id)
);

create index doctors_org_idx on public.doctors (org_id);
create index doctors_department_idx on public.doctors (org_id, department_id);

create trigger doctors_stamp before insert or update on public.doctors
  for each row execute function public.stamp_server_received_at();

alter table public.doctors enable row level security;

create policy doctors_select on public.doctors
  for select to authenticated
  using (org_id in (select public.my_org_ids()));

-- A doctor's own price (item_prices with doctor_id) needs the doctor to exist.
alter table public.item_prices add constraint item_prices_doctor_fk
  foreign key (doctor_id, org_id) references public.doctors (id, org_id);
