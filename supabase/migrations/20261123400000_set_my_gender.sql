-- "Address me as": a member sets their OWN gender from "My panel". It only chooses the Egyptian
-- Arabic wording (male or female forms). Managers keep staff_set_gender for other members.
-- The row is found through the session (auth.uid()), never from an id sent by the app, and
-- every real change is written to the audit log as 'gender_changed'.

-- Add 'gender_changed' to the live action list (others extend it in parallel: read it, never
-- paste an old copy).
do $$
declare
  v_def text;
  v_list text;
begin
  select pg_get_constraintdef(oid) into v_def
    from pg_constraint
   where conrelid = 'public.audit_log'::regclass and conname = 'audit_log_action_check';
  if v_def is null then
    raise exception 'audit_log_action_check not found';
  end if;
  if position('''gender_changed''' in v_def) > 0 then
    return;
  end if;
  v_list := substring(v_def from 'ARRAY\[(.*)\]');
  if v_list is null then
    raise exception 'audit_log_action_check: unexpected shape';
  end if;
  execute 'alter table public.audit_log drop constraint audit_log_action_check';
  execute format(
    'alter table public.audit_log add constraint audit_log_action_check '
    'check (action = any (array[%s, %L::text]))',
    v_list, 'gender_changed');
end;
$$;

create or replace function public.set_my_gender(p_gender text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row record;
  v_found boolean := false;
begin
  if p_gender is not null and p_gender not in ('male', 'female') then
    raise exception 'invalid_gender' using errcode = 'P0001';
  end if;

  for v_row in
    select m.id, m.org_id, m.gender
      from public.members m
     where m.user_id = (select auth.uid()) and m.is_active
     for update
  loop
    v_found := true;
    if v_row.gender is distinct from p_gender then
      update public.members
         set gender = p_gender, updated_at = now()
       where id = v_row.id;
      insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff)
      values (
        v_row.org_id, v_row.id, 'members', v_row.id, 'gender_changed',
        jsonb_build_object('before', v_row.gender, 'after', p_gender)
      );
    end if;
  end loop;

  if not v_found then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
end;
$$;

revoke all on function public.set_my_gender(text) from public, anon;
grant execute on function public.set_my_gender(text) to authenticated;
