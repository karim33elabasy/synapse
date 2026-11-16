-- The permission catalogue in SQL (specs/007 data-model §2). The same list lives in Dart
-- (permission_catalogue.dart); supabase/tests/fixtures/permission_keys.txt keeps the two from drifting.

create or replace function public.permission_catalogue()
returns table (key text, group_key text, requires text[], is_sensitive boolean)
language sql
immutable
security invoker
set search_path = ''
as $$
  select * from (values
    ('patients.view',            'patients',     array[]::text[],                  false),
    ('patients.create',          'patients',     array['patients.view'],           false),
    ('patients.edit',            'patients',     array['patients.view'],           false),
    ('appointments.manage',      'appointments', array['patients.view'],           false),
    ('queue.manage',             'appointments', array['patients.view'],           false),
    ('visits.record',            'visits',       array['patients.view'],           false),
    ('billing.collect',          'billing',      array[]::text[],                  false),
    ('billing.void',             'billing',      array['billing.collect'],         true),
    ('billing.refund',           'billing',      array['billing.collect'],         true),
    ('billing.review',           'billing',      array[]::text[],                  true),
    ('cash.manage',              'cash',         array[]::text[],                  false),
    ('cash.oversee',             'cash',         array['cash.manage'],             true),
    ('settings.clinic',          'setup',        array[]::text[],                  true),
    ('catalog.manage',           'setup',        array[]::text[],                  false),
    ('doctors.manage',           'setup',        array[]::text[],                  false),
    ('staff.manage',             'staff',        array[]::text[],                  true),
    ('devices.register',         'staff',        array[]::text[],                  true),
    ('sync.discard',             'staff',        array[]::text[],                  true),
    ('admin.approve_requests',   'approvals',    array['billing.collect'],         true),
    ('admin.view_audit_log',     'approvals',    array[]::text[],                  true)
  ) as t(key, group_key, requires, is_sensitive)
$$;

-- null when the list is fine, else the stable reason key.
create or replace function public.role_permissions_valid(p text[])
returns text
language sql
stable
security invoker
set search_path = ''
as $$
  select case
    when exists (select 1 from unnest(coalesce(p, array[]::text[])) k
                 where k not in (select c.key from public.permission_catalogue() c))
      then 'unknown_permission'
    when exists (select 1 from public.permission_catalogue() c
                 where c.key = any (coalesce(p, array[]::text[]))
                   and exists (select 1 from unnest(c.requires) r where r <> all (coalesce(p, array[]::text[]))))
      then 'missing_dependency'
    else null end
$$;

grant execute on function public.permission_catalogue() to authenticated;
grant execute on function public.role_permissions_valid(text[]) to authenticated;

-- Template roles for new clinics: all four. Limits come from role_template_limits() (trigger below),
-- because create_clinic inserts only key, name, is_system and permissions.
create or replace function public.role_template_limits(p_key text)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select case p_key
    when 'owner' then '{"max_discount_pct":100,"edit_days_back":null,"branch_ids":"all","can_approve_up_to_pct":100}'::jsonb
    when 'branch_manager' then '{"max_discount_pct":20,"edit_days_back":7,"branch_ids":"all","can_approve_up_to_pct":20}'::jsonb
    when 'receptionist' then '{"max_discount_pct":5,"edit_days_back":0,"branch_ids":"all","can_approve_up_to_pct":0}'::jsonb
    when 'accountant' then '{"max_discount_pct":0,"edit_days_back":7,"branch_ids":"all","can_approve_up_to_pct":0}'::jsonb
    else '{"max_discount_pct":0,"edit_days_back":0,"branch_ids":"all","can_approve_up_to_pct":0}'::jsonb
  end
$$;

revoke all on function public.role_template_limits(text) from public, anon, authenticated;

create or replace function public.role_templates()
returns table (key text, name text, is_system boolean, permissions jsonb)
language sql
immutable
set search_path = ''
as $$
  select 'owner', 'owner', true,
         (select jsonb_object_agg(c.key, true) from public.permission_catalogue() c)
  union all
  select 'receptionist', 'receptionist', true,
         '{"patients.view": true, "patients.create": true, "patients.edit": true,
           "appointments.manage": true, "queue.manage": true,
           "visits.record": true, "billing.collect": true, "billing.void": true,
           "cash.manage": true}'::jsonb
  union all
  select 'accountant', 'accountant', true,
         '{"patients.view": true, "billing.review": true, "cash.manage": true, "cash.oversee": true,
           "admin.view_audit_log": true}'::jsonb
  union all
  select 'branch_manager', 'branch_manager', true,
         '{"patients.view": true, "patients.create": true, "patients.edit": true,
           "appointments.manage": true, "queue.manage": true, "visits.record": true,
           "billing.collect": true, "billing.void": true, "billing.refund": true, "billing.review": true,
           "cash.manage": true, "admin.approve_requests": true, "admin.view_audit_log": true}'::jsonb
$$;

revoke all on function public.role_templates() from public, anon, authenticated;

create or replace function public.roles_fill_limits()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.limits is null or new.limits = '{}'::jsonb then
    new.limits := public.role_template_limits(new.key);
  end if;
  return new;
end;
$$;

create trigger roles_fill_limits before insert on public.roles
  for each row execute function public.roles_fill_limits();

-- Backfill (SC-007). Missing template roles for every clinic.
insert into public.roles (org_id, key, name, is_system, permissions, limits)
select o.id, t.key, t.name, t.is_system, t.permissions, public.role_template_limits(t.key)
from public.organizations o
cross join public.role_templates() t
where t.key in ('accountant', 'branch_manager')
  and not exists (select 1 from public.roles r where r.org_id = o.id and r.key = t.key);

-- Owner: every key, unlimited.
update public.roles
set permissions = (select jsonb_object_agg(c.key, true) from public.permission_catalogue() c),
    limits = public.role_template_limits('owner')
where key = 'owner';

-- Receptionist: fill missing limit keys, never touch max_discount_pct (slice 005 value stays).
update public.roles
set limits = public.role_template_limits('receptionist') || limits
where key = 'receptionist';
