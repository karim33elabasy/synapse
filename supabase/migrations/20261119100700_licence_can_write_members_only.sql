-- The insert policies of price_changes and queue_moves call _licence_can_write as the caller,
-- so `authenticated` must be able to execute it (revoking it broke every such insert).
-- To keep it from answering about other clinics, it now says false for an org the caller is
-- not an active member of.
create or replace function public._licence_can_write(p_org uuid, p_device_ts timestamptz default null)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when p_org is null or not exists (select 1 from public.my_org_ids() o where o = p_org) then false
    else (public._licence_compute(p_org, public._licence_judged_at(p_device_ts))).can_write
  end
$$;

revoke all on function public._licence_can_write(uuid, timestamptz) from public, anon;
grant execute on function public._licence_can_write(uuid, timestamptz) to authenticated;
