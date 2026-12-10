-- specs/032 §E (round 5): a clinic-wide, doctor-level or service-rule switch of the earning mode books its effect AT
-- ONCE, like an agreement- or plan-level switch already does. Before, switching to on_invoice only showed at the
-- case's next event (a payment, a step). Additive: new functions and triggers, `set_doctor_long_mode` re-created
-- with one added call. The engine (`_case_line_target`) already replays the mode-change events of every level, so
-- re-running the sync is all that is needed; it is idempotent and books only the difference.

-- Re-sync every open case of a clinic (active agreements; plans with steps).
create or replace function public._case_resync_org(p_org uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  r record;
  v_n integer := 0;
begin
  for r in
    select s.id as schedule_id, s.treatment_plan_id as plan_id
      from public.payment_schedules s
     where s.org_id = p_org and s.status = 'active'
  loop
    v_n := v_n + public._case_sync_all(r.schedule_id, r.plan_id);
  end loop;
  for r in
    select p.id as plan_id from public.treatment_plans p
     where p.org_id = p_org and p.deleted_at is null
       and not exists (select 1 from public.payment_schedules s
                        where s.treatment_plan_id = p.id and s.status = 'active')
       and exists (select 1 from public.treatment_plan_items t where t.plan_id = p.id and t.deleted_at is null)
  loop
    v_n := v_n + public._case_sync_all(null, r.plan_id);
  end loop;
  return v_n;
end;
$$;
revoke all on function public._case_resync_org(uuid) from public, anon, authenticated;

create or replace function public._case_mode_switched()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_table_name = 'doctor_pay_plans' then
    if new.long_mode is distinct from old.long_mode then
      perform public._case_resync_org(new.org_id);
    end if;
  elsif new.earning_mode is distinct from old.earning_mode then
    perform public._case_resync_org(new.org_id);
  end if;
  return null;
end;
$$;
revoke all on function public._case_mode_switched() from public, anon, authenticated;

-- AFTER triggers named z_ so the audit row (a_earning_mode_log) is written first.
create or replace trigger z_case_mode_switched after update of long_mode on public.doctor_pay_plans
  for each row execute function public._case_mode_switched();
create or replace trigger z_case_mode_switched after update of earning_mode on public.doctor_pay_rules
  for each row execute function public._case_mode_switched();

-- The clinic default: same function as before plus the re-sync.
create or replace function public.set_doctor_long_mode(p_org uuid, p_mode text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_old text;
begin
  if p_mode is not null and p_mode not in ('on_collection', 'on_invoice', 'on_step', 'fixed_fee') then
    raise exception 'bad_row' using errcode = 'P0001', detail = 'mode';
  end if;
  if (select auth.uid()) is null or not public._may_set_earning_terms(p_org)
     or p_org not in (select public.my_org_ids()) then
    raise exception 'not_allowed' using errcode = 'P0001';
  end if;
  select o.settings ->> 'doctor_long_mode' into v_old from public.organizations o where o.id = p_org;
  if v_old is not distinct from p_mode then
    return jsonb_build_object('mode', p_mode);
  end if;
  update public.organizations o
     set settings = case when p_mode is null then o.settings - 'doctor_long_mode'
                         else o.settings || jsonb_build_object('doctor_long_mode', p_mode) end,
         updated_at = now()
   where o.id = p_org;
  insert into public.earning_mode_changes (org_id, scope, target_id, old_mode, new_mode, changed_at, changed_by)
  values (p_org, 'clinic', p_org, v_old, p_mode, clock_timestamp(), public._member_of_caller(p_org));
  perform public._case_resync_org(p_org);
  return jsonb_build_object('mode', p_mode);
end;
$$;
revoke all on function public.set_doctor_long_mode(uuid, text) from public, anon;
grant execute on function public.set_doctor_long_mode(uuid, text) to authenticated;
