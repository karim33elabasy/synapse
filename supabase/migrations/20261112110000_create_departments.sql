-- Departments (specialties) of a clinic: written only through merge_row (specs/003 data-model).
-- field_times is the server's record of when each column was last set; it never reaches a PC.

create table public.departments (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  name               text not null check (char_length(name) between 2 and 60),
  name_i18n          jsonb not null default '{}'::jsonb check (jsonb_typeof(name_i18n) = 'object'),
  color_index        smallint not null default 0 check (color_index between 0 and 7),
  preset_key         text,
  is_active          boolean not null default true,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint departments_id_org_key unique (id, org_id)
);

create unique index departments_preset_key_idx on public.departments (org_id, preset_key)
  where preset_key is not null and deleted_at is null;

create index departments_org_idx on public.departments (org_id);

create trigger departments_stamp before insert or update on public.departments
  for each row execute function public.stamp_server_received_at();

alter table public.departments enable row level security;

create policy departments_select on public.departments
  for select to authenticated
  using (org_id in (select public.my_org_ids()));
