-- Cash days, closings and transfers (specs/006 data-model §3–§5, research R2). Insert-only and written
-- only through record_money. A day is open while it has no closing row; a transfer is reversed by a
-- later row that points to it.

create table public.cash_days (
  id                         uuid primary key,
  org_id                     uuid not null references public.organizations (id),
  branch_id                  uuid not null,
  cash_account_id            uuid not null,
  device_id                  uuid not null references public.devices (id),
  business_date              date not null,
  opening_minor              bigint not null check (opening_minor >= 0),
  previous_closing_minor     bigint,
  opening_difference_reason  text check (char_length(opening_difference_reason) <= 200),
  count_details              jsonb not null default '{}'::jsonb,
  opened_by                  uuid not null references public.members (id),
  opened_at                  timestamptz not null,
  auto_opened                boolean not null default false,
  created_at                 timestamptz not null default now(),
  updated_at                 timestamptz not null default now(),
  created_by                 uuid references public.members (id),
  updated_by                 uuid references public.members (id),
  server_received_at         timestamptz not null default now(),
  constraint cash_days_id_org_key unique (id, org_id),
  constraint cash_days_device_date_key unique (device_id, business_date),
  constraint cash_days_branch_fk foreign key (branch_id, org_id) references public.branches (id, org_id),
  constraint cash_days_account_fk foreign key (cash_account_id, org_id)
    references public.cash_accounts (id, org_id)
);

create index cash_days_org_idx on public.cash_days (org_id, business_date);

create table public.cash_day_closings (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  cash_day_id        uuid not null,
  counted_minor      bigint not null check (counted_minor >= 0),
  expected_minor     bigint not null,
  difference_minor   bigint not null,
  difference_reason  text check (char_length(difference_reason) <= 200),
  method_totals      jsonb not null default '[]'::jsonb,
  count_details      jsonb not null default '{}'::jsonb,
  closed_by          uuid not null references public.members (id),
  closed_at          timestamptz not null,
  closed_elsewhere   boolean not null default false,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  server_received_at timestamptz not null default now(),
  constraint cash_day_closings_id_org_key unique (id, org_id),
  constraint cash_day_closings_day_key unique (cash_day_id),
  constraint cash_day_closings_day_fk foreign key (cash_day_id, org_id)
    references public.cash_days (id, org_id),
  constraint cash_day_closings_difference check (difference_minor = counted_minor - expected_minor),
  constraint cash_day_closings_reason check (difference_minor = 0 or difference_reason is not null)
);

create table public.cash_transfers (
  id                   uuid primary key,
  org_id               uuid not null references public.organizations (id),
  cash_day_id          uuid not null,
  from_account_id      uuid not null,
  to_account_id        uuid not null,
  amount_minor         bigint not null check (amount_minor <> 0),
  note                 text check (char_length(note) <= 200),
  reverses_transfer_id uuid,
  reason               text check (char_length(reason) <= 200),
  moved_by             uuid not null references public.members (id),
  moved_at             timestamptz not null,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now(),
  created_by           uuid references public.members (id),
  updated_by           uuid references public.members (id),
  device_id            uuid references public.devices (id),
  server_received_at   timestamptz not null default now(),
  constraint cash_transfers_id_org_key unique (id, org_id),
  constraint cash_transfers_day_fk foreign key (cash_day_id, org_id)
    references public.cash_days (id, org_id),
  constraint cash_transfers_from_fk foreign key (from_account_id, org_id)
    references public.cash_accounts (id, org_id),
  constraint cash_transfers_to_fk foreign key (to_account_id, org_id)
    references public.cash_accounts (id, org_id),
  constraint cash_transfers_reverses_fk foreign key (reverses_transfer_id, org_id)
    references public.cash_transfers (id, org_id),
  constraint cash_transfers_shape check (
    (amount_minor > 0 and reverses_transfer_id is null)
    or (amount_minor < 0 and reverses_transfer_id is not null and reason is not null))
);

create index cash_transfers_day_idx on public.cash_transfers (org_id, cash_day_id);

create trigger cash_days_stamp before insert or update on public.cash_days
  for each row execute function public.stamp_server_received_at();
create trigger cash_day_closings_stamp before insert or update on public.cash_day_closings
  for each row execute function public.stamp_server_received_at();
create trigger cash_transfers_stamp before insert or update on public.cash_transfers
  for each row execute function public.stamp_server_received_at();

create trigger cash_days_insert_only before update or delete on public.cash_days
  for each row execute function public.forbid_change();
create trigger cash_day_closings_insert_only before update or delete on public.cash_day_closings
  for each row execute function public.forbid_change();
create trigger cash_transfers_insert_only before update or delete on public.cash_transfers
  for each row execute function public.forbid_change();

alter table public.cash_days enable row level security;
alter table public.cash_day_closings enable row level security;
alter table public.cash_transfers enable row level security;

create policy cash_days_select on public.cash_days
  for select to authenticated using (org_id in (select public.my_org_ids()));
create policy cash_day_closings_select on public.cash_day_closings
  for select to authenticated using (org_id in (select public.my_org_ids()));
create policy cash_transfers_select on public.cash_transfers
  for select to authenticated using (org_id in (select public.my_org_ids()));
