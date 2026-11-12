-- A member's own PIN and password flag (contracts/server-contract.md). Both functions change
-- only the caller's own row, found through the session (never an id sent by the app).

create or replace function public.set_my_pin(p_pin_hash text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_updated integer;
begin
  -- pbkdf2-sha256$<iterations>$<salt b64>$<hash b64>; the app hashes, the server only stores.
  if p_pin_hash is null
     or p_pin_hash !~ '^pbkdf2-sha256\$[0-9]+\$[A-Za-z0-9+/=]+\$[A-Za-z0-9+/=]+$' then
    raise exception 'pin_hash_invalid' using errcode = 'P0001';
  end if;

  update public.members
  set pin_hash = p_pin_hash, updated_at = now()
  where user_id = (select auth.uid()) and is_active;
  get diagnostics v_updated = row_count;

  if v_updated = 0 then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
end;
$$;

create or replace function public.clear_must_change_password()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.members
  set must_change_password = false, updated_at = now()
  where user_id = (select auth.uid()) and is_active;
end;
$$;

revoke all on function public.set_my_pin(text) from public, anon;
revoke all on function public.clear_must_change_password() from public, anon;
grant execute on function public.set_my_pin(text) to authenticated;
grant execute on function public.clear_must_change_password() to authenticated;
