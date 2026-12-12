-- QA integration: two doctor-pay checks read the role's permissions and ignored a person's own
-- allow / deny (specs/031). They now read members.effective_permissions like every other check.
create or replace function public._doctor_dues_allowed(p_org uuid, p_doctor uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.members m join public.roles r on r.id = m.role_id and r.org_id = m.org_id
    where m.user_id = (select auth.uid()) and m.org_id = p_org and m.is_active
      and (m.doctor_id = p_doctor or r.key = 'owner'
           or coalesce(m.effective_permissions ->> 'doctors.pay', '') = 'true'
           or coalesce(m.effective_permissions ->> 'doctors.manage', '') = 'true'))
$$;

create or replace function public._may_set_earning_terms(p_org uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select (select auth.uid()) is null or exists (
    select 1 from public.members m join public.roles r on r.id = m.role_id and r.org_id = m.org_id
    where m.org_id = p_org and m.user_id = (select auth.uid()) and m.is_active
      and (r.key = 'owner' or coalesce(m.effective_permissions ->> 'doctors.manage', '') = 'true'))
$$;
