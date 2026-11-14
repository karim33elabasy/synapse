-- Admin console, cash days (specs/006 contracts/admin-contract.md): the clinics list gains days_left_open and the
-- billing health gains a cash block. Counts only: never amounts or patients.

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
             public.admin_current_licence(o.id) as licence,
             greatest((select max(i.server_received_at) from public.invoices i where i.org_id = o.id),
                      (select max(p.server_received_at) from public.payments p where p.org_id = o.id)) as last_money_at,
             (select count(*) from public.review_flags f where f.org_id = o.id and f.status = 'open') as review_open,
             (select count(*) from public.cash_days d where d.org_id = o.id
                and d.opened_at < now() - interval '24 hours'
                and not exists (select 1 from public.cash_day_closings c where c.cash_day_id = d.id)) as days_left_open
      from public.organizations o
      where v_q is null or lower(o.name) like '%' || v_q || '%'
    ) c
  ), '[]'::jsonb);
end;
$$;

create or replace function public.admin_money_health(p_org uuid)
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
    'counts', jsonb_build_object(
      'invoices_7d', (select count(*) from public.invoices where org_id = p_org and server_received_at > now() - interval '7 days'),
      'invoices_30d', (select count(*) from public.invoices where org_id = p_org and server_received_at > now() - interval '30 days'),
      'payments_7d', (select count(*) from public.payments where org_id = p_org and server_received_at > now() - interval '7 days'),
      'payments_30d', (select count(*) from public.payments where org_id = p_org and server_received_at > now() - interval '30 days'),
      'voids_30d', (select count(*) from public.invoice_voids where org_id = p_org and server_received_at > now() - interval '30 days'),
      'refunds_30d', (select count(*) from public.payments where org_id = p_org and kind = 'refund' and server_received_at > now() - interval '30 days'),
      'deposits_30d', (select count(*) from public.payments where org_id = p_org and kind = 'deposit' and server_received_at > now() - interval '30 days')),
    'review', jsonb_build_object(
      'open', (select count(*) from public.review_flags where org_id = p_org and status = 'open'),
      'by_rule', coalesce((select jsonb_object_agg(rule, n) from (
          select rule, count(*) as n from public.review_flags
          where org_id = p_org and status = 'open' group by rule) r), '{}'::jsonb)),
    'numbering', jsonb_build_object('duplicates', (select count(*) from public.v_money_numbers_check where org_id = p_org)),
    'money_issues_open', 0,
    'settings', (select jsonb_build_object(
        'fee_due', coalesce(o.settings -> 'money' ->> 'fee_due', 'on_visit'),
        'paper', coalesce(o.settings -> 'money' ->> 'paper', 'A5'),
        'round_minor', coalesce((o.settings -> 'money' ->> 'round_minor')::int, 100),
        'methods', coalesce((select jsonb_agg(jsonb_build_object('code', m.code, 'kind', m.kind, 'is_active', m.is_active) order by m.sort)
                             from public.payment_methods m where m.org_id = p_org and m.deleted_at is null), '[]'::jsonb))
      from public.organizations o where o.id = p_org),
    'last_money_at', greatest(
      (select max(server_received_at) from public.invoices where org_id = p_org),
      (select max(server_received_at) from public.payments where org_id = p_org)),
    'licence_flags_30d', (select count(*) from public.review_flags
                          where org_id = p_org and rule = 'licence_expired' and created_at > now() - interval '30 days'),
    'cash', jsonb_build_object(
      'open_over_24h', (select count(*) from public.cash_days d where d.org_id = p_org
                         and d.opened_at < now() - interval '24 hours'
                         and not exists (select 1 from public.cash_day_closings c where c.cash_day_id = d.id)),
      'closings_30d', (select count(*) from public.cash_day_closings where org_id = p_org
                        and server_received_at > now() - interval '30 days'),
      'differences_over_threshold_30d', (select count(*) from public.review_flags
                        where org_id = p_org and rule = 'cash_difference' and created_at > now() - interval '30 days'),
      'late_entries_30d', (select count(*) from public.review_flags
                        where org_id = p_org and rule = 'late_entry' and created_at > now() - interval '30 days')));
  perform public.admin_log('money_health_viewed', p_org, '{}'::jsonb);
  return v_result;
end;
$$;

revoke all on function public.admin_money_health(uuid) from public, anon;
grant execute on function public.admin_money_health(uuid) to authenticated;
