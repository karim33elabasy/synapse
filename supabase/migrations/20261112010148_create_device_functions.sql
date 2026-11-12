-- Device functions (contracts/server-contract.md): register a PC, enrol a member on it, and the
-- server clock. Codes are spreadsheet letters (A..Z, AA..), never reused: branches.device_seq
-- only goes up and devices keeps retired rows.

-- 1 -> A, 26 -> Z, 27 -> AA, 52 -> AZ, 53 -> BA
create or replace function public.device_code_from_seq(p_seq integer)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_n integer := p_seq;
  v_code text := '';
begin
  if v_n < 1 then
    raise exception 'sequence must be positive';
  end if;
  while v_n > 0 loop
    v_n := v_n - 1;
    v_code := chr(65 + (v_n % 26)) || v_code;
    v_n := v_n / 26;
  end loop;
  return v_code;
end;
$$;

create or replace function public.register_device(
  p_branch_id uuid,
  p_name text,
  p_app_version text
)
returns table (device_id uuid, code text, org_id uuid, branch_code text)
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_branch public.branches%rowtype;
  v_name text := btrim(coalesce(p_name, ''));
  v_seq integer;
  v_code text;
  v_device uuid := gen_random_uuid();
  v_actor uuid;
begin
  -- Lock the branch row so two PCs registered at once get different codes.
  select * into v_branch from public.branches b where b.id = p_branch_id for update;
  if not found then
    raise exception 'branch_not_found' using errcode = 'P0001';
  end if;

  if not (public.has_permission(v_branch.org_id, 'devices.register') or public.is_platform_admin()) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  if char_length(v_name) < 2 or char_length(v_name) > 40 then
    raise exception 'name_invalid' using errcode = 'P0001';
  end if;

  v_seq := v_branch.device_seq + 1;
  v_code := public.device_code_from_seq(v_seq);
  update public.branches set device_seq = v_seq, updated_at = now() where id = v_branch.id;

  insert into public.devices (id, org_id, branch_id, name, code, app_version, last_seen_at)
  values (v_device, v_branch.org_id, v_branch.id, v_name, v_code, p_app_version, now());

  -- The actor comes from the session; a platform admin has no member row.
  v_actor := public.my_member_id(v_branch.org_id);
  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, updated_by)
  values (
    v_branch.org_id, v_actor, 'devices', v_device, 'device_registered',
    jsonb_build_object('code', v_code, 'name', v_name, 'branch_id', v_branch.id),
    v_actor
  );

  return query select v_device, v_code, v_branch.org_id, v_branch.code;
end;
$$;

create or replace function public.enroll_member_device(p_device_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org uuid;
  v_member uuid;
begin
  select d.org_id into v_org from public.devices d
  where d.id = p_device_id and d.retired_at is null;
  if v_org is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  v_member := public.my_member_id(v_org);
  if v_member is null then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;

  insert into public.member_devices (org_id, member_id, device_id)
  values (v_org, v_member, p_device_id)
  on conflict (member_id, device_id) where revoked_at is null do nothing;
end;
$$;

create or replace function public.server_now(p_device_id uuid, p_app_version text)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_org uuid;
begin
  select d.org_id into v_org from public.devices d where d.id = p_device_id;
  if v_org is not null and public.my_member_id(v_org) is not null then
    update public.devices
    set last_seen_at = now(),
        app_version = coalesce(p_app_version, app_version),
        updated_at = now()
    where id = p_device_id;
  end if;
  return now();
end;
$$;

revoke all on function public.device_code_from_seq(integer) from public, anon, authenticated;
revoke all on function public.register_device(uuid, text, text) from public, anon;
revoke all on function public.enroll_member_device(uuid) from public, anon;
revoke all on function public.server_now(uuid, text) from public, anon;
grant execute on function public.register_device(uuid, text, text) to authenticated;
grant execute on function public.enroll_member_device(uuid) to authenticated;
grant execute on function public.server_now(uuid, text) to authenticated;
