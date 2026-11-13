-- Invoices, their lines and voids (specs/005 data-model §6–8). Insert-only: nothing is updated or
-- deleted, and there is no insert policy: rows arrive only through record_money (research R1, R2).
-- An invoice's status is derived from its payments and its void row, never stored.

create table public.invoices (
  id                          uuid primary key,
  org_id                      uuid not null references public.organizations (id),
  number                      text not null check (number ~ '^[A-Z0-9]{1,6}-[A-Z]{1,2}-I[0-9]{6,}$'),
  contact_id                  uuid not null,
  branch_id                   uuid not null,
  doctor_id                   uuid,
  visit_id                    uuid,
  appointment_id              uuid,
  replaces_invoice_id         uuid,
  currency                    text not null check (currency ~ '^[A-Z]{3}$'),
  subtotal_minor              bigint not null check (subtotal_minor >= 0),
  line_discount_minor         bigint not null default 0 check (line_discount_minor >= 0),
  invoice_discount_minor      bigint not null default 0 check (invoice_discount_minor >= 0),
  invoice_discount_reason_code text,
  invoice_discount_reason_text text check (char_length(invoice_discount_reason_text) <= 200),
  total_minor                 bigint not null check (total_minor >= 0),
  payer_share_minor           bigint not null default 0 check (payer_share_minor >= 0),
  line_count                  smallint not null check (line_count between 1 and 60),
  issued_at                   timestamptz not null,
  issued_by                   uuid not null references public.members (id),
  created_at                  timestamptz not null default now(),
  updated_at                  timestamptz not null default now(),
  created_by                  uuid references public.members (id),
  updated_by                  uuid references public.members (id),
  device_id                   uuid references public.devices (id),
  server_received_at          timestamptz not null default now(),
  constraint invoices_id_org_key unique (id, org_id),
  constraint invoices_number_key unique (org_id, number),
  constraint invoices_totals check (
    total_minor = subtotal_minor - line_discount_minor - invoice_discount_minor),
  constraint invoices_discount_reason check (
    invoice_discount_minor = 0 or invoice_discount_reason_code is not null),
  constraint invoices_contact_fk foreign key (contact_id, org_id) references public.contacts (id, org_id),
  constraint invoices_branch_fk foreign key (branch_id, org_id) references public.branches (id, org_id),
  constraint invoices_doctor_fk foreign key (doctor_id, org_id) references public.doctors (id, org_id),
  constraint invoices_visit_fk foreign key (visit_id, org_id) references public.visits (id, org_id),
  constraint invoices_appointment_fk foreign key (appointment_id, org_id)
    references public.appointments (id, org_id),
  constraint invoices_replaces_fk foreign key (replaces_invoice_id, org_id)
    references public.invoices (id, org_id)
);

create index invoices_contact_idx on public.invoices (org_id, contact_id, issued_at);
create index invoices_appointment_idx on public.invoices (org_id, appointment_id);
create index invoices_received_idx on public.invoices (org_id, server_received_at);

create table public.invoice_lines (
  id                           uuid primary key,
  org_id                       uuid not null references public.organizations (id),
  invoice_id                   uuid not null,
  item_id                      uuid,
  description                  text not null check (char_length(description) between 1 and 120),
  qty                          smallint not null check (qty between 1 and 99),
  site                         text check (char_length(site) <= 40),
  list_price_minor             bigint check (list_price_minor >= 0),
  unit_price_minor             bigint not null check (unit_price_minor >= 0),
  price_source                 text not null check (price_source in ('rule', 'typed', 'edited')),
  discount_minor               bigint not null default 0,
  discount_reason_code         text,
  discount_reason_text         text check (char_length(discount_reason_text) <= 200),
  invoice_discount_share_minor bigint not null default 0 check (invoice_discount_share_minor >= 0),
  total_minor                  bigint not null,
  doctor_id                    uuid,
  external_cost_minor          bigint not null default 0 check (external_cost_minor >= 0),
  sort                         smallint not null,
  created_at                   timestamptz not null default now(),
  updated_at                   timestamptz not null default now(),
  created_by                   uuid references public.members (id),
  updated_by                   uuid references public.members (id),
  device_id                    uuid references public.devices (id),
  server_received_at           timestamptz not null default now(),
  constraint invoice_lines_id_org_key unique (id, org_id),
  constraint invoice_lines_discount check (discount_minor between 0 and qty * unit_price_minor),
  constraint invoice_lines_discount_reason check (discount_minor = 0 or discount_reason_code is not null),
  constraint invoice_lines_total check (
    total_minor >= 0
    and total_minor = qty * unit_price_minor - discount_minor - invoice_discount_share_minor),
  constraint invoice_lines_invoice_fk foreign key (invoice_id, org_id)
    references public.invoices (id, org_id),
  constraint invoice_lines_item_fk foreign key (item_id, org_id)
    references public.catalog_items (id, org_id),
  constraint invoice_lines_doctor_fk foreign key (doctor_id, org_id)
    references public.doctors (id, org_id)
);

create index invoice_lines_invoice_idx on public.invoice_lines (org_id, invoice_id);

create table public.invoice_voids (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  invoice_id         uuid not null,
  reason_code        text not null,
  reason_text        text check (char_length(reason_text) <= 200),
  voided_by          uuid not null references public.members (id),
  voided_at          timestamptz not null,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  server_received_at timestamptz not null default now(),
  constraint invoice_voids_id_org_key unique (id, org_id),
  constraint invoice_voids_invoice_key unique (invoice_id),
  constraint invoice_voids_invoice_fk foreign key (invoice_id, org_id)
    references public.invoices (id, org_id)
);

do $$
declare
  t text;
begin
  foreach t in array array['invoices', 'invoice_lines', 'invoice_voids'] loop
    execute format('create trigger %I before insert or update on public.%I '
                   'for each row execute function public.stamp_server_received_at()', t || '_stamp', t);
    execute format('create trigger %I before update or delete on public.%I '
                   'for each row execute function public.forbid_change()', t || '_insert_only', t);
    execute format('alter table public.%I enable row level security', t);
    execute format('create policy %I on public.%I for select to authenticated '
                   'using (org_id in (select public.my_org_ids()))', t || '_select', t);
  end loop;
end;
$$;
