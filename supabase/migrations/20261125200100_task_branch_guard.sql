-- Tasks kept to a branch (beta feedback, 2026-11-18): the server checks the branch.
--  * The member who writes a task or routine with a branch must have access to that branch (their
--    role's limits.branch_ids is "all" or holds it; the owner has every branch), else
--    'branch_not_allowed'.
--  * A task given to one member (or to a role) at a branch: that member's role (or that role) must
--    reach the branch, else 'assignee_not_in_branch'.
-- Checked only when the row is new or its branch or assignment changes, so marking a task done never
-- trips on it. A routine's day (staff_tasks with routine_id) that keeps the routine's branch and
-- assignment is not checked again (the routine was). A trigger (not merge_row), so every writer is
-- covered; writes without a signed-in member (server jobs) skip the writer check.
create or replace function public._member_in_branch(p_org uuid, p_member uuid, p_branch uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.members m
    join public.roles r on r.id = m.role_id and r.org_id = m.org_id
    where m.id = p_member and m.org_id = p_org
      and (r.key = 'owner'
           or coalesce(r.limits -> 'branch_ids', '"all"'::jsonb) = '"all"'::jsonb
           or (jsonb_typeof(r.limits -> 'branch_ids') = 'array' and r.limits -> 'branch_ids' ? p_branch::text)))
$$;

create or replace function public._role_in_branch(p_org uuid, p_role uuid, p_branch uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.roles r
    where r.id = p_role and r.org_id = p_org
      and (r.key = 'owner'
           or coalesce(r.limits -> 'branch_ids', '"all"'::jsonb) = '"all"'::jsonb
           or (jsonb_typeof(r.limits -> 'branch_ids') = 'array' and r.limits -> 'branch_ids' ? p_branch::text)))
$$;

revoke all on function public._member_in_branch(uuid, uuid, uuid) from public, anon, authenticated;
revoke all on function public._role_in_branch(uuid, uuid, uuid) from public, anon, authenticated;

create or replace function public._task_branch_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_member uuid;
  v_routine_id uuid;
begin
  if new.branch_id is null then
    return new;
  end if;
  if tg_op = 'UPDATE'
     and new.branch_id is not distinct from old.branch_id
     and new.assign_to is not distinct from old.assign_to
     and new.assignee_member_id is not distinct from old.assignee_member_id
     and new.assignee_role_id is not distinct from old.assignee_role_id then
    return new;
  end if;
  if tg_table_name = 'staff_tasks' then
    v_routine_id := nullif(to_jsonb(new) ->> 'routine_id', '')::uuid;
    if v_routine_id is not null and exists (
        select 1 from public.task_routines r
        where r.id = v_routine_id and r.org_id = new.org_id
          and r.branch_id is not distinct from new.branch_id
          and r.assign_to is not distinct from new.assign_to
          and r.assignee_member_id is not distinct from new.assignee_member_id
          and r.assignee_role_id is not distinct from new.assignee_role_id) then
      return new;
    end if;
  end if;
  v_member := public.my_member_id(new.org_id);
  if v_member is not null and not public._member_in_branch(new.org_id, v_member, new.branch_id) then
    raise exception 'branch_not_allowed' using errcode = 'P0001';
  end if;
  if new.assign_to = 'member' and new.assignee_member_id is not null
     and not public._member_in_branch(new.org_id, new.assignee_member_id, new.branch_id) then
    raise exception 'assignee_not_in_branch' using errcode = 'P0001';
  end if;
  if new.assign_to = 'role' and new.assignee_role_id is not null
     and not public._role_in_branch(new.org_id, new.assignee_role_id, new.branch_id) then
    raise exception 'assignee_not_in_branch' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

revoke all on function public._task_branch_guard() from public, anon, authenticated;

create trigger staff_tasks_branch_guard before insert or update on public.staff_tasks
  for each row execute function public._task_branch_guard();
create trigger task_routines_branch_guard before insert or update on public.task_routines
  for each row execute function public._task_branch_guard();
