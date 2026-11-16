-- Approver rules, in one place (specs/007 research R6). Used by record_money (flags) and merge_row (decisions).
-- security definer, stable, empty search_path.

-- May this member give a yes for a request of p_pct percent in p_branch, made by p_requester,
-- decided on p_device ('pin' = same PC with a PIN, anything else = remote)?
create or replace function public.approver_ok(
  p_org uuid, p_approver uuid, p_requester uuid, p_branch uuid, p_pct numeric, p_device text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  with pol as (
    select '{"mode":"both"}'::jsonb
           || coalesce((select o.settings -> 'approval' from public.organizations o where o.id = p_org), '{}'::jsonb) as p)
  select exists (
    select 1
    from public.members m
    join public.roles r on r.id = m.role_id and r.org_id = m.org_id
    where m.id = p_approver and m.org_id = p_org and m.is_active
      and p_approver is distinct from p_requester
      and r.permissions ->> 'admin.approve_requests' = 'true'
      and (p_pct is null or r.key = 'owner'
           or coalesce(nullif(r.limits ->> 'can_approve_up_to_pct', '')::numeric, 0) >= p_pct)
      and (p_branch is null or r.key = 'owner'
           or coalesce(r.limits -> 'branch_ids', '"all"'::jsonb) = '"all"'::jsonb
           or (jsonb_typeof(r.limits -> 'branch_ids') = 'array' and r.limits -> 'branch_ids' ? p_branch::text))
      and case (select p ->> 'mode' from pol)
            when 'pin_only' then p_device = 'pin'
            when 'remote_only' then p_device is distinct from 'pin'
            else true end
  )
$$;

-- Is this approval a valid yes for a row made by p_requester? (approved, same clinic, approver allowed)
create or replace function public.approval_valid(
  p_approval uuid, p_org uuid, p_requester uuid, p_pct numeric)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((
    select a.status = 'approved' and a.deleted_at is null and a.decided_by is not null
           and public.approver_ok(p_org, a.decided_by, p_requester, a.branch_id, p_pct, a.decided_device_id)
    from public.approvals a
    where a.id = p_approval and a.org_id = p_org), false)
$$;

-- Is there a valid approval of this kind for this entity (and at least p_pct when given)?
create or replace function public.approval_for(
  p_org uuid, p_kind text, p_entity uuid, p_requester uuid, p_pct numeric)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.approvals a
    where a.org_id = p_org and a.kind = p_kind and a.entity_id = p_entity
      and (p_pct is null or coalesce(a.pct, 0) >= p_pct)
      and public.approval_valid(a.id, p_org, p_requester, p_pct))
$$;

revoke all on function public.approver_ok(uuid, uuid, uuid, uuid, numeric, text) from public, anon;
revoke all on function public.approval_valid(uuid, uuid, uuid, numeric) from public, anon;
revoke all on function public.approval_for(uuid, text, uuid, uuid, numeric) from public, anon;
grant execute on function public.approver_ok(uuid, uuid, uuid, uuid, numeric, text) to authenticated;
grant execute on function public.approval_valid(uuid, uuid, uuid, numeric) to authenticated;
grant execute on function public.approval_for(uuid, text, uuid, uuid, numeric) to authenticated;
