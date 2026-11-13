-- Payments, deposits, refunds and credit use (specs/005 data-model §9, research R8). Insert-only and
-- written only through record_money. A refund is a negative row that points at the payment it reverses.

create table public.payments (
  id                  uuid primary key,
  org_id              uuid not null references public.organizations (id),
  receipt_no          text not null check (receipt_no ~ '^[A-Z0-9]{1,6}-[A-Z]{1,2}-R[0-9]{6,}$'),
  group_id            uuid not null,
  kind                text not null check (kind in
                        ('payment', 'deposit', 'refund', 'credit_use', 'opening_balance')),
  contact_id          uuid not null,
  branch_id           uuid not null,
  invoice_id          uuid,
  payment_method_id   uuid,
  reverses_payment_id uuid,
  amount_minor        bigint not null check (amount_minor <> 0),
  currency            text not null check (currency ~ '^[A-Z]{3}$'),
  reference           text check (char_length(reference) <= 60),
  reason_code         text,
  reason_text         text check (char_length(reason_text) <= 200),
  received_by         uuid not null references public.members (id),
  paid_at             timestamptz not null,
  cash_day_id         uuid,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  created_by          uuid references public.members (id),
  updated_by          uuid references public.members (id),
  device_id           uuid references public.devices (id),
  server_received_at  timestamptz not null default now(),
  constraint payments_id_org_key unique (id, org_id),
  constraint payments_kind_rules check (
    (kind = 'payment' and amount_minor > 0 and invoice_id is not null and payment_method_id is not null)
    or (kind = 'deposit' and amount_minor > 0 and invoice_id is null and payment_method_id is not null)
    or (kind = 'refund' and amount_minor < 0 and reverses_payment_id is not null and reason_code is not null)
    or (kind = 'credit_use' and payment_method_id is null)
    or (kind = 'opening_balance')),
  constraint payments_contact_fk foreign key (contact_id, org_id) references public.contacts (id, org_id),
  constraint payments_branch_fk foreign key (branch_id, org_id) references public.branches (id, org_id),
  constraint payments_invoice_fk foreign key (invoice_id, org_id) references public.invoices (id, org_id),
  constraint payments_method_fk foreign key (payment_method_id, org_id)
    references public.payment_methods (id, org_id),
  constraint payments_reverses_fk foreign key (reverses_payment_id, org_id)
    references public.payments (id, org_id)
);

create index payments_contact_idx on public.payments (org_id, contact_id, paid_at);
create index payments_invoice_idx on public.payments (org_id, invoice_id);
create index payments_receipt_idx on public.payments (org_id, receipt_no);
create index payments_reverses_idx on public.payments (org_id, reverses_payment_id);
create index payments_received_idx on public.payments (org_id, server_received_at);

create trigger payments_stamp before insert or update on public.payments
  for each row execute function public.stamp_server_received_at();
create trigger payments_insert_only before update or delete on public.payments
  for each row execute function public.forbid_change();

alter table public.payments enable row level security;

create policy payments_select on public.payments
  for select to authenticated
  using (org_id in (select public.my_org_ids()));
