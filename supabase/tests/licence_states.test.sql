-- licence_states: slice 008 server checks (server-contract "pgTAP").
-- 1-2 generated from contracts/licence-cases.json; 12 RLS; 15 cross-org.
-- Checks 3-11 and 14 are T052; 13 is T062.
begin;
select plan(72);

create temp table fx (k text primary key, v uuid);
grant all on fx to public;

insert into auth.users (id, email) values
  ('a0000000-0000-4000-8000-00000000000a', 'pgtap.a@staff.synapse.invalid'),
  ('b0000000-0000-4000-8000-00000000000b', 'pgtap.b@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'orgA', public.create_clinic('Clinic A', '[{"name":"Main","code":"AA"}]'::jsonb,
  'a0000000-0000-4000-8000-00000000000a', 'Owner A', 'pgtap.a');
insert into fx select 'orgB', public.create_clinic('Clinic B', '[{"name":"Main","code":"BB"}]'::jsonb,
  'b0000000-0000-4000-8000-00000000000b', 'Owner B', 'pgtap.b');
reset request.jwt.claims;

-- BEGIN GENERATED CASES
-- Do not edit by hand: dart run tool/gen_licence_cases.dart
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
-- case no-row
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-16T10:00:00Z'::timestamptz)), '{"state":"active","ends_on":null,"grace_until":null,"days_left":null,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":false}'::jsonb, 'no-row');
-- case active-mid
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2026-01-01', '2026-12-31', 'a0000000-0000-4000-8000-00000000000a', '2026-01-01T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-16T10:00:00Z'::timestamptz)), '{"state":"active","ends_on":"2026-12-31","grace_until":null,"days_left":45,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'active-mid');
-- case trial-mid
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'trial', '2026-11-01', '2026-11-30', 'a0000000-0000-4000-8000-00000000000a', '2026-11-01T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-16T10:00:00Z'::timestamptz)), '{"state":"trial","ends_on":"2026-11-30","grace_until":null,"days_left":14,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'trial-mid');
-- case active-last-day
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2025-11-17', '2026-11-16', 'a0000000-0000-4000-8000-00000000000a', '2025-11-17T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-16T10:00:00Z'::timestamptz)), '{"state":"active","ends_on":"2026-11-16","grace_until":null,"days_left":0,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'active-last-day');
-- case grace-day-1
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2025-11-16', '2026-11-15', 'a0000000-0000-4000-8000-00000000000a', '2025-11-16T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-16T10:00:00Z'::timestamptz)), '{"state":"grace","ends_on":"2026-11-15","grace_until":"2026-11-22","days_left":6,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'grace-day-1');
-- case grace-last-day
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2025-11-10', '2026-11-09', 'a0000000-0000-4000-8000-00000000000a', '2025-11-10T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-16T10:00:00Z'::timestamptz)), '{"state":"grace","ends_on":"2026-11-09","grace_until":"2026-11-16","days_left":0,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'grace-last-day');
-- case expired-after-grace
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2025-11-10', '2026-11-09', 'a0000000-0000-4000-8000-00000000000a', '2025-11-10T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-17T10:00:00Z'::timestamptz)), '{"state":"expired","ends_on":"2026-11-09","grace_until":null,"days_left":null,"can_write":false,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'expired-after-grace');
-- case trial-grace
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'trial', '2026-10-27', '2026-11-10', 'a0000000-0000-4000-8000-00000000000a', '2026-10-27T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-16T10:00:00Z'::timestamptz)), '{"state":"grace","ends_on":"2026-11-10","grace_until":"2026-11-17","days_left":1,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'trial-grace');
-- case hand-grace-last-day
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2026-01-01', '2026-12-31', 'a0000000-0000-4000-8000-00000000000a', '2026-01-01T08:00:00Z'::timestamptz from fx where k = 'orgA';
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'grace', '2026-11-10', '2026-11-18', 'a0000000-0000-4000-8000-00000000000a', '2026-11-10T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-18T10:00:00Z'::timestamptz)), '{"state":"grace","ends_on":"2026-11-18","grace_until":"2026-11-18","days_left":0,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'hand-grace-last-day');
-- case hand-grace-over
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2026-01-01', '2026-12-31', 'a0000000-0000-4000-8000-00000000000a', '2026-01-01T08:00:00Z'::timestamptz from fx where k = 'orgA';
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'grace', '2026-11-10', '2026-11-18', 'a0000000-0000-4000-8000-00000000000a', '2026-11-10T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-19T10:00:00Z'::timestamptz)), '{"state":"expired","ends_on":"2026-11-18","grace_until":null,"days_left":null,"can_write":false,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'hand-grace-over');
-- case hand-expired
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2026-01-01', '2026-12-31', 'a0000000-0000-4000-8000-00000000000a', '2026-01-01T08:00:00Z'::timestamptz from fx where k = 'orgA';
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'expired', '2026-11-10', '2026-11-10', 'a0000000-0000-4000-8000-00000000000a', '2026-11-10T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-16T10:00:00Z'::timestamptz)), '{"state":"expired","ends_on":"2026-11-10","grace_until":null,"days_left":null,"can_write":false,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'hand-expired');
-- case hand-expired-today
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2026-01-01', '2026-12-31', 'a0000000-0000-4000-8000-00000000000a', '2026-01-01T08:00:00Z'::timestamptz from fx where k = 'orgA';
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'expired', '2026-11-16', '2026-11-16', 'a0000000-0000-4000-8000-00000000000a', '2026-11-16T09:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-16T15:00:00Z'::timestamptz)), '{"state":"active","ends_on":"2026-12-31","grace_until":null,"days_left":45,"can_write":true,"can_print":true,"can_export":true,"pending_status":"expired","has_row":true}'::jsonb, 'hand-expired-today');
-- case hand-expired-tomorrow
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2026-01-01', '2026-12-31', 'a0000000-0000-4000-8000-00000000000a', '2026-01-01T08:00:00Z'::timestamptz from fx where k = 'orgA';
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'expired', '2026-11-16', '2026-11-16', 'a0000000-0000-4000-8000-00000000000a', '2026-11-16T09:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-17T03:00:00Z'::timestamptz)), '{"state":"expired","ends_on":"2026-11-16","grace_until":null,"days_left":null,"can_write":false,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'hand-expired-tomorrow');
-- case suspended-same-day
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2026-01-01', '2026-12-31', 'a0000000-0000-4000-8000-00000000000a', '2026-01-01T08:00:00Z'::timestamptz from fx where k = 'orgA';
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'suspended', '2026-11-16', '2026-12-31', 'a0000000-0000-4000-8000-00000000000a', '2026-11-16T10:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-16T15:00:00Z'::timestamptz)), '{"state":"active","ends_on":"2026-12-31","grace_until":null,"days_left":45,"can_write":true,"can_print":true,"can_export":true,"pending_status":"suspended","has_row":true}'::jsonb, 'suspended-same-day');
-- case suspended-before-day-change
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2026-01-01', '2026-12-31', 'a0000000-0000-4000-8000-00000000000a', '2026-01-01T08:00:00Z'::timestamptz from fx where k = 'orgA';
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'suspended', '2026-11-16', '2026-12-31', 'a0000000-0000-4000-8000-00000000000a', '2026-11-16T10:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-17T01:00:00Z'::timestamptz)), '{"state":"active","ends_on":"2026-12-31","grace_until":null,"days_left":45,"can_write":true,"can_print":true,"can_export":true,"pending_status":"suspended","has_row":true}'::jsonb, 'suspended-before-day-change');
-- case next-day
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2026-01-01', '2026-12-31', 'a0000000-0000-4000-8000-00000000000a', '2026-01-01T08:00:00Z'::timestamptz from fx where k = 'orgA';
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'suspended', '2026-11-16', '2026-12-31', 'a0000000-0000-4000-8000-00000000000a', '2026-11-16T10:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-17T03:00:00Z'::timestamptz)), '{"state":"suspended","ends_on":"2026-12-31","grace_until":null,"days_left":null,"can_write":false,"can_print":false,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'next-day');
-- case suspended-starts-tomorrow
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2026-01-01', '2026-12-31', 'a0000000-0000-4000-8000-00000000000a', '2026-01-01T08:00:00Z'::timestamptz from fx where k = 'orgA';
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'suspended', '2026-11-17', '2026-12-31', 'a0000000-0000-4000-8000-00000000000a', '2026-11-10T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-16T10:00:00Z'::timestamptz)), '{"state":"active","ends_on":"2026-12-31","grace_until":null,"days_left":45,"can_write":true,"can_print":true,"can_export":true,"pending_status":"suspended","has_row":true}'::jsonb, 'suspended-starts-tomorrow');
-- case unsuspend-now
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2026-01-01', '2026-12-31', 'a0000000-0000-4000-8000-00000000000a', '2026-01-01T08:00:00Z'::timestamptz from fx where k = 'orgA';
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'suspended', '2026-11-10', '2026-12-31', 'a0000000-0000-4000-8000-00000000000a', '2026-11-10T08:00:00Z'::timestamptz from fx where k = 'orgA';
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2026-11-16', '2026-12-31', 'a0000000-0000-4000-8000-00000000000a', '2026-11-16T09:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-16T10:00:00Z'::timestamptz)), '{"state":"active","ends_on":"2026-12-31","grace_until":null,"days_left":45,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'unsuspend-now');
-- case expired-before-renewal
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2025-11-01', '2026-10-31', 'a0000000-0000-4000-8000-00000000000a', '2025-11-01T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-16T08:00:00Z'::timestamptz)), '{"state":"expired","ends_on":"2026-10-31","grace_until":null,"days_left":null,"can_write":false,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'expired-before-renewal');
-- case renewal-after-expiry
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2025-11-01', '2026-10-31', 'a0000000-0000-4000-8000-00000000000a', '2025-11-01T08:00:00Z'::timestamptz from fx where k = 'orgA';
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2026-11-16', '2027-11-15', 'a0000000-0000-4000-8000-00000000000a', '2026-11-16T09:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-16T10:00:00Z'::timestamptz)), '{"state":"active","ends_on":"2027-11-15","grace_until":null,"days_left":364,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'renewal-after-expiry');
-- case future-period-before-start
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2025-11-01', '2026-10-31', 'a0000000-0000-4000-8000-00000000000a', '2025-11-01T08:00:00Z'::timestamptz from fx where k = 'orgA';
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2026-11-20', '2027-11-19', 'a0000000-0000-4000-8000-00000000000a', '2026-11-10T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-16T10:00:00Z'::timestamptz)), '{"state":"expired","ends_on":"2026-10-31","grace_until":null,"days_left":null,"can_write":false,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'future-period-before-start');
-- case future-period-starts
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2025-11-01', '2026-10-31', 'a0000000-0000-4000-8000-00000000000a', '2025-11-01T08:00:00Z'::timestamptz from fx where k = 'orgA';
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2026-11-20', '2027-11-19', 'a0000000-0000-4000-8000-00000000000a', '2026-11-10T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-20T10:00:00Z'::timestamptz)), '{"state":"active","ends_on":"2027-11-19","grace_until":null,"days_left":364,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'future-period-starts');
-- case renewal-ahead-of-end
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2025-12-01', '2026-11-30', 'a0000000-0000-4000-8000-00000000000a', '2025-12-01T08:00:00Z'::timestamptz from fx where k = 'orgA';
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2026-12-01', '2027-11-30', 'a0000000-0000-4000-8000-00000000000a', '2026-11-10T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-16T10:00:00Z'::timestamptz)), '{"state":"active","ends_on":"2026-11-30","grace_until":null,"days_left":14,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'renewal-ahead-of-end');
-- case tie-by-id
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (id, org_id, status, starts_on, ends_on, created_by, created_at) select '00000000-0000-0000-0000-00000000000a', v, 'active', '2026-01-01', '2026-12-31', 'a0000000-0000-4000-8000-00000000000a', '2026-11-01T08:00:00Z'::timestamptz from fx where k = 'orgA';
insert into public.subscriptions (id, org_id, status, starts_on, ends_on, created_by, created_at) select '00000000-0000-0000-0000-00000000000b', v, 'trial', '2026-11-01', '2026-11-20', 'a0000000-0000-4000-8000-00000000000a', '2026-11-01T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-16T10:00:00Z'::timestamptz)), '{"state":"trial","ends_on":"2026-11-20","grace_until":null,"days_left":4,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'tie-by-id');
-- case dst-start-before
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2025-04-24', '2026-04-23', 'a0000000-0000-4000-8000-00000000000a', '2025-04-24T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-04-24T00:30:00Z'::timestamptz)), '{"state":"active","ends_on":"2026-04-23","grace_until":null,"days_left":0,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'dst-start-before');
-- case dst-start-after
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2025-04-24', '2026-04-23', 'a0000000-0000-4000-8000-00000000000a', '2025-04-24T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-04-24T01:30:00Z'::timestamptz)), '{"state":"grace","ends_on":"2026-04-23","grace_until":"2026-04-30","days_left":6,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'dst-start-after');
-- case dst-end-before
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2025-10-30', '2026-10-29', 'a0000000-0000-4000-8000-00000000000a', '2025-10-30T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-10-30T01:30:00Z'::timestamptz)), '{"state":"active","ends_on":"2026-10-29","grace_until":null,"days_left":0,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'dst-end-before');
-- case dst-end-after
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2025-10-30', '2026-10-29', 'a0000000-0000-4000-8000-00000000000a', '2025-10-30T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-10-30T02:30:00Z'::timestamptz)), '{"state":"grace","ends_on":"2026-10-29","grace_until":"2026-11-05","days_left":6,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'dst-end-after');
-- case night-shift
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2025-11-21', '2026-11-20', 'a0000000-0000-4000-8000-00000000000a', '2025-11-21T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-20T23:30:00Z'::timestamptz)), '{"state":"active","ends_on":"2026-11-20","grace_until":null,"days_left":0,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'night-shift');
-- case weekend-end
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2025-11-21', '2026-11-20', 'a0000000-0000-4000-8000-00000000000a', '2025-11-21T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-21T02:30:00Z'::timestamptz)), '{"state":"grace","ends_on":"2026-11-20","grace_until":"2026-11-27","days_left":6,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'weekend-end');
-- case tz-riyadh
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Asia/Riyadh', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2025-11-21', '2026-11-20', 'a0000000-0000-4000-8000-00000000000a', '2025-11-21T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-21T01:30:00Z'::timestamptz)), '{"state":"grace","ends_on":"2026-11-20","grace_until":"2026-11-27","days_left":6,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'tz-riyadh');
-- case tz-cairo-same-moment
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2025-11-21', '2026-11-20', 'a0000000-0000-4000-8000-00000000000a', '2025-11-21T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-21T01:30:00Z'::timestamptz)), '{"state":"active","ends_on":"2026-11-20","grace_until":null,"days_left":0,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'tz-cairo-same-moment');
-- case tz-dubai
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Asia/Dubai', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2025-11-21', '2026-11-20', 'a0000000-0000-4000-8000-00000000000a', '2025-11-21T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-21T00:30:00Z'::timestamptz)), '{"state":"grace","ends_on":"2026-11-20","grace_until":"2026-11-27","days_left":6,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'tz-dubai');
-- case tz-day-change-midnight
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 0)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2025-11-21', '2026-11-20', 'a0000000-0000-4000-8000-00000000000a', '2025-11-21T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-20T22:30:00Z'::timestamptz)), '{"state":"grace","ends_on":"2026-11-20","grace_until":"2026-11-27","days_left":6,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'tz-day-change-midnight');
-- case expired-set-after-midnight
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2026-01-01', '2026-12-31', 'a0000000-0000-4000-8000-00000000000a', '2026-01-01T08:00:00Z'::timestamptz from fx where k = 'orgA';
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'expired', '2026-11-16', '2026-11-16', 'a0000000-0000-4000-8000-00000000000a', '2026-11-16T23:30:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-17T01:00:00Z'::timestamptz)), '{"state":"active","ends_on":"2026-12-31","grace_until":null,"days_left":45,"can_write":true,"can_print":true,"can_export":true,"pending_status":"expired","has_row":true}'::jsonb, 'expired-set-after-midnight');
-- case expired-set-after-midnight-counts
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2026-01-01', '2026-12-31', 'a0000000-0000-4000-8000-00000000000a', '2026-01-01T08:00:00Z'::timestamptz from fx where k = 'orgA';
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'expired', '2026-11-16', '2026-11-16', 'a0000000-0000-4000-8000-00000000000a', '2026-11-16T23:30:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-11-17T02:30:00Z'::timestamptz)), '{"state":"expired","ends_on":"2026-11-16","grace_until":null,"days_left":null,"can_write":false,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'expired-set-after-midnight-counts');
-- case tz-casablanca-ramadan
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Casablanca', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2025-03-02', '2026-03-01', 'a0000000-0000-4000-8000-00000000000a', '2025-03-02T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-03-02T03:30:00Z'::timestamptz)), '{"state":"active","ends_on":"2026-03-01","grace_until":null,"days_left":0,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'tz-casablanca-ramadan');
-- case tz-amman
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Asia/Amman', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2025-01-15', '2026-01-14', 'a0000000-0000-4000-8000-00000000000a', '2025-01-15T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-01-15T01:30:00Z'::timestamptz)), '{"state":"grace","ends_on":"2026-01-14","grace_until":"2026-01-21","days_left":6,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'tz-amman');
-- case tz-beirut-summer
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Asia/Beirut', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2025-07-01', '2026-06-30', 'a0000000-0000-4000-8000-00000000000a', '2025-07-01T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2026-07-01T00:30:00Z'::timestamptz)), '{"state":"active","ends_on":"2026-06-30","grace_until":null,"days_left":0,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'tz-beirut-summer');
-- case leap-day
delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');
update public.organizations set timezone = 'Africa/Cairo', settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', 4)) where id = (select v from fx where k = 'orgA');
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at) select v, 'active', '2027-03-01', '2028-02-28', 'a0000000-0000-4000-8000-00000000000a', '2027-03-01T08:00:00Z'::timestamptz from fx where k = 'orgA';
select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), '2028-02-29T10:00:00Z'::timestamptz)), '{"state":"grace","ends_on":"2028-02-28","grace_until":"2028-03-06","days_left":6,"can_write":true,"can_print":true,"can_export":true,"pending_status":null,"has_row":true}'::jsonb, 'leap-day');
select is(public._licence_judged_at(null), now() - interval '0 seconds', 'judged rollback-none');
select is(public._licence_judged_at(now() - interval '262800 seconds'), now() - interval '262800 seconds', 'judged rollback-recent');
select is(public._licence_judged_at(now() - interval '1209600 seconds'), now() - interval '1209600 seconds', 'judged rollback-14-days');
select is(public._licence_judged_at(now() - interval '1728000 seconds'), now() - interval '0 seconds', 'judged rollback-too-old');
select is(public._licence_judged_at(now() - interval '-172800 seconds'), now() - interval '0 seconds', 'judged rollback-future');
-- END GENERATED CASES

-- 12: a clinic member cannot read the subscriptions table (notes, created_by stay private)
insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, notes)
select v, 'active', '2026-01-01', '2026-12-31', 'a0000000-0000-4000-8000-00000000000a', 'private note'
from fx where k = 'orgA';
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';
set local role authenticated;
select is((select count(*)::int from public.subscriptions), 0, '12a member reads no subscription rows');
select is((select count(*)::int from public.platform_settings where key = 'licence_contact'), 1,
  '12b member reads the licence contact');
select throws_ok($$insert into public.platform_settings (key, value) values ('x', '{}'::jsonb)$$,
  '42501', null, '12c member cannot write platform settings');
create or replace function pg_temp._t_upd() returns int language plpgsql as $f$
declare n int;
begin
  update public.platform_settings set value = '{}'::jsonb where key = 'licence_contact';
  get diagnostics n = row_count;
  return n;
end $f$;
select is(pg_temp._t_upd(), 0, '12d member cannot change the contact');

-- 15: another clinic's state is refused
select throws_ok(format($f$select public.licence_state(%L::uuid, now())$f$, (select v from fx where k = 'orgB')),
  'P0001', 'not_allowed', '15 cross-clinic licence_state is refused');
reset role;

-- ---- 3-11 and 14: the server write guards (T052). Set up as the superuser. ----
insert into fx select 'ownerA', id from public.members where sign_in_name = 'pgtap.a';
insert into fx select 'branchA', id from public.branches where org_id = (select v from fx where k = 'orgA');
insert into fx select 'roleA', id from public.roles where org_id = (select v from fx where k = 'orgA') limit 1;
insert into public.contacts (id, org_id, code, full_name, phone_e164, created_by, updated_by)
select 'c0000000-0000-4000-8000-00000000000a', (select v from fx where k = 'orgA'), 'AA-A-1', 'Patient A',
       '+201000000001', (select v from fx where k = 'ownerA'), (select v from fx where k = 'ownerA');

-- Puts clinic A in a licence state (security definer: callable while the role is authenticated).
create function public._t_lic(p_state text) returns void
language plpgsql security definer set search_path = '' as $$
declare v_org uuid := (select v from fx where k = 'orgA'); v_by uuid := 'a0000000-0000-4000-8000-00000000000a';
begin
  delete from public.subscriptions where org_id = v_org;
  if p_state = 'expired' then
    insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at)
    values (v_org, 'active', current_date - 400, current_date - 30, v_by, now() - interval '400 days');
  elsif p_state = 'grace' then
    insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at)
    values (v_org, 'active', current_date - 400, current_date - 2, v_by, now() - interval '400 days');
  elsif p_state = 'old_active' then
    insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at)
    values (v_org, 'active', current_date - 60, current_date - 12, v_by, now() - interval '60 days');
  else
    insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at)
    values (v_org, 'active', current_date - 100, current_date + 300, v_by, now() - interval '100 days');
    if p_state = 'suspended' then
      insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at)
      values (v_org, 'suspended', current_date - 5, current_date + 300, v_by, now() - interval '5 days');
    elsif p_state = 'suspending_today' then
      insert into public.subscriptions (org_id, status, starts_on, ends_on, created_by, created_at)
      values (v_org, 'suspended', current_date, current_date + 300, v_by, now());
    end if;
  end if;
end $$;
grant execute on function public._t_lic(text) to public;

create function public._t_dept(p_id uuid) returns jsonb language sql stable as $$
  select jsonb_build_object('org_id', (select v from fx where k = 'orgA'), 'name', 'Dept ' || left(p_id::text, 4),
    'color_index', 3, 'is_active', true, 'updated_by', (select v from fx where k = 'ownerA'))
$$;
grant execute on function public._t_dept(uuid) to public;

create function public._t_inv2(p_id uuid, p_num text) returns jsonb language sql stable as $$
  select jsonb_build_object('id', p_id, 'org_id', (select v from fx where k = 'orgA'), 'number', p_num,
    'contact_id', 'c0000000-0000-4000-8000-00000000000a', 'branch_id', (select v from fx where k = 'branchA'),
    'currency', 'EGP', 'subtotal_minor', 1000, 'line_discount_minor', 0, 'invoice_discount_minor', 0,
    'total_minor', 1000, 'line_count', 1, 'issued_at', now(),
    'issued_by', (select v from fx where k = 'ownerA'), 'created_by', (select v from fx where k = 'ownerA'),
    'updated_by', (select v from fx where k = 'ownerA'))
$$;
grant execute on function public._t_inv2(uuid, text) to public;

create function public._t_flag(p_id uuid) returns int language sql stable security definer set search_path = '' as $$
  select count(*)::int from public.review_flags where entity_id = p_id and rule = 'licence_expired'
$$;
grant execute on function public._t_flag(uuid) to public;

-- Calls the 12 clinic RPCs and counts those refused with licence_ended.
create function public._t_rpc_refused() returns int language plpgsql security definer set search_path = '' as $$
declare
  v_org uuid := (select v from fx where k = 'orgA');
  v_me uuid := (select v from fx where k = 'ownerA');
  v_role uuid := (select v from fx where k = 'roleA');
  v_flag uuid := (select id from public.review_flags where org_id = v_org limit 1);
  v_calls text[] := array[
    format('select public.save_role(%L, ''x'', ''{}''::text[], ''{}''::jsonb)', v_role),
    format('select public.copy_role(%L, gen_random_uuid(), ''x'')', v_role),
    format('select public.delete_role_reassign(%L, %L)', v_role, v_role),
    format('select public.set_member_role(%L, %L)', v_me, v_role),
    format('select public.set_role_money(%L, ''{}''::jsonb)', v_role),
    format('select public.set_clinic_rules(%L, ''{}''::jsonb)', v_org),
    format('select public.decide_review_flag(%L, ''x'', ''x'', ''x'', null)', v_flag),
    format('select public.staff_create_member(%L, %L, gen_random_uuid(), ''x'', ''x'', ''x'')', v_org, v_me),
    format('select public.staff_set_role(%L, %L, %L, ''x'')', v_org, v_me, v_me),
    format('select public.staff_set_active(%L, %L, %L, true, null)', v_org, v_me, v_me),
    format('select public.staff_set_gender(%L, %L, %L, ''male'')', v_org, v_me, v_me),
    format('select public.seed_cash_accounts(%L)', v_org)];
  v_sql text; v_n int := 0;
begin
  foreach v_sql in array v_calls loop
    begin
      execute v_sql;
    exception when others then
      if sqlerrm = 'licence_ended' then v_n := v_n + 1; else raise notice '% -> %', v_sql, sqlerrm; end if;
    end;
  end loop;
  return v_n;
end $$;
grant execute on function public._t_rpc_refused() to public;

insert into fx values ('d3', gen_random_uuid()), ('d7', gen_random_uuid()), ('d9', gen_random_uuid()),
  ('d10', gen_random_uuid()), ('d14', gen_random_uuid()), ('i6', gen_random_uuid()), ('i6s', gen_random_uuid()),
  ('i7', gen_random_uuid());

set local role authenticated;
set local request.jwt.claims to '{"sub":"a0000000-0000-4000-8000-00000000000a","role":"authenticated"}';

-- 3. merge_row in Expired is refused and writes nothing.
select public._t_lic('expired');
select throws_ok($$ select public.merge_row('departments', (select v from fx where k = 'd3'), 'PUT',
  public._t_dept((select v from fx where k = 'd3')), now()) $$, 'P0001', 'licence_ended', '3. merge_row in Expired is refused');
select is((select count(*)::int from public.departments where id = (select v from fx where k = 'd3')), 0,
  '3b. and nothing is written');

-- 4. merge_contact in Suspended is refused.
select public._t_lic('suspended');
select throws_ok($$ select public.merge_contact(gen_random_uuid(), 'PUT', jsonb_build_object(
  'org_id', (select v from fx where k = 'orgA'), 'code', 'AA-A-9', 'full_name', 'Late', 'phone_e164', '+201000000009',
  'updated_by', (select v from fx where k = 'ownerA')), now()) $$, 'P0001', 'licence_ended',
  '4. merge_contact in Suspended is refused');

-- 5. The two direct-insert tables refuse in Expired.
select public._t_lic('expired');
select throws_ok($$ insert into public.price_changes (id, org_id, item_id, scope, currency, changed_at, new_minor, updated_by)
  values (gen_random_uuid(), (select v from fx where k = 'orgA'), gen_random_uuid(), 'clinic', 'EGP', now(), 100,
          (select v from fx where k = 'ownerA')) $$, '42501', null, '5a. a price change is refused in Expired');
select throws_ok($$ insert into public.queue_moves (id, org_id, ticket_id, appointment_id, action, from_key, to_key, reason_code, moved_by, at)
  values (gen_random_uuid(), (select v from fx where k = 'orgA'), gen_random_uuid(), gen_random_uuid(), 'move', 1, 2, 'r',
          (select v from fx where k = 'ownerA'), now()) $$, '42501', null, '5b. a queue move is refused in Expired');
select public._t_lic('grace');
select is(public._licence_can_write((select v from fx where k = 'orgA'), now()), true,
  '5c. the insert-policy helper is callable by a member and says yes in Grace');
select is(public._licence_can_write(gen_random_uuid(), now()), false,
  '5d. and says no for a clinic the caller is not a member of');
select public._t_lic('expired');

-- 6. record_money keeps the row and flags it, in Expired and in Suspended.
select public.record_money('invoices', public._t_inv2((select v from fx where k = 'i6'), 'AA-A-I000901'));
select is(public._t_flag((select v from fx where k = 'i6')), 1, '6a. Expired: the invoice is flagged licence_expired');
select is((select count(*)::int from public.invoices where id = (select v from fx where k = 'i6')), 1, '6b. and it is kept');
select public._t_lic('suspended');
select public.record_money('invoices', public._t_inv2((select v from fx where k = 'i6s'), 'AA-A-I000902'));
select is(public._t_flag((select v from fx where k = 'i6s')), 1, '6c. Suspended: the invoice is flagged too');

-- 7. In Grace nothing is flagged and nothing is refused.
select public._t_lic('grace');
select lives_ok($$ select public.merge_row('departments', (select v from fx where k = 'd7'), 'PUT',
  public._t_dept((select v from fx where k = 'd7')), now()) $$, '7a. Grace: a write is accepted');
select public.record_money('invoices', public._t_inv2((select v from fx where k = 'i7'), 'AA-A-I000903'));
select is(public._t_flag((select v from fx where k = 'i7')), 0, '7b. Grace: no flag');

-- 8. In Expired, reading and the PIN still work.
select public._t_lic('expired');
select lives_ok($$ select count(*) from public.departments $$, '8a. reading still works in Expired');
select lives_ok($$ select public.set_my_pin('pbkdf2-sha256$210000$c2FsdHNhbHRzYWx0c2FsdA==$aGFzaGhhc2hoYXNoaGFzaGhhc2hoYXNoaGFzaGhhc2g=') $$, '8b. the PIN can still be set'); -- (a PIN hash must be a real pbkdf2 value: salt of 24+ characters, 44-character hash)

-- 9. A change stamped inside the active period is accepted after expiry. 10. One claiming 20 days is not.
select public._t_lic('old_active');
select lives_ok(format($f$ select public.merge_row('departments', %L, 'PUT', public._t_dept(%L), now() - interval '13 days') $f$,
  (select v from fx where k = 'd9'), (select v from fx where k = 'd9')), '9. a change from the active period is accepted');
select throws_ok(format($f$ select public.merge_row('departments', %L, 'PUT', public._t_dept(%L), now() - interval '20 days') $f$,
  (select v from fx where k = 'd10'), (select v from fx where k = 'd10')), 'P0001', 'licence_ended',
  '10. a change claiming 20 days old is judged now and refused');

-- 11. All 12 clinic RPCs refuse in Expired.
select public._t_lic('expired');
select is(public._t_rpc_refused(), 12, '11. each of the 12 clinic RPCs raises licence_ended in Expired');

-- 14. A suspension recorded mid-day: today's write is accepted, tomorrow it is refused.
select public._t_lic('suspending_today');
select lives_ok($$ select public.merge_row('departments', (select v from fx where k = 'd14'), 'PUT',
  public._t_dept((select v from fx where k = 'd14')), now()) $$, '14a. a suspension recorded today still lets today write');
select is((public.licence_state((select v from fx where k = 'orgA'), now() + interval '1 day')).can_write, false,
  '14b. the same licence refuses writing tomorrow');
reset role;
insert into auth.users (id, email) values ('f0000000-0000-4000-8000-00000000000f', 'pgtap.f@staff.synapse.invalid');
insert into public.platform_admins (user_id) values ('f0000000-0000-4000-8000-00000000000f');
set local request.jwt.claims to '{"sub":"f0000000-0000-4000-8000-00000000000f","role":"authenticated"}';
select public._t_lic('expired');
select is((select e ->> 'licence_state' from jsonb_array_elements(public.admin_list_clinics(null)) e
           where (e ->> 'id')::uuid = (select v from fx where k = 'orgA')), 'expired',
  '13a. the admin clinic list shows the worked-out state');
select is((public.admin_clinic_detail((select v from fx where k = 'orgA')) -> 'licence_state' ->> 'state'), 'expired',
  '13b. the clinic detail carries the worked-out state');
select ok((public.admin_overview() -> 'licence_counts') ? 'expired', '13c. the overview counts clinics per state');

select * from finish();
rollback;
