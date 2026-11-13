-- The platform admin console (specs/admin-console/plan.md): licences per clinic, a log of every
-- admin action, and read and write functions for platform admins only. Clinic members can read
-- their own clinic's licence rows; nobody writes them except through these functions.

create table public.subscriptions (
  id            uuid primary key default gen_random_uuid(),
  org_id        uuid not null references public.organizations (id),
  plan          text not null default 'standard' check (char_length(plan) between 1 and 40),
  period        text check (period in ('monthly', 'yearly')),
  status        text not null check (status in ('trial', 'active', 'grace', 'expired', 'suspended')),
  starts_on     date not null,
  ends_on       date not null,
  amount_minor  bigint check (amount_minor is null or amount_minor >= 0),
  currency      text check (currency is null or currency ~ '^[A-Z]{3}$'),
  notes         text check (char_length(notes) <= 500),
  created_by    uuid not null references auth.users (id),
  created_at    timestamptz not null default now(),
  constraint subscriptions_dates check (ends_on >= starts_on)
);

create index subscriptions_org_idx on public.subscriptions (org_id, created_at desc);
alter table public.subscriptions enable row level security;

create policy subscriptions_select on public.subscriptions
  for select to authenticated
  using (org_id in (select public.my_org_ids()) or public.is_platform_admin());

create table public.platform_audit (
  id         uuid primary key default gen_random_uuid(),
  admin_id   uuid not null references auth.users (id),
  action     text not null check (char_length(action) between 2 and 60),
  org_id     uuid references public.organizations (id),
  detail     jsonb not null default '{}'::jsonb,
  at         timestamptz not null default now()
);

create index platform_audit_at_idx on public.platform_audit (at desc);
alter table public.platform_audit enable row level security;
-- No policies: read and written only through the functions below.

create or replace function public.admin_assert()
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.is_platform_admin() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  return (select auth.uid());
end;
$$;

create or replace function public.admin_log(p_action text, p_org uuid, p_detail jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.admin_assert();
  insert into public.platform_audit (admin_id, action, org_id, detail)
  values ((select auth.uid()), p_action, p_org, coalesce(p_detail, '{}'::jsonb));
end;
$$;

-- The latest licence row of a clinic.
create or replace function public.admin_current_licence(p_org uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select to_jsonb(s) - 'created_by'
  from public.subscriptions s
  where s.org_id = p_org
  order by s.created_at desc
  limit 1;
$$;

create or replace function public.admin_overview()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.admin_assert();
  return jsonb_build_object(
    'clinics', (select count(*) from public.organizations),
    'branches', (select count(*) from public.branches),
    'staff', (select count(*) from public.members where is_active),
    'pcs', (select count(*) from public.devices where retired_at is null),
    'pcs_seen_today', (select count(*) from public.devices
                       where retired_at is null and last_seen_at > now() - interval '1 day'),
    'patients', (select count(*) from public.contacts),
    'bookings_7d', (select count(*) from public.appointments
                    where created_at > now() - interval '7 days'),
    'audit_24h', (select count(*) from public.audit_log where at > now() - interval '1 day')
  );
end;
$$;

create or replace function public.admin_list_clinics(p_search text default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_q text := nullif(lower(trim(coalesce(p_search, ''))), '');
begin
  perform public.admin_assert();
  return coalesce((
    select jsonb_agg(row_to_json(c)::jsonb order by c.created_at desc)
    from (
      select o.id, o.name, o.settings ->> 'country' as country, o.currency, o.timezone,
             o.created_at,
             (select count(*) from public.branches b where b.org_id = o.id) as branches,
             (select count(*) from public.members m where m.org_id = o.id and m.is_active) as staff,
             (select count(*) from public.devices d where d.org_id = o.id and d.retired_at is null) as pcs,
             (select count(*) from public.contacts x where x.org_id = o.id) as patients,
             (select count(*) from public.appointments a
              where a.org_id = o.id and a.created_at > now() - interval '7 days') as bookings_7d,
             (select max(d.last_seen_at) from public.devices d where d.org_id = o.id) as last_seen,
             (select d.app_version from public.devices d where d.org_id = o.id
              order by d.last_seen_at desc nulls last limit 1) as app_version,
             (select m.display_name from public.members m join public.roles r on r.id = m.role_id
              where m.org_id = o.id and r.key = 'owner' order by m.created_at limit 1) as owner,
             public.admin_current_licence(o.id) as licence
      from public.organizations o
      where v_q is null or lower(o.name) like '%' || v_q || '%'
    ) c
  ), '[]'::jsonb);
end;
$$;

create or replace function public.admin_clinic_detail(p_org uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.admin_assert();
  if not exists (select 1 from public.organizations where id = p_org) then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  return jsonb_build_object(
    'clinic', (select jsonb_build_object('id', o.id, 'name', o.name, 'currency', o.currency,
                 'timezone', o.timezone, 'settings', o.settings, 'created_at', o.created_at)
               from public.organizations o where o.id = p_org),
    'branches', coalesce((select jsonb_agg(jsonb_build_object('id', b.id, 'name', b.name,
                 'code', b.code, 'is_active', b.is_active) order by b.name)
               from public.branches b where b.org_id = p_org), '[]'::jsonb),
    'staff', coalesce((select jsonb_agg(jsonb_build_object('id', m.id, 'display_name', m.display_name,
                 'sign_in_name', m.sign_in_name, 'role', r.key, 'is_active', m.is_active,
                 'must_change_password', m.must_change_password, 'created_at', m.created_at,
                 'last_sign_in_at', u.last_sign_in_at) order by r.key, m.display_name)
               from public.members m
               join public.roles r on r.id = m.role_id
               left join auth.users u on u.id = m.user_id
               where m.org_id = p_org), '[]'::jsonb),
    'pcs', coalesce((select jsonb_agg(jsonb_build_object('id', d.id, 'name', d.name, 'code', d.code,
                 'branch', b.name, 'last_seen_at', d.last_seen_at, 'app_version', d.app_version,
                 'retired_at', d.retired_at) order by d.last_seen_at desc nulls last)
               from public.devices d join public.branches b on b.id = d.branch_id
               where d.org_id = p_org), '[]'::jsonb),
    'licences', coalesce((select jsonb_agg(to_jsonb(s) - 'created_by' order by s.created_at desc)
               from public.subscriptions s where s.org_id = p_org), '[]'::jsonb),
    'counts', jsonb_build_object(
      'patients', (select count(*) from public.contacts where org_id = p_org),
      'services', (select count(*) from public.catalog_items where org_id = p_org and deleted_at is null),
      'doctors', (select count(*) from public.doctors where org_id = p_org and deleted_at is null),
      'bookings', (select count(*) from public.appointments where org_id = p_org),
      'bookings_7d', (select count(*) from public.appointments
                      where org_id = p_org and created_at > now() - interval '7 days')),
    'activity', coalesce((select jsonb_agg(jsonb_build_object('at', a.at, 'action', a.action,
                 'entity', a.entity, 'by', m.display_name, 'reason', a.reason) order by a.at desc)
               from (select * from public.audit_log where org_id = p_org order by at desc limit 40) a
               left join public.members m on m.id = a.actor_member_id), '[]'::jsonb),
    'admin_log', coalesce((select jsonb_agg(jsonb_build_object('at', p.at, 'action', p.action,
                 'detail', p.detail) order by p.at desc)
               from (select * from public.platform_audit where org_id = p_org
                     order by at desc limit 40) p), '[]'::jsonb)
  );
end;
$$;

-- Records a licence period: a payment (status active) or a trial, grace, expired or suspended
-- state set by us. A new row each time; the latest row is the clinic's current licence.
create or replace function public.admin_set_licence(
  p_org uuid,
  p_status text,
  p_starts_on date,
  p_ends_on date,
  p_plan text default 'standard',
  p_period text default null,
  p_amount_minor bigint default null,
  p_currency text default null,
  p_notes text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_admin uuid := public.admin_assert();
  v_row public.subscriptions;
begin
  if not exists (select 1 from public.organizations where id = p_org) then
    raise exception 'not_found' using errcode = 'P0001';
  end if;
  if p_status = 'suspended' and coalesce(trim(p_notes), '') = '' then
    raise exception 'reason_required' using errcode = 'P0001';
  end if;
  insert into public.subscriptions (org_id, plan, period, status, starts_on, ends_on, amount_minor,
                                    currency, notes, created_by)
  values (p_org, coalesce(nullif(trim(p_plan), ''), 'standard'), p_period, p_status, p_starts_on,
          p_ends_on, p_amount_minor, p_currency, nullif(trim(p_notes), ''), v_admin)
  returning * into v_row;
  perform public.admin_log('licence_set', p_org, to_jsonb(v_row) - 'created_by');
  return to_jsonb(v_row) - 'created_by';
end;
$$;

-- The admin log of the whole platform (the console's Activity page).
create or replace function public.admin_recent_log(p_limit int default 100)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.admin_assert();
  return coalesce((
    select jsonb_agg(jsonb_build_object('at', p.at, 'action', p.action, 'clinic', o.name,
             'org_id', p.org_id, 'detail', p.detail, 'by', u.email) order by p.at desc)
    from (select * from public.platform_audit order by at desc
          limit least(greatest(p_limit, 1), 500)) p
    left join public.organizations o on o.id = p.org_id
    left join auth.users u on u.id = p.admin_id
  ), '[]'::jsonb);
end;
$$;

revoke all on function public.admin_assert() from public, anon;
revoke all on function public.admin_log(text, uuid, jsonb) from public, anon;
revoke all on function public.admin_current_licence(uuid) from public, anon, authenticated;
revoke all on function public.admin_overview() from public, anon;
revoke all on function public.admin_list_clinics(text) from public, anon;
revoke all on function public.admin_clinic_detail(uuid) from public, anon;
revoke all on function public.admin_set_licence(uuid, text, date, date, text, text, bigint, text, text)
  from public, anon;
revoke all on function public.admin_recent_log(int) from public, anon;
grant execute on function public.admin_assert() to authenticated;
grant execute on function public.admin_overview() to authenticated;
grant execute on function public.admin_list_clinics(text) to authenticated;
grant execute on function public.admin_clinic_detail(uuid) to authenticated;
grant execute on function public.admin_set_licence(uuid, text, date, date, text, text, bigint, text, text)
  to authenticated;
grant execute on function public.admin_recent_log(int) to authenticated;
grant execute on function public.admin_log(text, uuid, jsonb) to authenticated;
