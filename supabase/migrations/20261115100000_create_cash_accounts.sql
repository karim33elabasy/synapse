-- Cash accounts (specs/006 data-model §2, research R1): every place the clinic's money can sit.
-- Mergeable, written through merge_row. A drawer belongs to one PC (device_id); the other kinds are
-- named by the owner. An account is never deleted, only turned off, because transfers point to it.

create table public.cash_accounts (
  id                 uuid primary key,
  org_id             uuid not null references public.organizations (id),
  branch_id          uuid not null,
  kind               text not null check (kind in ('drawer', 'safe', 'bank', 'owner', 'wallet')),
  name_i18n          jsonb not null default '{}'::jsonb check (jsonb_typeof(name_i18n) = 'object'),
  device_id          uuid references public.devices (id),
  is_active          boolean not null default true,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  created_by         uuid references public.members (id),
  updated_by         uuid references public.members (id),
  deleted_at         timestamptz,
  server_received_at timestamptz not null default now(),
  field_times        jsonb not null default '{}'::jsonb,
  constraint cash_accounts_id_org_key unique (id, org_id),
  constraint cash_accounts_branch_fk foreign key (branch_id, org_id)
    references public.branches (id, org_id),
  constraint cash_accounts_drawer_device check (kind <> 'drawer' or device_id is not null)
);

-- One live drawer per PC. Other kinds also carry the device that made them (the stamp), so they are not unique.
create unique index cash_accounts_device_key on public.cash_accounts (org_id, device_id)
  where kind = 'drawer' and device_id is not null and deleted_at is null;
create index cash_accounts_org_idx on public.cash_accounts (org_id, kind);

create trigger cash_accounts_stamp before insert or update on public.cash_accounts
  for each row execute function public.stamp_server_received_at();

alter table public.cash_accounts enable row level security;

create policy cash_accounts_select on public.cash_accounts
  for select to authenticated
  using (org_id in (select public.my_org_ids()));

-- Every branch starts with one "Owner" account (empty name: the app shows the glossary text).
create or replace function public.seed_cash_accounts(p_org uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.cash_accounts (id, org_id, branch_id, kind)
  select gen_random_uuid(), p_org, b.id, 'owner'
  from public.branches b
  where b.org_id = p_org
    and not exists (
      select 1 from public.cash_accounts a
      where a.org_id = p_org and a.branch_id = b.id and a.kind = 'owner' and a.deleted_at is null);
$$;

revoke all on function public.seed_cash_accounts(uuid) from public, anon, authenticated;

select public.seed_cash_accounts(o.id) from public.organizations o;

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

  insert into public.roles (org_id, key, name, is_system, permissions, limits)
  select v_org, t.key, t.name, t.is_system, t.permissions,
         case when t.key = 'receptionist' then '{"max_discount_pct": 10}'::jsonb else '{}'::jsonb end
  from public.role_templates() t;

  select r.id into v_owner_role from public.roles r where r.org_id = v_org and r.key = 'owner';

  insert into public.members (org_id, user_id, role_id, display_name, sign_in_name)
  values (v_org, p_owner_user_id, v_owner_role, p_owner_display_name, p_owner_sign_in_name);

  perform public.seed_payment_methods(v_org);
  perform public.seed_cash_accounts(v_org);

  return v_org;
end;
$$;

revoke all on function public.create_clinic(text, jsonb, uuid, text, text) from public, anon, authenticated;
grant execute on function public.create_clinic(text, jsonb, uuid, text, text) to authenticated, service_role;
