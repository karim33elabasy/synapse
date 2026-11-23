-- specs/016 US7: find a Synapse admin by e-mail for the app's "Synapse team" sign-in (team-enter function).
create or replace function public.platform_admin_lookup(p_email text)
returns table (user_id uuid, display_name text, passcode_hash text, failed_tries int, locked_until timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select p.user_id, p.display_name, p.passcode_hash, p.failed_tries, p.locked_until
    from public.platform_admins p join auth.users u on u.id = p.user_id
   where lower(u.email) = lower(btrim(p_email))
$$;
revoke all on function public.platform_admin_lookup(text) from public, anon, authenticated;
grant execute on function public.platform_admin_lookup(text) to service_role;
