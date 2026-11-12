-- Prices of an item for one branch or one doctor (specs/003 data-model "item_prices").
-- Payer prices come in a later slice (payer_id is always null here). Written only through merge_row.

create table public.item_prices (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  item_id            uuid not null,
  branch_id          uuid,
  doctor_id          uuid,
  payer_id           uuid,
  price_minor        bigint not null check (price_minor >= 0 and price_minor < 1000000000000),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint item_prices_item_fk foreign key (item_id, org_id)
    references public.catalog_items (id, org_id),
  constraint item_prices_branch_fk foreign key (branch_id, org_id)
    references public.branches (id, org_id),
  constraint item_prices_one_scope check (num_nonnulls(branch_id, doctor_id) = 1),
  constraint item_prices_no_payer check (payer_id is null)
);

create unique index item_prices_scope_key on public.item_prices
  (org_id, item_id, branch_id, doctor_id, payer_id) nulls not distinct
  where deleted_at is null;

create index item_prices_item_idx on public.item_prices (org_id, item_id);

create trigger item_prices_stamp before insert or update on public.item_prices
  for each row execute function public.stamp_server_received_at();

alter table public.item_prices enable row level security;

create policy item_prices_select on public.item_prices
  for select to authenticated
  using (org_id in (select public.my_org_ids()));
