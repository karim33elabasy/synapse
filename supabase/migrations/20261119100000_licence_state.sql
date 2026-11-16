-- Slice 008 (licence states), migration 1: the worked-out licence.
-- The licence is never stored. It is computed from public.subscriptions by licence_state().
-- Dart twin: LicenceRule.evaluate. Both must pass specs/008-licence-states/contracts/licence-cases.json.

-- Members no longer read subscriptions directly (it holds notes and created_by).
-- PCs receive the safe columns through PowerSync replication instead.
drop policy if exists subscriptions_select on public.subscriptions;
create policy subscriptions_select on public.subscriptions
  for select to authenticated
  using (public.is_platform_admin());

create type public.licence_result as (
  state          text,
  ends_on        date,
  grace_until    date,
  days_left      integer,
  can_write      boolean,
  can_print      boolean,
  can_export     boolean,
  pending_status text,
  has_row        boolean
);

-- Internal worker: no access check. Used by the guards and by licence_state.
create or replace function public._licence_compute(p_org uuid, p_at timestamptz)
returns public.licence_result
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_today   date := public._clinic_date(p_org, p_at);
  v_row     record;
  v_next    record;
  v_res     public.licence_result;
  v_grace   date;
begin
  -- Winner today. A suspended or expired row counts from the clinic day after it was recorded.
  select s.id, s.status, s.ends_on into v_row
  from public.subscriptions s
  where s.org_id = p_org
    and s.starts_on <= v_today
    and (s.status not in ('suspended', 'expired')
         or public._clinic_date(p_org, s.created_at) < v_today)
  order by s.created_at desc, s.id desc
  limit 1;

  if not found then
    v_res.state := 'active';
    v_res.has_row := false;
  else
    v_res.has_row := true;
    v_res.ends_on := v_row.ends_on;
    if v_row.status = 'suspended' then
      v_res.state := 'suspended';
    elsif v_row.status = 'expired' then
      v_res.state := 'expired';
    elsif v_row.status = 'grace' then
      if v_today <= v_row.ends_on then
        v_res.state := 'grace';
        v_res.grace_until := v_row.ends_on;
      else
        v_res.state := 'expired';
      end if;
    elsif v_today <= v_row.ends_on then
      v_res.state := v_row.status;
      v_res.days_left := v_row.ends_on - v_today;
    elsif v_today <= v_row.ends_on + 7 then
      v_res.state := 'grace';
      v_res.grace_until := v_row.ends_on + 7;
    else
      v_res.state := 'expired';
    end if;
    if v_res.state = 'grace' then
      v_res.days_left := v_res.grace_until - v_today;
    end if;
  end if;

  v_res.can_write := v_res.state in ('trial', 'active', 'grace');
  v_res.can_print := v_res.state <> 'suspended';
  v_res.can_export := true;

  -- Pending: a different suspended or expired row that will win from tomorrow.
  select s.id, s.status into v_next
  from public.subscriptions s
  where s.org_id = p_org
    and s.starts_on <= v_today + 1
    and (s.status not in ('suspended', 'expired')
         or public._clinic_date(p_org, s.created_at) < v_today + 1)
  order by s.created_at desc, s.id desc
  limit 1;
  if found and v_next.status in ('suspended', 'expired')
     and (v_row.id is null or v_next.id <> v_row.id) then
    v_res.pending_status := v_next.status;
  end if;

  return v_res;
end;
$$;

create or replace function public.licence_state(p_org uuid, p_at timestamptz default now())
returns public.licence_result
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if p_org not in (select public.my_org_ids()) and not public.is_platform_admin() then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  return public._licence_compute(p_org, p_at);
end;
$$;

create or replace function public._licence_judged_at(p_device_ts timestamptz)
returns timestamptz
language sql
stable
set search_path = ''
as $$
  select case when p_device_ts is null or p_device_ts < now() - interval '14 days'
              then now() else least(p_device_ts, now()) end
$$;

create or replace function public._licence_can_write(p_org uuid, p_device_ts timestamptz default null)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select (public._licence_compute(p_org, public._licence_judged_at(p_device_ts))).can_write
$$;

create or replace function public._licence_assert_write(p_org uuid, p_device_ts timestamptz default null)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_res public.licence_result;
begin
  v_res := public._licence_compute(p_org, public._licence_judged_at(p_device_ts));
  if not v_res.can_write then
    raise exception 'licence_ended' using errcode = 'P0001', hint = v_res.state;
  end if;
end;
$$;

revoke all on function public._licence_compute(uuid, timestamptz) from public, anon, authenticated;
revoke all on function public._licence_judged_at(timestamptz) from public, anon, authenticated;
revoke all on function public._licence_can_write(uuid, timestamptz) from public, anon;
-- Policies run as the caller, so the boolean twin is callable. It only answers can_write.
grant execute on function public._licence_can_write(uuid, timestamptz) to authenticated;
revoke all on function public._licence_assert_write(uuid, timestamptz) from public, anon, authenticated;
revoke all on function public.licence_state(uuid, timestamptz) from public, anon;
grant execute on function public.licence_state(uuid, timestamptz) to authenticated;
