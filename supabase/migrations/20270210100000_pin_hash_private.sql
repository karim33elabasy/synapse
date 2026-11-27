-- Phase 0 / review D item 9 (critical): a member's PIN hash is theirs alone.
--
-- Before: `members.pin_hash` was readable by every active member of the clinic over the API
-- (`members_select` is row-level only) and synced to every PC. A 4–6 digit PIN under PBKDF2 is
-- cracked offline in minutes, so a receptionist could recover the owner's PIN.
--
-- After:
--  * `authenticated` and `anon` lose SELECT on `pin_hash` (column privileges; RLS stays as is). Every
--    other column stays readable. A NEW column on `members` must be granted below as well.
--  * `pin_set_at` (set by a trigger whenever the hash changes; NULL while there is no PIN) is synced
--    instead of the hash, so a PC can tell "reset" and "changed on another PC" without the secret.
--  * `my_pin_hash()` returns the caller's own hash (and pin_set_at): a PC stores it only for members
--    who signed in on it (member_sessions), so PIN unlock keeps working offline on their own PCs.
--  * `set_my_pin` accepts only 210 000 … 2 000 000 PBKDF2 rounds, a ≥ 16-byte salt and a 32-byte hash:
--    no weak hash, and no hash so slow that checking it freezes a PC.
--
-- The PowerSync sync config must be redeployed with this change (members: pin_hash → pin_set_at).

alter table public.members add column if not exists pin_set_at timestamptz;

update public.members
set pin_set_at = coalesce(updated_at, now())
where pin_hash is not null and pin_set_at is null;

create or replace function public._members_pin_set_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' or new.pin_hash is distinct from old.pin_hash then
    new.pin_set_at := case when new.pin_hash is null then null else clock_timestamp() end;
  elsif tg_op = 'UPDATE' then
    -- Only the trigger moves it: a client can never fake "the PIN changed".
    new.pin_set_at := old.pin_set_at;
  end if;
  return new;
end;
$$;

revoke all on function public._members_pin_set_at() from public, anon, authenticated;

create or replace trigger members_pin_set_at
before insert or update on public.members
for each row execute function public._members_pin_set_at();

-- Column privileges: table-wide SELECT would override a column revoke, so it is replaced by an
-- explicit column list without pin_hash.
revoke select on public.members from anon, authenticated;
grant select (
  id, org_id, user_id, role_id, display_name, sign_in_name, must_change_password, is_active,
  disabled_reason, locale, phone, created_at, updated_at, server_received_at, gender, doctor_id,
  help_mode, help_days, help_last_day, is_system, pin_set_at
) on public.members to authenticated;

create or replace function public.my_pin_hash()
returns table (pin_hash text, pin_set_at timestamptz)
language sql
stable
security definer
set search_path = ''
as $$
  select m.pin_hash, m.pin_set_at
  from public.members m
  where m.user_id = (select auth.uid()) and m.is_active
  limit 1;
$$;

revoke all on function public.my_pin_hash() from public, anon;
grant execute on function public.my_pin_hash() to authenticated;

create or replace function public.set_my_pin(p_pin_hash text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_updated integer;
  v_parts text[];
  v_rounds bigint;
begin
  -- pbkdf2-sha256$<iterations>$<salt b64>$<hash b64>; the app hashes, the server only stores.
  if p_pin_hash is null
     or p_pin_hash !~ '^pbkdf2-sha256\$[0-9]{1,9}\$[A-Za-z0-9+/=]+\$[A-Za-z0-9+/=]+$' then
    raise exception 'pin_hash_invalid' using errcode = 'P0001';
  end if;
  v_parts := string_to_array(p_pin_hash, '$');
  v_rounds := v_parts[2]::bigint;
  -- Rounds: at least the app's 210 000, at most 2 000 000 (a PC checks the hash on every unlock).
  -- Salt: at least 16 bytes (24 base64 characters). Hash: exactly 32 bytes (44 characters).
  if v_rounds < 210000 or v_rounds > 2000000
     or length(v_parts[3]) < 24
     or length(v_parts[4]) <> 44 then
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

revoke all on function public.set_my_pin(text) from public, anon;
grant execute on function public.set_my_pin(text) to authenticated;
