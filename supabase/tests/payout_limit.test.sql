-- Review C item 20: reception and cashier presets pay doctors up to 2,000 (200000 minor) without review;
-- other presets are unchanged. Run after 20270210100500_reception_payout_limit.
begin;
select plan(4);
select is((public.role_template_limits('receptionist') ->> 'max_doctor_payout_minor')::int, 200000, '1: receptionist preset');
select is((public.role_template_limits('cashier') ->> 'max_doctor_payout_minor')::int, 200000, '2: cashier preset');
select is((public.role_template_limits('accountant') ->> 'max_doctor_payout_minor')::int, 0, '3: accountant unchanged');
select is((select count(*)::int from public.roles where is_system and key in ('receptionist', 'cashier')
            and deleted_at is null and coalesce(nullif(limits ->> 'max_doctor_payout_minor', '')::bigint, 0) = 0), 0,
  '4: no live reception/cashier role is left without a payout limit');
select * from finish();
rollback;
