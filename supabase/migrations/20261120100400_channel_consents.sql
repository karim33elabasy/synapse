-- Slice 009 / T018: channel_consents + consent_changes (DM 5).
create table public.channel_consents (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  channel            text not null check (channel in ('whatsapp', 'sms', 'call', 'email')),
  address            text not null check (char_length(address) between 3 and 254),
  status             text not null default 'unknown' check (status in ('unknown', 'agreed', 'refused')),
  source             text not null check (source in ('desk', 'phone_call', 'paper_form', 'patient_request')),
  changed_at         timestamptz not null,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint channel_consents_id_org_key unique (id, org_id)
);

create unique index channel_consents_address_key on public.channel_consents (org_id, channel, address);
create index channel_consents_created_by_idx on public.channel_consents (created_by);
create index channel_consents_updated_by_idx on public.channel_consents (updated_by);
create index channel_consents_device_idx on public.channel_consents (device_id);

create trigger channel_consents_stamp before insert or update on public.channel_consents
  for each row execute function public.stamp_server_received_at();

alter table public.channel_consents enable row level security;
create policy channel_consents_select on public.channel_consents
  for select to authenticated
  using (org_id in (select public.my_org_ids()));

create table public.consent_changes (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  consent_id         uuid not null,
  contact_id         uuid not null,
  from_status        text not null check (from_status in ('unknown', 'agreed', 'refused')),
  to_status          text not null check (to_status in ('unknown', 'agreed', 'refused')),
  source             text not null check (source in ('desk', 'phone_call', 'paper_form', 'patient_request')),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint consent_changes_consent_fk foreign key (consent_id, org_id) references public.channel_consents (id, org_id),
  constraint consent_changes_contact_fk foreign key (contact_id, org_id) references public.contacts (id, org_id)
);

create index consent_changes_consent_idx on public.consent_changes (consent_id, org_id);
create index consent_changes_contact_idx on public.consent_changes (contact_id, org_id);
create index consent_changes_org_idx on public.consent_changes (org_id);
create index consent_changes_created_by_idx on public.consent_changes (created_by);
create index consent_changes_updated_by_idx on public.consent_changes (updated_by);
create index consent_changes_device_idx on public.consent_changes (device_id);

create trigger consent_changes_stamp before insert or update on public.consent_changes
  for each row execute function public.stamp_server_received_at();

alter table public.consent_changes enable row level security;
create policy consent_changes_select on public.consent_changes
  for select to authenticated
  using (org_id in (select public.my_org_ids()));
create policy consent_changes_insert on public.consent_changes
  for insert to authenticated
  with check (org_id in (select public.my_org_ids())
    and public.has_permission(org_id, 'patients.edit')
    and public._licence_can_write(org_id));
