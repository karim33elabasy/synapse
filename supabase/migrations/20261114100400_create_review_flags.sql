-- "To review" (specs/005 data-model §10, research R9): money rows the server kept although they broke
-- a rule. Made only by record_money, decided only through decide_review_flag.

create table public.review_flags (
  id               uuid primary key default gen_random_uuid(),
  org_id           uuid not null references public.organizations (id),
  entity           text not null check (entity in ('invoices', 'invoice_voids', 'payments')),
  entity_id        uuid not null,
  rule             text not null check (rule in
                     ('over_discount_limit', 'no_permission', 'member_disabled', 'over_refund',
                      'void_with_payments', 'licence_expired', 'totals_mismatch')),
  details          jsonb not null default '{}'::jsonb,
  status           text not null default 'open' check (status in ('open', 'accepted', 'reversed')),
  decided_by       uuid references public.members (id),
  decided_at       timestamptz,
  reason           text check (char_length(reason) <= 200),
  reversing_entity text check (reversing_entity in ('invoice_voids', 'payments')),
  reversing_id     uuid,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  constraint review_flags_once unique (entity, entity_id, rule)
);

create index review_flags_org_idx on public.review_flags (org_id, status);

alter table public.review_flags enable row level security;

create policy review_flags_select on public.review_flags
  for select to authenticated
  using (org_id in (select public.my_org_ids()));
