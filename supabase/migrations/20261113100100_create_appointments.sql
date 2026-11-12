-- Appointments, booked or walk-in (specs/004 data-model §3). Times are the clinic's wall clock:
-- `date` is the clinic day and starts/ends are HH:MM in 5-minute steps (an end before the start
-- means after midnight). Written only through merge_row.

-- A same-clinic foreign key needs (id, org_id) to be unique on the patient table; id already is.
alter table public.contacts add constraint contacts_id_org_key unique (id, org_id);

create table public.appointments (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  branch_id          uuid not null,
  doctor_id          uuid not null,
  contact_id         uuid not null,
  item_id            uuid,
  kind               text not null check (kind in ('new', 'follow_up', 'walk_in', 'urgent')),
  source             text not null default 'desk'
                       check (source in ('desk', 'phone', 'landing_page', 'whatsapp')),
  date               date not null,
  starts             text check (starts ~ '^([01][0-9]|2[0-3]):[0-5][05]$'),
  ends               text check (ends ~ '^([01][0-9]|2[0-3]):[0-5][05]$'),
  status             text not null check (status in
                       ('booked', 'confirmed', 'arrived', 'in_room', 'done', 'no_show', 'cancelled')),
  cancel_reason_code text,
  cancel_reason_text text check (char_length(cancel_reason_text) <= 200),
  confirm_state      text not null default 'none' check (confirm_state in ('none', 'confirmed', 'no_answer')),
  confirm_at         timestamptz,
  confirm_by         uuid references public.members (id),
  notes              text check (char_length(notes) <= 500),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint appointments_id_org_key unique (id, org_id),
  constraint appointments_branch_fk foreign key (branch_id, org_id)
    references public.branches (id, org_id),
  constraint appointments_doctor_fk foreign key (doctor_id, org_id)
    references public.doctors (id, org_id),
  constraint appointments_contact_fk foreign key (contact_id, org_id)
    references public.contacts (id, org_id),
  constraint appointments_item_fk foreign key (item_id, org_id)
    references public.catalog_items (id, org_id),
  constraint appointments_times check (
    (kind = 'walk_in' and starts is null and ends is null)
    or (kind <> 'walk_in' and starts is not null and ends is not null))
);

create index appointments_branch_date_idx on public.appointments (org_id, branch_id, date);
create index appointments_doctor_date_idx on public.appointments (org_id, doctor_id, date);
create index appointments_contact_date_idx on public.appointments (org_id, contact_id, date);

create trigger appointments_stamp before insert or update on public.appointments
  for each row execute function public.stamp_server_received_at();

alter table public.appointments enable row level security;

create policy appointments_select on public.appointments
  for select to authenticated
  using (org_id in (select public.my_org_ids()));
