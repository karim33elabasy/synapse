-- QA fix round D (data and security).
--
-- 1. A removed (disabled) member is cut off at once, not at the end of the access token:
--    * their Auth sessions are listed in revoked_sessions (the tenancy helpers refuse a revoked session), so a PC
--      that still holds their token is told `revoked` by the next heartbeat and erases the clinic's data;
--    * a PC that only this member ever used is retired like a stolen one (everything on it is wiped on its next
--      heartbeat); a PC shared with other members stays, only their session is cut;
--    * their Auth sessions (and with them the refresh tokens) are deleted, unless the same login also works in
--      another clinic. The edge function `staff-admin` bans the login on top of this.
-- 2. Web access per clinic: organizations.settings.web_access = false stops browser sessions. The heartbeat of a
--    browser (os = 'web') answers `web_off`, and the app erases the browser copy. `set_web_access` is for devices.manage.
-- 3. anon may no longer execute the helper functions the public website and the app's pre-sign-in calls do not use.

-- ---------------------------------------------------------------------------------------------------------------
-- 1. Member removal
-- ---------------------------------------------------------------------------------------------------------------
create or replace function public._cut_member_access(p_org uuid, p_member uuid, p_by uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid;
  v_sessions integer := 0;
  v_devices integer := 0;
  v_ended integer := 0;
  v_dev record;
begin
  select m.user_id into v_user from public.members m where m.id = p_member and m.org_id = p_org;
  if v_user is null then
    return jsonb_build_object('sessions', 0, 'devices', 0, 'ended', 0);
  end if;

  -- (a) every session this member used on a PC of the clinic stops working now.
  insert into public.revoked_sessions (session_id, org_id, device_id, effective_at)
  select distinct md.auth_session_id, p_org, md.device_id, now()
  from public.member_devices md
  where md.member_id = p_member and md.org_id = p_org and md.auth_session_id is not null
  on conflict (session_id) do update
    set effective_at = least(public.revoked_sessions.effective_at, excluded.effective_at);
  get diagnostics v_sessions = row_count;

  -- (b) a PC nobody else ever used is retired like a stolen one: it wipes itself on the next heartbeat.
  for v_dev in
    select d.id, d.name, d.code
    from public.devices d
    where d.org_id = p_org and d.retired_at is null
      and exists (select 1 from public.member_devices md where md.device_id = d.id and md.member_id = p_member)
      and not exists (select 1 from public.member_devices md where md.device_id = d.id and md.member_id <> p_member)
    for update
  loop
    update public.devices
       set retired_at = now(), revoked_by = p_by, revoke_reason = 'Member removed', revoke_mode = 'stolen',
           revoke_cut_at = now(), updated_at = now()
     where id = v_dev.id;
    insert into public.device_audit (org_id, device_id, actor_member_id, action, reason, details)
    values (p_org, v_dev.id, p_by, 'revoked', 'Member removed',
            jsonb_build_object('mode', 'stolen', 'name', v_dev.name, 'code', v_dev.code, 'cause', 'member_removed'));
    v_devices := v_devices + 1;
  end loop;

  -- (c) the login's sessions and refresh tokens end, unless the same login is an active member elsewhere.
  if not exists (select 1 from public.members o
                 where o.user_id = v_user and o.is_active and o.id <> p_member) then
    delete from auth.sessions s where s.user_id = v_user;
    get diagnostics v_ended = row_count;
  end if;

  return jsonb_build_object('sessions', v_sessions, 'devices', v_devices, 'ended', v_ended);
end;
$$;
revoke all on function public._cut_member_access(uuid, uuid, uuid) from public, anon, authenticated;
grant execute on function public._cut_member_access(uuid, uuid, uuid) to service_role;

create or replace function public.staff_set_active(
  p_org_id uuid,
  p_caller_member_id uuid,
  p_member_id uuid,
  p_is_active boolean,
  p_reason text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
  v_cut jsonb;
begin
  perform public.staff_assert_manager(p_org_id, p_caller_member_id);
  perform public._licence_assert_write(p_org_id, now());
  if not exists (select 1 from public.members m where m.id = p_member_id and m.org_id = p_org_id) then
    raise exception 'member_not_found' using errcode = 'P0001';
  end if;

  if not p_is_active then
    if v_reason is null then
      raise exception 'reason_required' using errcode = 'P0001';
    end if;
    if public.staff_is_last_owner(p_org_id, p_member_id) then
      raise exception 'last_owner' using errcode = 'P0001';
    end if;
    update public.members set is_active = false, disabled_reason = v_reason, updated_at = now()
    where id = p_member_id and org_id = p_org_id;
    -- Cut their sessions and their own PCs before the enrolments are closed (the session ids are read from them).
    v_cut := public._cut_member_access(p_org_id, p_member_id, p_caller_member_id);
    -- A disabled member is signed out of every PC: their open enrolments are closed.
    update public.member_devices set revoked_at = now()
    where member_id = p_member_id and org_id = p_org_id and revoked_at is null;
  else
    update public.members set is_active = true, disabled_reason = null, updated_at = now()
    where id = p_member_id and org_id = p_org_id;
  end if;

  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, reason)
  values (p_org_id, p_caller_member_id, 'members', p_member_id,
          case when p_is_active then 'member_enabled' else 'member_disabled' end, v_reason);
end;
$$;
revoke all on function public.staff_set_active(uuid, uuid, uuid, boolean, text) from public, anon, authenticated;
grant execute on function public.staff_set_active(uuid, uuid, uuid, boolean, text) to service_role;

-- ---------------------------------------------------------------------------------------------------------------
-- 2. Web access per clinic
-- ---------------------------------------------------------------------------------------------------------------
create or replace function public.set_web_access(p_org uuid, p_allowed boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_member uuid := public.my_member_id(p_org);
  v_old boolean;
begin
  if v_member is null or not public.has_permission(p_org, 'devices.manage') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  if p_allowed is null then
    raise exception 'invalid_input' using errcode = 'P0001';
  end if;
  select coalesce((o.settings ->> 'web_access')::boolean, true) into v_old
  from public.organizations o where o.id = p_org;
  update public.organizations
     set settings = jsonb_set(coalesce(settings, '{}'::jsonb), '{web_access}', to_jsonb(p_allowed))
   where id = p_org;
  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff)
  values (p_org, v_member, 'organizations', p_org, 'clinic_rules_changed',
          jsonb_build_object('web_access', jsonb_build_object('from', v_old, 'to', p_allowed)));
end;
$$;
revoke all on function public.set_web_access(uuid, boolean) from public, anon;
grant execute on function public.set_web_access(uuid, boolean) to authenticated;

-- The heartbeat of a browser session answers `web_off` while the clinic has switched web access off.
do $mig$
declare
  v_def text := pg_get_functiondef('public.device_heartbeat(uuid, text, text, text, timestamptz)'::regprocedure);
  v_anchor text := E'  v_member := public.my_member_id(v_d.org_id);\n  update public.devices';
begin
  if position('web_off' in v_def) > 0 then
    return;
  end if;
  if position(v_anchor in v_def) = 0 then
    raise exception 'device_heartbeat: anchor not found (QA D)';
  end if;
  execute replace(v_def, v_anchor, $ins$  if lower(coalesce(p_os, '')) = 'web' and exists (
       select 1 from public.organizations o
       where o.id = v_d.org_id and o.settings ->> 'web_access' = 'false') then
    return jsonb_build_object('now', now(), 'status', 'web_off');
  end if;
$ins$ || v_anchor);
end;
$mig$;

-- ---------------------------------------------------------------------------------------------------------------
-- 3. anon: only what the public website and the pre-sign-in calls need
-- ---------------------------------------------------------------------------------------------------------------
do $mig$
declare
  v_keep text[] := array['app_version_status', 'clinic_exists', 'org_storage_ok', 'meta_data_status',
                         'site_domain_door', 'site_editor_c', 'site_editor_call', 'site_editor_gaps',
                         'site_editor_more', 'site_editor_open'];
  v_fn record;
begin
  for v_fn in
    select p.oid::regprocedure as sig
    from pg_proc p
    where p.pronamespace = 'public'::regnamespace and p.prokind = 'f'
      and p.proname <> all (v_keep)
      and has_function_privilege('anon', p.oid, 'EXECUTE')
  loop
    execute format('revoke execute on function %s from public, anon', v_fn.sig);
    execute format('grant execute on function %s to authenticated, service_role', v_fn.sig);
  end loop;
end;
$mig$;
