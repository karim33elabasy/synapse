-- Slice 009 / T019: contact_merges (DM 6). Written only by merge_contacts (security definer).
create table public.contact_merges (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  survivor_id        uuid not null,
  merged_id          uuid not null,
  choices            jsonb not null default '{}'::jsonb check (jsonb_typeof(choices) = 'object'),
  reason             text not null default '' check (char_length(reason) between 0 and 200),
  merged_at          timestamptz not null default now(),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint contact_merges_survivor_fk foreign key (survivor_id, org_id) references public.contacts (id, org_id),
  constraint contact_merges_merged_fk foreign key (merged_id, org_id) references public.contacts (id, org_id),
  constraint contact_merges_distinct_check check (survivor_id <> merged_id)
);

create index contact_merges_survivor_idx on public.contact_merges (survivor_id, org_id);
create index contact_merges_merged_idx on public.contact_merges (merged_id, org_id);
create index contact_merges_org_idx on public.contact_merges (org_id);
create index contact_merges_created_by_idx on public.contact_merges (created_by);
create index contact_merges_updated_by_idx on public.contact_merges (updated_by);
create index contact_merges_device_idx on public.contact_merges (device_id);

create trigger contact_merges_stamp before insert or update on public.contact_merges
  for each row execute function public.stamp_server_received_at();

alter table public.contact_merges enable row level security;
create policy contact_merges_select on public.contact_merges
  for select to authenticated
  using (org_id in (select public.my_org_ids())
    and public.has_permission(org_id, 'patients.view'));
