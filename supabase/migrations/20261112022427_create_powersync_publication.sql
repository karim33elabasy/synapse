-- What PowerSync replicates, and the role it connects with (docs/SUPABASE.md section 7).
--
-- The publication lists exactly the synced tables (never "for all tables"), so server-only
-- tables such as member_devices, platform_admins and audit_log are never replicated.
-- The replication role is created WITHOUT a password: the password is chosen by the owner and
-- set once by hand (`alter role powersync_role with password '...'`), and lives only in the
-- password manager and the PowerSync dashboard, never in git.

do $$
begin
  if not exists (select 1 from pg_roles where rolname = 'powersync_role') then
    create role powersync_role with login replication bypassrls;
  end if;
end
$$;

grant usage on schema public to powersync_role;
grant select on all tables in schema public to powersync_role;
alter default privileges in schema public grant select on tables to powersync_role;

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'powersync') then
    drop publication powersync;
  end if;
end
$$;

create publication powersync for table
  public.organizations,
  public.branches,
  public.roles,
  public.members,
  public.devices,
  public.contacts,
  public.events;
