-- Admin console, managing the platform (specs/admin-console/plan.md "Manage"): delete a clinic
-- with everything in it, edit a clinic's details, add and switch off branches, retire a PC, and
-- manage who is a platform admin. Every function checks admin_assert() first and writes
-- platform_audit.

-- 1. Deleting a clinic --------------------------------------------------------------------------
-- Some tables are insert-only (forbid_change). A clinic delete is the one place their rows may go:
-- admin_delete_clinic marks its own transaction in platform_purges, and forbid_change lets a
-- DELETE through only for rows of the clinic being purged inside that same transaction.

create table public.platform_purges (
  txid    bigint not null,
  org_id  uuid not null,
  at      timestamptz not null default now(),
  primary key (txid, org_id)
);
alter table public.platform_purges enable row level security;
-- No policies and no grants: written only by admin_delete_clinic.
revoke all on public.platform_purges from public, anon, authenticated;

create or replace function public.purge_in_progress(p_org uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select p_org is not null and exists (
    select 1 from public.platform_purges
    where txid = txid_current() and org_id = p_org
  );
$$;

-- Insert-only rows stay insert-only, except a DELETE that is part of a clinic purge.
create or replace function public.forbid_change()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'DELETE' and public.purge_in_progress((to_jsonb(old) ->> 'org_id')::uuid) then
    return old;
  end if;
  raise exception 'Rows in % are insert-only. Add a reversing row instead.', tg_table_name;
end;
$$;

-- What a delete would remove (the console shows this before asking for the name).
create or replace function public.admin_clinic_footprint(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_t text;
  v_n bigint;
  v_counts jsonb := '{}'::jsonb;
begin
  perform public.admin_assert();
  if not exists (select 1 from public.organizations where id = p_org) then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  for v_t in
    select c.table_name
    from information_schema.columns c
    join information_schema.tables t
      on t.table_schema = c.table_schema and t.table_name = c.table_name
    where c.table_schema = 'public' and c.column_name = 'org_id' and t.table_type = 'BASE TABLE'
      and c.table_name not in ('platform_audit', 'platform_purges')
    order by c.table_name
  loop
    execute format('select count(*) from public.%I where org_id = $1', v_t) into v_n using p_org;
    if v_n > 0 then
      v_counts := v_counts || jsonb_build_object(v_t, v_n);
    end if;
  end loop;
  return v_counts;
end;
$$;

-- Deletes a clinic and every row that belongs to it. The caller must type the clinic's exact name
-- and give a reason. Returns the Auth user ids of its staff (the platform-admin Edge Function
-- deletes those accounts and the clinic's stored files afterwards). Platform admins' own accounts
-- are never returned.
create or replace function public.admin_delete_clinic(p_org uuid, p_confirm_name text, p_reason text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_name text;
  v_users uuid[];
  v_counts jsonb;
  v_tables text[];
  v_left text[];
  v_t text;
  v_pass int := 0;
begin
  perform public.admin_assert();
  select name into v_name from public.organizations where id = p_org for update;
  if v_name is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if coalesce(trim(p_confirm_name), '') <> v_name then
    raise exception 'name_mismatch' using errcode = 'P0001';
  end if;
  if char_length(coalesce(trim(p_reason), '')) not between 3 and 300 then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;

  v_counts := public.admin_clinic_footprint(p_org);
  select coalesce(array_agg(m.user_id), '{}') into v_users
  from public.members m
  where m.org_id = p_org
    and not exists (select 1 from public.platform_admins pa where pa.user_id = m.user_id);

  insert into public.platform_purges (txid, org_id) values (txid_current(), p_org);

  -- The admin log keeps its history; it just stops pointing at the clinic.
  update public.platform_audit
  set org_id = null,
      detail = detail || jsonb_build_object('clinic', v_name, 'clinic_id', p_org)
  where org_id = p_org;

  -- Every clinic table, in whatever order the foreign keys allow: a table that still has rows
  -- pointing at it is tried again on the next pass.
  select array_agg(c.table_name::text) into v_tables
  from information_schema.columns c
  join information_schema.tables t
    on t.table_schema = c.table_schema and t.table_name = c.table_name
  where c.table_schema = 'public' and c.column_name = 'org_id' and t.table_type = 'BASE TABLE'
    and c.table_name not in ('platform_audit', 'platform_purges');

  while coalesce(array_length(v_tables, 1), 0) > 0 loop
    v_pass := v_pass + 1;
    if v_pass > 60 then
      raise exception 'delete_blocked: %', array_to_string(v_tables, ', ') using errcode = 'P0001';
    end if;
    v_left := '{}';
    foreach v_t in array v_tables loop
      begin
        execute format('delete from public.%I where org_id = $1', v_t) using p_org;
      exception when foreign_key_violation then
        v_left := v_left || v_t;
      end;
    end loop;
    v_tables := v_left;
  end loop;

  delete from public.organizations where id = p_org;
  delete from public.platform_purges where org_id = p_org;

  perform public.admin_log('clinic_deleted', null, jsonb_build_object(
    'clinic', v_name, 'clinic_id', p_org, 'reason', trim(p_reason), 'removed', v_counts,
    'staff_accounts', coalesce(array_length(v_users, 1), 0)));
  return jsonb_build_object('user_ids', to_jsonb(v_users), 'removed', v_counts);
end;
$$;

-- 2. Clinic details ----------------------------------------------------------------------------

create or replace function public.admin_update_clinic(p_org uuid, p_patch jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_before public.organizations;
  v_after public.organizations;
  v_name text := nullif(trim(p_patch ->> 'name'), '');
  v_currency text := nullif(upper(trim(p_patch ->> 'currency')), '');
  v_timezone text := nullif(trim(p_patch ->> 'timezone'), '');
  v_locale text := nullif(trim(p_patch ->> 'locale'), '');
  v_country text := upper(trim(p_patch ->> 'country'));
begin
  perform public.admin_assert();
  select * into v_before from public.organizations where id = p_org for update;
  if v_before.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if v_name is not null and char_length(v_name) not between 2 and 80 then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if v_currency is not null and v_currency !~ '^[A-Z]{3}$' then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if v_timezone is not null and not exists (select 1 from pg_catalog.pg_timezone_names where name = v_timezone) then
    raise exception 'invalid_timezone' using errcode = 'P0001';
  end if;
  if v_locale is not null and v_locale not in ('ar', 'en') then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if p_patch ? 'country' and coalesce(v_country, '') <> '' and v_country !~ '^[A-Z]{2}$' then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;

  update public.organizations
  set name = coalesce(v_name, name),
      currency = coalesce(v_currency, currency),
      timezone = coalesce(v_timezone, timezone),
      locale = coalesce(v_locale, locale),
      settings = case
        when not (p_patch ? 'country') then settings
        when coalesce(v_country, '') = '' then settings - 'country'
        else settings || jsonb_build_object('country', v_country)
      end,
      updated_at = now()
  where id = p_org
  returning * into v_after;

  perform public.admin_log('clinic_updated', p_org, jsonb_build_object(
    'before', jsonb_build_object('name', v_before.name, 'currency', v_before.currency,
      'timezone', v_before.timezone, 'locale', v_before.locale, 'country', v_before.settings ->> 'country'),
    'after', jsonb_build_object('name', v_after.name, 'currency', v_after.currency,
      'timezone', v_after.timezone, 'locale', v_after.locale, 'country', v_after.settings ->> 'country')));
  return jsonb_build_object('id', v_after.id, 'name', v_after.name);
end;
$$;

-- 3. Branches and PCs --------------------------------------------------------------------------

create or replace function public.admin_add_branch(p_org uuid, p_name text, p_code text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid;
  v_code text := upper(trim(coalesce(p_code, '')));
  v_name text := trim(coalesce(p_name, ''));
begin
  perform public.admin_assert();
  if not exists (select 1 from public.organizations where id = p_org) then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if char_length(v_name) not between 2 and 60 or v_code !~ '^[A-Z]{2,4}$' then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.branches where org_id = p_org and code = v_code) then
    raise exception 'branch_code_taken' using errcode = 'P0001';
  end if;
  insert into public.branches (org_id, name, code) values (p_org, v_name, v_code) returning id into v_id;
  perform public.admin_log('branch_added', p_org, jsonb_build_object('branch', v_name, 'code', v_code));
  return v_id;
end;
$$;

create or replace function public.admin_set_branch_active(p_branch uuid, p_active boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_b public.branches;
begin
  perform public.admin_assert();
  select * into v_b from public.branches where id = p_branch for update;
  if v_b.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if not p_active and not exists (
    select 1 from public.branches where org_id = v_b.org_id and is_active and id <> p_branch
  ) then
    raise exception 'last_branch' using errcode = 'P0001';
  end if;
  update public.branches set is_active = p_active, updated_at = now() where id = p_branch;
  perform public.admin_log(case when p_active then 'branch_enabled' else 'branch_disabled' end,
    v_b.org_id, jsonb_build_object('branch', v_b.name, 'code', v_b.code));
end;
$$;

-- A retired PC can no longer sync; staff sign-ins on it are revoked. It cannot be un-retired
-- (the PC is set up again and gets a new code).
create or replace function public.admin_retire_device(p_device uuid, p_reason text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_d public.devices;
begin
  perform public.admin_assert();
  select * into v_d from public.devices where id = p_device for update;
  if v_d.id is null then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if v_d.retired_at is not null then
    return;
  end if;
  if char_length(coalesce(trim(p_reason), '')) not between 3 and 200 then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;
  update public.devices set retired_at = now(), updated_at = now() where id = p_device;
  update public.member_devices set revoked_at = now()
  where device_id = p_device and revoked_at is null;
  perform public.admin_log('pc_retired', v_d.org_id, jsonb_build_object(
    'pc', v_d.name, 'code', v_d.code, 'reason', trim(p_reason)));
end;
$$;

-- 4. Platform admins ---------------------------------------------------------------------------

create or replace function public.admin_list_platform_admins()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.admin_assert();
  return coalesce((
    select jsonb_agg(jsonb_build_object('user_id', pa.user_id, 'email', u.email,
             'added_at', pa.created_at, 'last_sign_in_at', u.last_sign_in_at,
             'is_me', pa.user_id = (select auth.uid())) order by pa.created_at)
    from public.platform_admins pa
    left join auth.users u on u.id = pa.user_id
  ), '[]'::jsonb);
end;
$$;

-- Adds an existing Auth account (by email) as a platform admin. Clinic staff accounts (the
-- internal staff domain) cannot be made admins.
create or replace function public.admin_add_platform_admin(p_email text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_email text := lower(trim(coalesce(p_email, '')));
  v_user uuid;
begin
  perform public.admin_assert();
  if v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  if v_email like '%@staff.synapse.invalid' then
    raise exception 'staff_account' using errcode = 'P0001';
  end if;
  select id into v_user from auth.users where lower(email) = v_email;
  if v_user is null then
    raise exception 'user_not_found' using errcode = 'P0001';
  end if;
  insert into public.platform_admins (user_id) values (v_user) on conflict (user_id) do nothing;
  perform public.admin_log('admin_added', null, jsonb_build_object('email', v_email));
  return v_user;
end;
$$;

create or replace function public.admin_remove_platform_admin(p_user uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_email text;
begin
  perform public.admin_assert();
  if p_user = (select auth.uid()) then
    raise exception 'cannot_remove_self' using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.platform_admins where user_id = p_user) then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if (select count(*) from public.platform_admins) <= 1 then
    raise exception 'last_admin' using errcode = 'P0001';
  end if;
  select email into v_email from auth.users where id = p_user;
  delete from public.platform_admins where user_id = p_user;
  perform public.admin_log('admin_removed', null, jsonb_build_object('email', v_email));
end;
$$;

-- Grants -----------------------------------------------------------------------------------------

revoke all on function public.purge_in_progress(uuid) from public, anon;
-- Called from forbid_change, which runs as whoever deletes: everyone who can delete needs it.
grant execute on function public.purge_in_progress(uuid) to authenticated, service_role;

revoke all on function public.admin_clinic_footprint(uuid) from public, anon;
revoke all on function public.admin_delete_clinic(uuid, text, text) from public, anon;
revoke all on function public.admin_update_clinic(uuid, jsonb) from public, anon;
revoke all on function public.admin_add_branch(uuid, text, text) from public, anon;
revoke all on function public.admin_set_branch_active(uuid, boolean) from public, anon;
revoke all on function public.admin_retire_device(uuid, text) from public, anon;
revoke all on function public.admin_list_platform_admins() from public, anon;
revoke all on function public.admin_add_platform_admin(text) from public, anon;
revoke all on function public.admin_remove_platform_admin(uuid) from public, anon;
grant execute on function public.admin_clinic_footprint(uuid) to authenticated;
grant execute on function public.admin_delete_clinic(uuid, text, text) to authenticated;
grant execute on function public.admin_update_clinic(uuid, jsonb) to authenticated;
grant execute on function public.admin_add_branch(uuid, text, text) to authenticated;
grant execute on function public.admin_set_branch_active(uuid, boolean) to authenticated;
grant execute on function public.admin_retire_device(uuid, text) to authenticated;
grant execute on function public.admin_list_platform_admins() to authenticated;
grant execute on function public.admin_add_platform_admin(text) to authenticated;
grant execute on function public.admin_remove_platform_admin(uuid) to authenticated;
