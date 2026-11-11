-- Tenancy tables (specs/002-signin-clinic-sync/data-model.md "Server tables").
-- RLS is enabled here for every table. The select policies are created in the next migration,
-- together with the helper functions they call; until then the tables deny everything.
-- None of these tables has an insert/update/delete policy: they are written by functions only.

create table public.organizations (
  id                 uuid primary key default gen_random_uuid(),
  name               text not null check (char_length(name) between 2 and 80),
  vertical           text not null default 'clinic' check (vertical in ('clinic', 'academy', 'med_sales')),
  timezone           text not null default 'Africa/Cairo',
  locale             text not null default 'ar',
  currency           text not null default 'EGP',
  settings           jsonb not null default '{"idle_lock_minutes": 5}'::jsonb,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  server_received_at timestamptz not null default now(),
  constraint organizations_idle_lock_minutes_check check (
    case
      when jsonb_typeof(settings -> 'idle_lock_minutes') = 'number'
        then (settings -> 'idle_lock_minutes')::numeric between 1 and 30
         and (settings -> 'idle_lock_minutes')::numeric = trunc((settings -> 'idle_lock_minutes')::numeric)
      else false
    end
  )
);

create table public.branches (
  id                 uuid primary key default gen_random_uuid(),
  org_id             uuid not null references public.organizations (id),
  name               text not null check (char_length(name) between 2 and 60),
  code               text not null check (code ~ '^[A-Z]{2,4}$'),
  device_seq         integer not null default 0,
  is_active          boolean not null default true,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  server_received_at timestamptz not null default now(),
  constraint branches_org_code_key unique (org_id, code),
  constraint branches_id_org_key unique (id, org_id)
);

create table public.roles (
  id                 uuid primary key default gen_random_uuid(),
  org_id             uuid not null references public.organizations (id),
  key                text not null check (key in ('owner', 'receptionist')),
  name               text not null,
  is_system          boolean not null default true,
  permissions        jsonb not null default '{}'::jsonb,
  limits             jsonb not null default '{}'::jsonb,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  server_received_at timestamptz not null default now(),
  constraint roles_org_key_key unique (org_id, key),
  constraint roles_id_org_key unique (id, org_id)
);

create table public.members (
  id                   uuid primary key default gen_random_uuid(),
  org_id               uuid not null references public.organizations (id),
  user_id              uuid not null unique references auth.users (id),
  role_id              uuid not null,
  display_name         text not null check (char_length(display_name) between 2 and 60),
  sign_in_name         text not null check (sign_in_name ~ '^[a-z][a-z0-9.-]{2,31}$'),
  pin_hash             text,
  must_change_password boolean not null default false,
  is_active            boolean not null default true,
  disabled_reason      text,
  locale               text,
  phone                text,
  created_at           timestamptz not null default now(),
  updated_at           timestamptz not null default now(),
  server_received_at   timestamptz not null default now(),
  constraint members_sign_in_name_key unique (sign_in_name),
  constraint members_id_org_key unique (id, org_id),
  constraint members_role_fk foreign key (role_id, org_id) references public.roles (id, org_id),
  constraint members_disabled_reason_check check (is_active or disabled_reason is not null)
);

create table public.devices (
  id                 uuid primary key default gen_random_uuid(),
  org_id             uuid not null references public.organizations (id),
  branch_id          uuid not null,
  name               text not null check (char_length(name) between 2 and 40),
  code               text not null check (code ~ '^[A-Z]+$'),
  last_seen_at       timestamptz,
  app_version        text,
  retired_at         timestamptz,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  server_received_at timestamptz not null default now(),
  constraint devices_branch_code_key unique (branch_id, code),
  constraint devices_id_org_key unique (id, org_id),
  constraint devices_branch_fk foreign key (branch_id, org_id) references public.branches (id, org_id)
);

create table public.member_devices (
  id                 uuid primary key default gen_random_uuid(),
  org_id             uuid not null references public.organizations (id),
  member_id          uuid not null,
  device_id          uuid not null,
  enrolled_at        timestamptz not null default now(),
  revoked_at         timestamptz,
  server_received_at timestamptz not null default now(),
  constraint member_devices_member_fk foreign key (member_id, org_id) references public.members (id, org_id),
  constraint member_devices_device_fk foreign key (device_id, org_id) references public.devices (id, org_id)
);

create unique index member_devices_open_pair_idx
  on public.member_devices (member_id, device_id)
  where revoked_at is null;

create table public.platform_admins (
  user_id    uuid primary key references auth.users (id),
  created_at timestamptz not null default now()
);

-- org_id indexes (the unique constraints above already cover branches and roles by org_id first).
create index members_org_idx on public.members (org_id);
create index devices_org_idx on public.devices (org_id);
create index member_devices_org_idx on public.member_devices (org_id);
create index members_role_idx on public.members (role_id);

-- Server arrival time on every table that has the column.
create trigger organizations_stamp before insert or update on public.organizations
  for each row execute function public.stamp_server_received_at();
create trigger branches_stamp before insert or update on public.branches
  for each row execute function public.stamp_server_received_at();
create trigger roles_stamp before insert or update on public.roles
  for each row execute function public.stamp_server_received_at();
create trigger members_stamp before insert or update on public.members
  for each row execute function public.stamp_server_received_at();
create trigger devices_stamp before insert or update on public.devices
  for each row execute function public.stamp_server_received_at();
create trigger member_devices_stamp before insert or update on public.member_devices
  for each row execute function public.stamp_server_received_at();

alter table public.organizations enable row level security;
alter table public.branches enable row level security;
alter table public.roles enable row level security;
alter table public.members enable row level security;
alter table public.devices enable row level security;
alter table public.member_devices enable row level security;
alter table public.platform_admins enable row level security;
