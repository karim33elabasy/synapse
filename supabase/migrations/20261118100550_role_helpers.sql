-- Read helpers for limits and the approval policy (specs/007 data-model §3, research R6).
-- All security definer, stable, empty search_path.

-- The caller's limits in this clinic. Missing keys are read as the strictest value.
create or replace function public.my_role_limits(p_org uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select '{"max_discount_pct":0,"edit_days_back":0,"branch_ids":"all","can_approve_up_to_pct":0}'::jsonb
         || coalesce(r.limits, '{}'::jsonb)
  from public.members m
  join public.roles r on r.id = m.role_id and r.org_id = m.org_id
  where m.user_id = (select auth.uid()) and m.org_id = p_org and m.is_active
$$;

-- Does this member's role hold the key? (A member other than the caller: used for approvers.)
create or replace function public.member_has(p_member uuid, p_key text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select r.permissions ->> p_key = 'true'
     from public.members m
     join public.roles r on r.id = m.role_id and r.org_id = m.org_id
     where m.id = p_member and m.is_active),
    false)
$$;

-- The clinic's approval policy, defaults filled in. Stored in organizations.settings -> 'approval'.
create or replace function public.approval_policy(p_org uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select '{"expiry":"day_change","expiry_hours":null,"mode":"both","audit_visibility":"by_permission",
           "days_back_mode":"working","weekly_off_days":[5],"discount_limit_mode":"percent",
           "new_role_defaults":{"max_discount_pct":0,"edit_days_back":0,"branch_ids":"all","can_approve_up_to_pct":0}}'::jsonb
         || coalesce((select o.settings -> 'approval' from public.organizations o
                      where o.id = p_org and p_org in (select public.my_org_ids())), '{}'::jsonb)
$$;

-- Working dates (not weekly off days) from p_from to p_to inclusive. Used for edit_days_back.
create or replace function public.working_dates_between(p_org uuid, p_from date, p_to date)
returns int
language sql
stable
security definer
set search_path = ''
as $$
  with pol as (select public.approval_policy(p_org) as p)
  select case when (select p ->> 'days_back_mode' from pol) = 'calendar'
    then greatest(p_to - p_from, 0)
    else (select count(*)::int
          from generate_series(p_from + 1, p_to, interval '1 day') d
          where extract(isodow from d)::int
                <> all (select jsonb_array_elements_text((select p -> 'weekly_off_days' from pol))::int))
  end
$$;

revoke all on function public.my_role_limits(uuid) from public, anon;
revoke all on function public.member_has(uuid, text) from public, anon;
revoke all on function public.approval_policy(uuid) from public, anon;
revoke all on function public.working_dates_between(uuid, date, date) from public, anon;
grant execute on function public.my_role_limits(uuid) to authenticated;
grant execute on function public.member_has(uuid, text) to authenticated;
grant execute on function public.approval_policy(uuid) to authenticated;
grant execute on function public.working_dates_between(uuid, date, date) to authenticated;
