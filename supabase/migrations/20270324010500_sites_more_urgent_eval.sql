-- Spec 024 US10: the urgent rule takes the resolved keys as an argument (`_site_urgent_eval`), so it can be checked with
-- given keys (tests: the keys cannot be stored until 20270324010300 is applied); `_site_urgent_today` resolves the keys
-- and calls it. Non-destructive: one new function; `_site_urgent_today` (added in 20270324010400) is replaced by a
-- wrapper with the same answer.

create or replace function public._site_urgent_eval(p_org uuid, p_doctor uuid, p_branch uuid, r jsonb)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_tz text;
  v_now timestamp;
  v_today date;
  v_min int;
  v_item uuid;
  v_cap int;
  v_from int;
  v_to int;
  v_used int;
  v_fee numeric;
  ds record;
  p record;
  v_lo int;
  v_hi int;
  v_pid uuid;
begin
  if p_org is null or p_doctor is null or p_branch is null
     or coalesce((r #>> '{online_urgent,v}')::boolean, false) is not true
     or coalesce(r #>> '{online_urgent_item,v}', '') !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    return null;
  end if;
  v_item := (r #>> '{online_urgent_item,v}')::uuid;
  select round(coalesce(
           (select ip.price_minor from public.item_prices ip
             where ip.org_id = p_org and ip.item_id = i.id and ip.deleted_at is null and ip.payer_id is null
               and (ip.doctor_id = p_doctor or ip.doctor_id is null) and (ip.branch_id = p_branch or ip.branch_id is null)
             order by (ip.doctor_id is not null) desc, (ip.branch_id is not null) desc
             limit 1),
           i.default_price_minor) / 100.0, 2)
    into v_fee
    from public.catalog_items i
   where i.id = v_item and i.org_id = p_org and i.is_active and i.deleted_at is null and i.kind = 'service';
  if v_fee is null or v_fee <= 0 then
    return null;
  end if;
  v_cap := greatest(coalesce((r #>> '{online_urgent_cap,v}')::int, 3), 1);
  select coalesce(nullif(o.timezone, ''), 'Africa/Cairo') into v_tz from public.organizations o where o.id = p_org;
  v_now := now() at time zone v_tz;
  v_today := v_now::date;
  v_min := extract(hour from v_now)::int * 60 + extract(minute from v_now)::int;
  if jsonb_typeof(r #> '{online_urgent_hours,v}') = 'object' then
    v_from := public._site_min(r #>> '{online_urgent_hours,v,from}');
    v_to := public._site_min(r #>> '{online_urgent_hours,v,to}');
    if v_from is null or v_to is null or v_min < v_from or v_min >= v_to then
      return null;
    end if;
  end if;

  select * into ds from public.doctor_day_status x
   where x.org_id = p_org and x.branch_id = p_branch and x.doctor_id = p_doctor and x.date = v_today and x.deleted_at is null
   limit 1;
  if ds.id is not null and (ds.status = 'closed' or (ds.status = 'absent' and ds.from_min is null)) then
    return null;
  end if;
  if exists (select 1 from public.doctor_absences a
              where a.org_id = p_org and a.doctor_id = p_doctor and a.deleted_at is null and a.state = 'open'
                and a.kind = 'absence' and v_today between a.from_date and a.to_date
                and a.from_min is null and a.period_id is null
                and (jsonb_typeof(a.branch_ids) is distinct from 'array' or jsonb_array_length(a.branch_ids) = 0
                     or a.branch_ids ? p_branch::text)) then
    return null;
  end if;
  for p in select * from public._site_periods(p_org, p_doctor, p_branch, v_today) loop
    v_lo := p.s;
    v_hi := p.e;
    if ds.id is not null then
      if ds.start_min is not null then v_lo := greatest(v_lo, ds.start_min::int); end if;
      if ds.ends_min is not null then v_hi := least(v_hi, ds.ends_min::int); end if;
      if ds.status = 'leaves_at' and public._site_min(ds.leaves_at) is not null then
        v_hi := least(v_hi, public._site_min(ds.leaves_at));
      end if;
    end if;
    if v_to is not null then v_hi := least(v_hi, v_to); end if;
    continue when v_hi < v_min + 15;
    continue when exists (select 1 from public.doctor_absences a
                           where a.org_id = p_org and a.doctor_id = p_doctor and a.deleted_at is null
                             and a.state = 'open' and a.kind = 'absence' and a.period_id = p.id
                             and v_today between a.from_date and a.to_date);
    v_pid := p.id;
    exit;
  end loop;
  if v_pid is null then
    return null;
  end if;
  select count(*) into v_used from public.appointments a
   where a.org_id = p_org and coalesce(a.covered_for_doctor_id, a.doctor_id) = p_doctor and a.branch_id = p_branch
     and a.date = v_today and a.kind = 'urgent' and a.source = 'website' and a.deleted_at is null
     and a.status <> 'cancelled';
  if v_used >= v_cap then
    return null;
  end if;
  return jsonb_build_object('item_id', v_item, 'period_id', v_pid, 's', v_lo, 'e', v_hi, 'fee', v_fee,
                            'left', v_cap - v_used, 'until', public._site_hhmm(v_hi));
end;
$$;

create or replace function public._site_urgent_today(p_org uuid, p_doctor uuid, p_branch uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select public._site_urgent_eval(p_org, p_doctor, p_branch, public._resolve_booking_policy(p_org, p_branch, p_doctor))
$$;

revoke all on function public._site_urgent_eval(uuid, uuid, uuid, jsonb) from public, anon, authenticated;
revoke all on function public._site_urgent_today(uuid, uuid, uuid) from public, anon, authenticated;
