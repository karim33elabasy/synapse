-- A patient's place in one doctor's queue on one day (specs/004 data-model §4, research R3).
-- due_key, urgent, booked_on_time and pinned decide the order; they merge field by field, so two
-- PCs that worked offline end with the same order. Written only through merge_row.

create table public.queue_tickets (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  appointment_id     uuid not null,
  branch_id          uuid not null,
  doctor_id          uuid not null,
  contact_id         uuid not null,
  date               date not null,
  ticket_no          text not null check (ticket_no ~ '^[A-Z]{1,2}-[0-9]+$'),
  due_key            double precision not null,
  urgent             boolean not null default false,
  booked_on_time     boolean not null default false,
  pinned             boolean not null default false,
  status             text not null check (status in
                       ('waiting', 'called', 'in_room', 'done', 'left', 'undone')),
  arrived_at         timestamptz,
  called_at          timestamptz,
  in_room_at         timestamptz,
  done_at            timestamptz,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint queue_tickets_id_org_key unique (id, org_id),
  constraint queue_tickets_appointment_fk foreign key (appointment_id, org_id)
    references public.appointments (id, org_id),
  constraint queue_tickets_branch_fk foreign key (branch_id, org_id)
    references public.branches (id, org_id),
  constraint queue_tickets_doctor_fk foreign key (doctor_id, org_id)
    references public.doctors (id, org_id),
  constraint queue_tickets_contact_fk foreign key (contact_id, org_id)
    references public.contacts (id, org_id)
);

-- One live ticket per appointment, and a ticket number is never given twice on a branch and day.
create unique index queue_tickets_appointment_live_key
  on public.queue_tickets (org_id, appointment_id) where deleted_at is null;
create unique index queue_tickets_number_live_key
  on public.queue_tickets (org_id, branch_id, date, ticket_no) where deleted_at is null;
create index queue_tickets_branch_date_idx on public.queue_tickets (org_id, branch_id, date);

create trigger queue_tickets_stamp before insert or update on public.queue_tickets
  for each row execute function public.stamp_server_received_at();

alter table public.queue_tickets enable row level security;

create policy queue_tickets_select on public.queue_tickets
  for select to authenticated
  using (org_id in (select public.my_org_ids()));
