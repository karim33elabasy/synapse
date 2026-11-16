-- Admin console, roles and approvals (specs/007): counts only, never names, amounts or patients.
-- A separate function, so the earlier admin functions stay as they are.
create or replace function public.admin_roles_health(p_org uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_result jsonb;
begin
  perform public.admin_assert();
  if not exists (select 1 from public.organizations where id = p_org) then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  v_result := jsonb_build_object(
    'roles', jsonb_build_object(
      'custom', (select count(*) from public.roles where org_id = p_org and deleted_at is null and key is null),
      'total', (select count(*) from public.roles where org_id = p_org and deleted_at is null)),
    'approvals', jsonb_build_object(
      'pending', (select count(*) from public.approvals where org_id = p_org and deleted_at is null and status = 'pending'),
      'approved_7d', (select count(*) from public.approvals where org_id = p_org and status = 'approved' and decided_at > now() - interval '7 days'),
      'rejected_7d', (select count(*) from public.approvals where org_id = p_org and status = 'rejected' and decided_at > now() - interval '7 days'),
      'expired_7d', (select count(*) from public.approvals where org_id = p_org and status = 'expired' and created_at > now() - interval '7 days')),
    'review_flags_7d', jsonb_build_object(
      'approval_invalid', (select count(*) from public.review_flags where org_id = p_org and rule = 'approval_invalid' and created_at > now() - interval '7 days'),
      'no_permission', (select count(*) from public.review_flags where org_id = p_org and rule = 'no_permission' and created_at > now() - interval '7 days'),
      'late_entry', (select count(*) from public.review_flags where org_id = p_org and rule = 'late_entry' and created_at > now() - interval '7 days')),
    'policy', (select jsonb_build_object(
        'mode', coalesce(o.settings -> 'approval' ->> 'mode', 'both'),
        'days_back_mode', coalesce(o.settings -> 'approval' ->> 'days_back_mode', 'working'),
        'discount_limit_mode', coalesce(o.settings -> 'approval' ->> 'discount_limit_mode', 'percent'))
      from public.organizations o where o.id = p_org));
  perform public.admin_log('roles_health_viewed', p_org, '{}'::jsonb);
  return v_result;
end;
$$;

revoke all on function public.admin_roles_health(uuid) from public, anon;
grant execute on function public.admin_roles_health(uuid) to authenticated;
