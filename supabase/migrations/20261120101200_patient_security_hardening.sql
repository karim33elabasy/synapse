-- Slice 009 review: security hardening before production.
-- 1. _contact_root only follows merge links inside the caller's own clinics.
-- 2. consent_changes rows must name the signed-in member as their writer (like events).
-- 3. merge_contacts never leaves the survivor as its own guardian.

-- 1. ------------------------------------------------------------------------------------------
create or replace function public._contact_root(p_id uuid)
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_cur uuid := p_id;
  v_next uuid;
  v_hops int := 0;
begin
  loop
    select c.merged_into_id into v_next
      from public.contacts c
     where c.id = v_cur
       and c.org_id in (select public.my_org_ids());
    exit when v_next is null;
    v_hops := v_hops + 1;
    if v_hops > 8 then
      raise exception using errcode = 'P0010', message = 'merge_chain_too_long';
    end if;
    v_cur := v_next;
  end loop;
  return v_cur;
end;
$fn$;

revoke all on function public._contact_root(uuid) from public, anon;
grant execute on function public._contact_root(uuid) to authenticated;

-- 2. ------------------------------------------------------------------------------------------
drop policy if exists consent_changes_insert on public.consent_changes;
create policy consent_changes_insert on public.consent_changes
  for insert to authenticated
  with check (
    org_id in (select public.my_org_ids())
    and updated_by = public.my_member_id(org_id)
    and created_by = updated_by
    and public.has_permission(org_id, 'patients.edit')
    and public._licence_can_write(org_id)
  );

-- 3. ------------------------------------------------------------------------------------------
do $mig$
declare
  v_def text := pg_get_functiondef(
    'public.merge_contacts(uuid,uuid,uuid,jsonb,text,timestamptz)'::regprocedure);
  v_a text := $a$   where org_id = v_org and guardian_contact_id = v_m.id and id <> v_s.id;
$a$;
begin
  if v_def like '%guardian_contact_id in (v_s.id, v_m.id)%' then
    return;
  end if;
  if (length(v_def) - length(replace(v_def, v_a, ''))) / length(v_a) <> 1 then
    raise exception 'merge_contacts guardian anchor not found exactly once';
  end if;
  execute replace(v_def, v_a, v_a || $b$  update public.contacts set guardian_contact_id = null, updated_at = now(), updated_by = v_member
   where id = v_s.id and org_id = v_org and guardian_contact_id in (v_s.id, v_m.id);
$b$);
end;
$mig$;

revoke all on function public.merge_contacts(uuid, uuid, uuid, jsonb, text, timestamptz) from public, anon;
grant execute on function public.merge_contacts(uuid, uuid, uuid, jsonb, text, timestamptz) to authenticated;
