-- The clinic's payment methods (specs/005 data-model §3, research R7). Mergeable, written through
-- merge_row. A method is never deleted, only turned off, because payments point to it. The four
-- starting rows are made here for existing clinics and by create_clinic for new ones.

create table public.payment_methods (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  code               text not null check (code ~ '^(cash|card|instapay|wallet|c_[a-z0-9]{4,12})$'),
  kind               text not null check (kind in ('cash', 'card', 'transfer', 'wallet', 'other')),
  name_i18n          jsonb not null default '{}'::jsonb check (jsonb_typeof(name_i18n) = 'object'),
  needs_reference    boolean not null default false,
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
  constraint payment_methods_id_org_key unique (id, org_id)
);

create unique index payment_methods_code_key on public.payment_methods (org_id, code)
  where deleted_at is null;

create trigger payment_methods_stamp before insert or update on public.payment_methods
  for each row execute function public.stamp_server_received_at();

alter table public.payment_methods enable row level security;

create policy payment_methods_select on public.payment_methods
  for select to authenticated
  using (org_id in (select public.my_org_ids()));

-- The four starting methods for a clinic. Names are empty: the app shows the glossary text for the
-- system codes until the owner renames one.
create or replace function public.seed_payment_methods(p_org uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.payment_methods (id, org_id, code, kind, needs_reference, sort)
  select gen_random_uuid(), p_org, v.code, v.kind, v.needs_reference, v.sort
  from (values
    ('cash', 'cash', false, 0),
    ('card', 'card', true, 1),
    ('instapay', 'transfer', true, 2),
    ('wallet', 'wallet', false, 3)
  ) as v (code, kind, needs_reference, sort)
  where not exists (
    select 1 from public.payment_methods m where m.org_id = p_org and m.code = v.code);
$$;

revoke all on function public.seed_payment_methods(uuid) from public, anon, authenticated;

select public.seed_payment_methods(o.id) from public.organizations o;

create or replace function public.create_clinic(
  p_name text,
  p_branches jsonb,
  p_owner_user_id uuid,
  p_owner_display_name text,
  p_owner_sign_in_name text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org uuid := gen_random_uuid();
  v_owner_role uuid;
  v_branch jsonb;
  v_claims_role text := coalesce(
    nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role', '');
begin
  if not (public.is_platform_admin() or v_claims_role = 'service_role') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  if jsonb_typeof(p_branches) is distinct from 'array' or jsonb_array_length(p_branches) < 1 then
    raise exception 'branches_required' using errcode = 'P0001';
  end if;

  insert into public.organizations (id, name) values (v_org, p_name);

  for v_branch in select * from jsonb_array_elements(p_branches) loop
    insert into public.branches (org_id, name, code)
    values (v_org, v_branch ->> 'name', upper(v_branch ->> 'code'));
  end loop;

  insert into public.roles (org_id, key, name, is_system, permissions)
  select v_org, t.key, t.name, t.is_system, t.permissions from public.role_templates() t;

  select r.id into v_owner_role from public.roles r where r.org_id = v_org and r.key = 'owner';

  insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
  values (v_org, p_owner_user_id, v_owner_role, p_owner_display_name, p_owner_sign_in_name);

  perform public.seed_payment_methods(v_org);

  return v_org;
end;
$$;

revoke all on function public.create_clinic(text, jsonb, uuid, text, text) from public, anon, authenticated;
grant execute on function public.create_clinic(text, jsonb, uuid, text, text) to authenticated, service_role;
