-- specs/016 US4 T040: "Do not message" asks why (ui-contract: the switch with a reason dialog). The reason is kept in
-- the audit_log row's diff. p_reason is optional, so the app's older call set_do_not_message(p_contact, p_value)
-- keeps working (PostgREST passes named arguments; the two-argument function is replaced, not overloaded, so no call
-- is ambiguous). Safe to run again.

drop function if exists public.set_do_not_message(uuid, boolean);

create or replace function public.set_do_not_message(p_contact uuid, p_value boolean, p_reason text default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.contacts;
  v_member uuid;
  v_reason text := nullif(btrim(left(coalesce(p_reason, ''), 200)), '');
begin
  select * into c from public.contacts where id = p_contact;
  v_member := public.my_member_id(c.org_id);
  if c.id is null or v_member is null or not public.has_permission(c.org_id, 'patients.edit') then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  update public.contacts set do_not_message = p_value, updated_at = now(), updated_by = v_member where id = p_contact;
  update public.channel_identities i set
    permission = case when p_value then 'withdrawn' else 'given' end, permission_at = now(), permission_source = 'profile'
  where i.org_id = c.org_id and (i.contact_id = p_contact or i.address in (c.phone_e164, c.phone2));
  insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, created_by, updated_by)
  values (c.org_id, v_member, 'contacts', p_contact, 'consent_changed',
          jsonb_build_object('value', p_value) || case when v_reason is null then '{}'::jsonb
                                                       else jsonb_build_object('reason', v_reason) end,
          v_member, v_member);
  -- Everyone sharing the number follows.
  update public.contacts set do_not_message = p_value
  where org_id = c.org_id and id <> p_contact and phone_e164 = c.phone_e164 and lifecycle <> 'merged';
  perform public.set_temperature(x.id) from public.contacts x
  where x.org_id = c.org_id and (x.id = p_contact or x.phone_e164 = c.phone_e164);
end;
$$;

revoke all on function public.set_do_not_message(uuid, boolean, text) from public, anon;
grant execute on function public.set_do_not_message(uuid, boolean, text) to authenticated;
