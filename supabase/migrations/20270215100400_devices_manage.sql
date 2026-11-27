-- Review D item 19: Settings › Devices for the owner (permission devices.manage).
--
-- * `devices` gains what the page shows and how a PC was removed: os, os_version, last_member_id, revoked_by,
--   revoke_reason, revoke_mode (stolen | replaced), revoke_cut_at (when its uploads stop: at once when stolen,
--   24 hours later when replaced so its waiting work can arrive), wiped_at, clock_skew_ms, clock_checked_at.
-- * `device_heartbeat` replaces `server_now` in this build (server_now stays for older builds): it records the
--   PC's OS, app version, the member and their Auth session (`member_devices.auth_session_id`), the PC clock's
--   skew (review D item 23), and answers `status: revoked` to a removed PC, which then erases the clinic's data
--   and returns to registration (the wipe used when a clinic is closed), and the server notes `wiped_at`.
-- * `revoke_device(p_device, p_reason, p_mode)`: marks the PC retired, closes its enrolments, and revokes the
--   Auth sessions used on it (`revoked_sessions`, from the cut time). A revoked session gets no clinic: the
--   tenancy helpers (`my_org_ids`, `my_member_id`, `has_permission`) check `_session_ok()`, and every insert or
--   device change from a client checks the session and the stamped device (`stamp_server_received_at`). Ending
--   the refresh tokens themselves (rows in auth.sessions) is `20270215100500_device_sessions_end` (it removes
--   rows: main session); until then a revoked session can still refresh but reaches nothing.
-- * `rename_device`, `list_devices`; every change is written to `device_audit` (server only).
-- PowerSync downloads are authorised by the JWT alone: they stop when the refresh token dies (the migration
-- above) and the access token expires (JWT expiry, default 1 hour). No sync-config change.

alter table public.devices
  add column if not exists os text check (os is null or char_length(os) <= 40),
  add column if not exists os_version text check (os_version is null or char_length(os_version) <= 120),
  add column if not exists last_member_id uuid references public.members(id),
  add column if not exists revoked_by uuid references public.members(id),
  add column if not exists revoke_reason text check (revoke_reason is null or char_length(revoke_reason) <= 200),
  add column if not exists revoke_mode text check (revoke_mode is null or revoke_mode in ('stolen', 'replaced')),
  add column if not exists revoke_cut_at timestamptz,
  add column if not exists wiped_at timestamptz,
  add column if not exists clock_skew_ms bigint,
  add column if not exists clock_checked_at timestamptz;

alter table public.member_devices
  add column if not exists auth_session_id uuid,
  add column if not exists last_seen_at timestamptz;

create index if not exists member_devices_session_idx on public.member_devices (auth_session_id);
create index if not exists devices_last_member_idx on public.devices (last_member_id);
create index if not exists devices_revoked_by_idx on public.devices (revoked_by);

create table if not exists public.revoked_sessions (
  session_id uuid primary key,
  org_id uuid not null references public.organizations(id),
  device_id uuid not null,
  effective_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);
alter table public.revoked_sessions enable row level security;
revoke all on public.revoked_sessions from anon, authenticated;

create table if not exists public.device_audit (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id),
  device_id uuid not null,
  actor_member_id uuid references public.members(id),
  action text not null check (action in ('renamed', 'revoked', 'wiped')),
  reason text,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
create index if not exists device_audit_org_idx on public.device_audit (org_id, created_at desc);
create index if not exists device_audit_actor_idx on public.device_audit (actor_member_id);
alter table public.device_audit enable row level security;
revoke all on public.device_audit from anon, authenticated;

-- 1. Is the caller's Auth session still allowed? (true without a session id: service role, cron, tests)
create or replace function public._session_ok()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select not exists (
    select 1 from public.revoked_sessions r
    where r.session_id = nullif((select auth.jwt()) ->> 'session_id', '')::uuid
      and r.effective_at <= now())
$$;
revoke all on function public._session_ok() from public, anon;
grant execute on function public._session_ok() to authenticated;

-- 2. When the stamped device was cut off (null while it may upload).
create or replace function public._device_cut(p_device uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.devices d
                 where d.id = p_device and d.revoke_cut_at is not null and d.revoke_cut_at <= now())
$$;
revoke all on function public._device_cut(uuid) from public, anon;
grant execute on function public._device_cut(uuid) to authenticated;

-- 3. The tenancy helpers refuse a revoked session (anchor patches of the live functions).
do $mig$
declare
  v_def text;
  v_f text;
begin
  foreach v_f in array array['public.my_org_ids()', 'public.my_member_id(uuid)'] loop
    v_def := pg_get_functiondef(v_f::regprocedure);
    if position('_session_ok' in v_def) = 0 then
      if position('    and m.is_active' in v_def) = 0 then
        raise exception '%: anchor not found (review D item 19)', v_f;
      end if;
      execute replace(v_def, '    and m.is_active', '    and m.is_active and (select public._session_ok())');
    end if;
  end loop;
  v_def := pg_get_functiondef('public.has_permission(uuid, text)'::regprocedure);
  if position('_session_ok' in v_def) = 0 then
    if position('       and m.is_active),' in v_def) = 0 then
      raise exception 'has_permission: anchor not found (review D item 19)';
    end if;
    execute replace(v_def, '       and m.is_active),', '       and m.is_active and (select public._session_ok())),');
  end if;
end;
$mig$;

-- 4. Every client insert (and every device change) checks the session and the stamped PC.
create or replace function public.stamp_server_received_at()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_claims text := current_setting('request.jwt.claims', true);
  v_dev uuid;
begin
  new.server_received_at := now();
  if v_claims is not null and v_claims <> '' and (v_claims::jsonb ->> 'role') = 'authenticated' then
    if tg_op = 'INSERT' or (to_jsonb(new) ->> 'device_id') is distinct from (to_jsonb(old) ->> 'device_id') then
      if not public._session_ok() then
        raise exception 'device_revoked' using errcode = 'P0001';
      end if;
      begin
        v_dev := nullif(to_jsonb(new) ->> 'device_id', '')::uuid;
      exception when invalid_text_representation then
        v_dev := null;
      end;
      if v_dev is not null and public._device_cut(v_dev) then
        raise exception 'device_revoked' using errcode = 'P0001';
      end if;
    end if;
  end if;
  return new;
end;
$$;

-- 5. The PC's heartbeat.
create or replace function public.device_heartbeat(p_device_id uuid, p_app_version text, p_os text,
                                                   p_os_version text, p_pc_time timestamptz)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_d public.devices;
  v_member uuid;
  v_session uuid := nullif((select auth.jwt()) ->> 'session_id', '')::uuid;
begin
  select * into v_d from public.devices where id = p_device_id;
  if v_d.id is null or auth.uid() is null
     or not exists (select 1 from public.members m where m.user_id = auth.uid() and m.org_id = v_d.org_id) then
    return jsonb_build_object('now', now(), 'status', 'unknown');
  end if;
  -- A replaced PC keeps sending its waiting work until its cut time; then (or at once when stolen) it is told
  -- to erase the clinic's data.
  if (v_d.retired_at is not null and (v_d.revoke_cut_at is null or v_d.revoke_cut_at <= now()))
     or not public._session_ok() then
    if v_d.retired_at is not null and v_d.wiped_at is null then
      update public.devices set wiped_at = now(), updated_at = now() where id = p_device_id;
      insert into public.device_audit (org_id, device_id, action, details)
      values (v_d.org_id, v_d.id, 'wiped', jsonb_build_object('app_version', left(p_app_version, 40)));
    end if;
    return jsonb_build_object('now', now(), 'status', 'revoked', 'mode', v_d.revoke_mode);
  end if;
  if v_d.retired_at is not null then
    return jsonb_build_object('now', now(), 'status', 'leaving', 'cut_at', v_d.revoke_cut_at);
  end if;
  v_member := public.my_member_id(v_d.org_id);
  update public.devices
     set last_seen_at = now(),
         app_version = coalesce(left(p_app_version, 40), app_version),
         os = coalesce(left(p_os, 40), os),
         os_version = coalesce(left(p_os_version, 120), os_version),
         last_member_id = coalesce(v_member, last_member_id),
         clock_skew_ms = case when p_pc_time is null then clock_skew_ms
                              else (extract(epoch from (now() - p_pc_time)) * 1000)::bigint end,
         clock_checked_at = case when p_pc_time is null then clock_checked_at else now() end,
         updated_at = now()
   where id = p_device_id;
  if v_member is not null then
    update public.member_devices
       set auth_session_id = coalesce(v_session, auth_session_id), last_seen_at = now()
     where member_id = v_member and device_id = p_device_id and revoked_at is null;
  end if;
  return jsonb_build_object('now', now(), 'status', 'active');
end;
$$;
revoke all on function public.device_heartbeat(uuid, text, text, text, timestamptz) from public, anon;
grant execute on function public.device_heartbeat(uuid, text, text, text, timestamptz) to authenticated;

-- 6. The clinic's PCs for Settings › Devices (devices.manage). Never the hidden Synapse-team member.
create or replace function public.list_devices(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.has_permission(p_org, 'devices.manage') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', d.id, 'name', d.name, 'code', d.code, 'branch_id', d.branch_id, 'branch_name', b.name,
      'os', d.os, 'os_version', d.os_version, 'app_version', d.app_version, 'last_seen_at', d.last_seen_at,
      'last_member_name', lm.display_name, 'retired_at', d.retired_at, 'revoke_mode', d.revoke_mode,
      'revoke_cut_at', d.revoke_cut_at, 'wiped_at', d.wiped_at, 'clock_skew_ms', d.clock_skew_ms,
      'created_at', d.created_at,
      'members', coalesce((
        select jsonb_agg(jsonb_build_object('id', m.id, 'name', m.display_name) order by m.display_name)
        from public.member_devices md join public.members m on m.id = md.member_id
        where md.device_id = d.id and md.revoked_at is null and not m.is_system), '[]'::jsonb))
      order by d.retired_at nulls first, d.code)
    from public.devices d
    left join public.branches b on b.id = d.branch_id
    left join public.members lm on lm.id = d.last_member_id and not lm.is_system
    where d.org_id = p_org), '[]'::jsonb);
end;
$$;
revoke all on function public.list_devices(uuid) from public, anon;
grant execute on function public.list_devices(uuid) to authenticated;

-- 7. Rename a PC (devices.manage).
create or replace function public.rename_device(p_device uuid, p_name text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_d public.devices;
  v_name text := btrim(coalesce(p_name, ''));
begin
  select * into v_d from public.devices where id = p_device for update;
  if v_d.id is null or not public.has_permission(v_d.org_id, 'devices.manage') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if char_length(v_name) not between 2 and 40 then
    raise exception 'name_invalid' using errcode = 'P0001';
  end if;
  update public.devices set name = v_name, updated_at = now() where id = p_device;
  insert into public.device_audit (org_id, device_id, actor_member_id, action, details)
  values (v_d.org_id, v_d.id, public.my_member_id(v_d.org_id), 'renamed',
          jsonb_build_object('from', v_d.name, 'to', v_name));
end;
$$;
revoke all on function public.rename_device(uuid, text) from public, anon;
grant execute on function public.rename_device(uuid, text) to authenticated;

-- 8. Remove a PC from the clinic (devices.manage). Not the PC the caller is on.
create or replace function public.revoke_device(p_device uuid, p_reason text, p_mode text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_d public.devices;
  v_actor uuid;
  v_cut timestamptz;
  v_session uuid := nullif((select auth.jwt()) ->> 'session_id', '')::uuid;
  v_sessions integer;
begin
  select * into v_d from public.devices where id = p_device for update;
  if v_d.id is null or not public.has_permission(v_d.org_id, 'devices.manage') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  v_actor := public.my_member_id(v_d.org_id);
  if p_mode is null or p_mode not in ('stolen', 'replaced') then
    raise exception 'bad_mode' using errcode = 'P0001';
  end if;
  if char_length(btrim(coalesce(p_reason, ''))) not between 3 and 200 then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;
  if v_session is not null and exists (select 1 from public.member_devices md
                                       where md.device_id = p_device and md.auth_session_id = v_session) then
    raise exception 'this_device' using errcode = 'P0001';
  end if;
  if v_d.retired_at is not null then
    return jsonb_build_object('status', 'already');
  end if;
  v_cut := case when p_mode = 'stolen' then now() else now() + interval '24 hours' end;
  update public.devices
     set retired_at = now(), revoked_by = v_actor, revoke_reason = btrim(p_reason), revoke_mode = p_mode,
         revoke_cut_at = v_cut, updated_at = now()
   where id = p_device;
  insert into public.revoked_sessions (session_id, org_id, device_id, effective_at)
  select distinct md.auth_session_id, v_d.org_id, p_device, v_cut
  from public.member_devices md
  where md.device_id = p_device and md.auth_session_id is not null
  on conflict (session_id) do update set effective_at = least(public.revoked_sessions.effective_at, excluded.effective_at);
  get diagnostics v_sessions = row_count;
  update public.member_devices set revoked_at = now() where device_id = p_device and revoked_at is null;
  insert into public.device_audit (org_id, device_id, actor_member_id, action, reason, details)
  values (v_d.org_id, v_d.id, v_actor, 'revoked', btrim(p_reason),
          jsonb_build_object('mode', p_mode, 'name', v_d.name, 'code', v_d.code, 'sessions', v_sessions,
                             'cut_at', v_cut));
  -- Ends the refresh tokens too once 20270215100500 is applied (stolen: now; replaced: at the cut).
  if p_mode = 'stolen' and to_regprocedure('public._end_device_sessions(uuid)') is not null then
    execute 'select public._end_device_sessions($1)' using p_device;
  end if;
  return jsonb_build_object('status', 'revoked', 'cut_at', v_cut, 'sessions', v_sessions);
end;
$$;
revoke all on function public.revoke_device(uuid, text, text) from public, anon;
grant execute on function public.revoke_device(uuid, text, text) to authenticated;
