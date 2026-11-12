-- Price history (insert-only, specs/003 data-model "price_changes"). Every price change is a row;
-- nothing is updated or deleted. Insert needs catalog.manage.

create table public.price_changes (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  item_id            uuid not null,
  scope              text not null check (scope in ('clinic', 'branch', 'doctor')),
  branch_id          uuid,
  doctor_id          uuid,
  old_minor          bigint check (old_minor is null or old_minor >= 0),
  new_minor          bigint check (new_minor is null or new_minor >= 0),
  currency           text not null,
  bulk_id            uuid,
  note               text check (char_length(note) <= 200),
  changed_at         timestamptz not null,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  server_received_at timestamptz not null default now(),
  constraint price_changes_item_fk foreign key (item_id, org_id)
    references public.catalog_items (id, org_id),
  constraint price_changes_branch_fk foreign key (branch_id, org_id)
    references public.branches (id, org_id)
);

create index price_changes_item_idx on public.price_changes (org_id, item_id, changed_at desc);

create trigger price_changes_stamp before insert or update on public.price_changes
  for each row execute function public.stamp_server_received_at();

create trigger price_changes_insert_only before update or delete on public.price_changes
  for each row execute function public.forbid_change();

alter table public.price_changes enable row level security;

create policy price_changes_select on public.price_changes
  for select to authenticated
  using (org_id in (select public.my_org_ids()));

-- The author writes their own history row, and only with catalog.manage.
create policy price_changes_insert on public.price_changes
  for insert to authenticated
  with check (
    org_id in (select public.my_org_ids())
    and updated_by = public.my_member_id(org_id)
    and public.has_permission(org_id, 'catalog.manage')
  );
