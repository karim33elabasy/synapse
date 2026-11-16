-- Approvals (specs/007 data-model §4): a request for a manager's yes, kept as a row so it syncs and shows
-- in the audit viewer. Mergeable; the status machine is enforced in merge_row (later migration).

create table public.approvals (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  branch_id          uuid not null,
  kind               text not null check (kind in ('discount', 'refund', 'void', 'late_change')),
  entity             text not null,
  entity_id          uuid not null,
  requested_by       uuid not null references public.members (id),
  amount_minor       bigint check (amount_minor is null or amount_minor >= 0),
  pct                numeric(5,2) check (pct is null or (pct >= 0 and pct <= 100)),
  reason             text not null check (char_length(btrim(reason)) between 3 and 200),
  status             text not null default 'pending'
                       check (status in ('pending', 'approved', 'rejected', 'expired', 'no_longer_needed')),
  decided_by         uuid references public.members (id),
  decided_at         timestamptz,
  decided_device_id  text,
  reject_reason      text check (reject_reason is null or char_length(reject_reason) <= 200),
  expires_on         date not null,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint approvals_id_org_key unique (id, org_id),
  constraint approvals_branch_fk foreign key (branch_id, org_id) references public.branches (id, org_id),
  constraint approvals_not_self check (decided_by is null or decided_by <> requested_by),
  constraint approvals_decided_check check (
    (status in ('approved', 'rejected') and decided_by is not null and decided_at is not null)
    or status in ('pending', 'expired', 'no_longer_needed')),
  constraint approvals_amount_kind check (
    kind not in ('refund', 'void') or amount_minor is not null),
  constraint approvals_pct_kind check (kind <> 'discount' or pct is not null)
);

create index approvals_org_status_idx on public.approvals (org_id, status, expires_on);
create index approvals_entity_idx on public.approvals (org_id, entity, entity_id);

create trigger approvals_stamp before insert or update on public.approvals
  for each row execute function public.stamp_server_received_at();

alter table public.approvals enable row level security;

create policy approvals_select on public.approvals
  for select to authenticated
  using (org_id in (select public.my_org_ids()));

-- No delete policy: approvals are never deleted. Writes arrive through merge_row (security definer).

-- Money rows cite the approval that allowed them. A refund is a payments row, a void is an invoice_voids row.
-- One use per approval, per table.
alter table public.payments add column approval_id uuid references public.approvals (id);
alter table public.invoice_lines add column approval_id uuid references public.approvals (id);
alter table public.invoice_voids add column approval_id uuid references public.approvals (id);

create unique index payments_approval_key on public.payments (approval_id) where approval_id is not null;
create unique index invoice_lines_approval_key on public.invoice_lines (approval_id) where approval_id is not null;
create unique index invoice_voids_approval_key on public.invoice_voids (approval_id) where approval_id is not null;

alter publication powersync add table public.approvals;
