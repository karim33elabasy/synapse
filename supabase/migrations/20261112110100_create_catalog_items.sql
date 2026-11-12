-- Catalog items (services now; diagnoses, courses and products in later slices).
-- Written only through merge_row. default_price_minor null = needs a price.

create table public.catalog_items (
  id                  uuid primary key,
  org_id              uuid not null references public.organizations (id),
  department_id       uuid not null,
  kind                text not null default 'service'
                        check (kind in ('service', 'diagnosis', 'course', 'product')),
  service_type        text check (service_type in ('consultation', 'follow_up', 'procedure', 'session', 'other')),
  name                text not null check (char_length(name) between 2 and 80),
  name_i18n           jsonb not null default '{}'::jsonb check (jsonb_typeof(name_i18n) = 'object'),
  code                text check (char_length(code) <= 12),
  duration_min        smallint check (duration_min between 5 and 480 and duration_min % 5 = 0),
  default_price_minor bigint check (default_price_minor >= 0 and default_price_minor < 1000000000000),
  preset_key          text,
  search_text         text not null default '',
  is_active           boolean not null default true,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  created_by          uuid references public.members (id),
  updated_by          uuid references public.members (id),
  device_id           uuid references public.devices (id),
  deleted_at          timestamptz,
  server_received_at  timestamptz not null default now(),
  field_times         jsonb not null default '{}'::jsonb,
  constraint catalog_items_id_org_key unique (id, org_id),
  constraint catalog_items_department_fk foreign key (department_id, org_id)
    references public.departments (id, org_id),
  constraint catalog_items_service_fields check (
    kind <> 'service' or (service_type is not null and duration_min is not null))
);

create index catalog_items_department_idx on public.catalog_items (org_id, department_id);
create index catalog_items_active_idx on public.catalog_items (org_id, is_active);
create unique index catalog_items_preset_key_idx on public.catalog_items (org_id, preset_key)
  where preset_key is not null and deleted_at is null;

create trigger catalog_items_stamp before insert or update on public.catalog_items
  for each row execute function public.stamp_server_received_at();

alter table public.catalog_items enable row level security;

create policy catalog_items_select on public.catalog_items
  for select to authenticated
  using (org_id in (select public.my_org_ids()));
