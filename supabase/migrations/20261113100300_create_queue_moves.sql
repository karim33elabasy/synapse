-- Every change of a queue place, with who, when and why (specs/004 data-model §5). Insert-only:
-- nothing is updated or deleted. Insert needs queue.manage, and the author writes their own row.

create table public.queue_moves (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  ticket_id          uuid not null,
  appointment_id     uuid not null,
  action             text not null check (action in
                       ('move', 'urgent', 'not_urgent', 'called_later', 'undo_arrival')),
  from_key           double precision,
  to_key             double precision,
  reason_code        text,
  reason_text        text check (char_length(reason_text) <= 200),
  moved_by           uuid not null references public.members (id),
  at                 timestamptz not null,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  server_received_at timestamptz not null default now(),
  constraint queue_moves_ticket_fk foreign key (ticket_id, org_id)
    references public.queue_tickets (id, org_id),
  constraint queue_moves_appointment_fk foreign key (appointment_id, org_id)
    references public.appointments (id, org_id),
  constraint queue_moves_reason check (action in ('called_later', 'not_urgent') or reason_code is not null)
);

create index queue_moves_ticket_idx on public.queue_moves (org_id, ticket_id, at desc);

create trigger queue_moves_stamp before insert or update on public.queue_moves
  for each row execute function public.stamp_server_received_at();

create trigger queue_moves_insert_only before update or delete on public.queue_moves
  for each row execute function public.forbid_change();

alter table public.queue_moves enable row level security;

create policy queue_moves_select on public.queue_moves
  for select to authenticated
  using (org_id in (select public.my_org_ids()));

create policy queue_moves_insert on public.queue_moves
  for insert to authenticated
  with check (
    org_id in (select public.my_org_ids())
    and moved_by = public.my_member_id(org_id)
    and public.has_permission(org_id, 'queue.manage')
  );
