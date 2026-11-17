-- Slice 009 / T016: payers, patient flags, contact flags (DM 3-4, SC 2).
-- Written only through merge_row (added in 20261120100900). Select by org.

create table public.payers (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  kind               text not null check (kind in ('insurance', 'company', 'syndicate', 'government')),
  name               text not null check (char_length(btrim(name)) between 1 and 80),
  name_i18n          jsonb not null default '{}'::jsonb check (jsonb_typeof(name_i18n) = 'object'),
  is_active          boolean not null default true,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint payers_id_org_key unique (id, org_id)
);

create unique index payers_name_key on public.payers (org_id, lower(btrim(name)))
  where deleted_at is null;
create index payers_created_by_idx on public.payers (created_by);
create index payers_updated_by_idx on public.payers (updated_by);
create index payers_device_idx on public.payers (device_id);

create trigger payers_stamp before insert or update on public.payers
  for each row execute function public.stamp_server_received_at();

alter table public.payers enable row level security;
create policy payers_select on public.payers
  for select to authenticated
  using (org_id in (select public.my_org_ids()));

alter table public.contacts
  add constraint contacts_payer_fk foreign key (payer_id, org_id) references public.payers (id, org_id);
create index contacts_payer_idx on public.contacts (payer_id) where payer_id is not null;

create table public.patient_flags (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  name               text not null check (char_length(btrim(name)) between 1 and 30),
  name_i18n          jsonb not null default '{}'::jsonb check (jsonb_typeof(name_i18n) = 'object'),
  color_index        smallint not null default 0 check (color_index between 0 and 7),
  sort               smallint not null default 0,
  is_active          boolean not null default true,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint patient_flags_id_org_key unique (id, org_id)
);

create unique index patient_flags_name_key on public.patient_flags (org_id, lower(btrim(name)))
  where deleted_at is null;
create index patient_flags_created_by_idx on public.patient_flags (created_by);
create index patient_flags_updated_by_idx on public.patient_flags (updated_by);
create index patient_flags_device_idx on public.patient_flags (device_id);

create trigger patient_flags_stamp before insert or update on public.patient_flags
  for each row execute function public.stamp_server_received_at();

alter table public.patient_flags enable row level security;
create policy patient_flags_select on public.patient_flags
  for select to authenticated
  using (org_id in (select public.my_org_ids()));

create table public.contact_flags (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  contact_id         uuid not null,
  flag_id            uuid not null,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  device_id          uuid references public.devices (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint contact_flags_contact_fk foreign key (contact_id, org_id) references public.contacts (id, org_id),
  constraint contact_flags_flag_fk foreign key (flag_id, org_id) references public.patient_flags (id, org_id)
);

create unique index contact_flags_pair_key on public.contact_flags (contact_id, flag_id);
create index contact_flags_org_idx on public.contact_flags (org_id);
create index contact_flags_flag_idx on public.contact_flags (flag_id, org_id);
create index contact_flags_created_by_idx on public.contact_flags (created_by);
create index contact_flags_updated_by_idx on public.contact_flags (updated_by);
create index contact_flags_device_idx on public.contact_flags (device_id);

create trigger contact_flags_stamp before insert or update on public.contact_flags
  for each row execute function public.stamp_server_received_at();

alter table public.contact_flags enable row level security;
create policy contact_flags_select on public.contact_flags
  for select to authenticated
  using (org_id in (select public.my_org_ids()));

-- Two starting flags per clinic; ids are deterministic so offline devices agree.
create or replace function public.seed_patient_flags(p_org uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.patient_flags (id, org_id, name, name_i18n, color_index, sort)
  select public._uuid_v5(p_org::text || 'flag' || v.key), p_org, v.name_en,
         jsonb_build_object('en', v.name_en, 'ar', v.name_ar), v.color, v.sort
  from (values
    ('vip', 'VIP', 'مميز', 2, 0),
    ('often_late', 'Often late', 'يتأخر عادة', 4, 1)
  ) as v (key, name_en, name_ar, color, sort)
  where not exists (
    select 1 from public.patient_flags f
    where f.org_id = p_org and lower(btrim(f.name)) = lower(v.name_en) and f.deleted_at is null)
  on conflict (id) do nothing;
$$;

revoke all on function public.seed_patient_flags(uuid) from public, anon, authenticated;

select public.seed_patient_flags(o.id) from public.organizations o;

-- create_clinic also seeds the flags (exact replace of the live definition).
do $mig$
declare
  v_def text := pg_get_functiondef('public.create_clinic(text, jsonb, uuid, text, text)'::regprocedure);
  v_old constant text := E'  perform public.seed_cash_accounts(v_org);\n';
  v_new constant text := E'  perform public.seed_cash_accounts(v_org);\n  perform public.seed_patient_flags(v_org);\n';
begin
  if (length(v_def) - length(replace(v_def, v_old, ''))) / length(v_old) <> 1 then
    raise exception 'create_clinic anchor must match exactly once';
  end if;
  execute replace(v_def, v_old, v_new);
end
$mig$;
