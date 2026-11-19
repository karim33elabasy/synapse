-- Slice 013 T072: guided steps. Ticks stay inside the clinic and the member's branches, a required
-- step is never skipped, one row per tick, the Help switch follows the account, and the clinic's
-- guide settings are checked.
begin;
select plan(9);
create temp table fx (k text primary key, v uuid);
grant all on fx to public;
create function pg_temp.f(p text) returns uuid language sql as $$ select v from fx where k = p $$;
grant execute on function pg_temp.f(text) to public;

insert into auth.users (id, email) values
  ('c3000000-0000-4000-8000-0000000000c3', 'guide.c@staff.synapse.invalid'),
  ('d3000000-0000-4000-8000-0000000000d3', 'guide.d@staff.synapse.invalid');

set local request.jwt.claims to '{"role":"service_role"}';
insert into fx select 'org', public.create_clinic('Guide C', '[{"name":"Main","code":"GC"}]'::jsonb,
  'c3000000-0000-4000-8000-0000000000c3', 'Owner C', 'guide.c');
insert into fx select 'orgD', public.create_clinic('Guide D', '[{"name":"Main","code":"GD"}]'::jsonb,
  'd3000000-0000-4000-8000-0000000000d3', 'Owner D', 'guide.d');
reset request.jwt.claims;
insert into fx select 'br', id from public.branches where org_id = pg_temp.f('org');
insert into fx select 'brD', id from public.branches where org_id = pg_temp.f('orgD');
insert into fx values ('m1', gen_random_uuid());

set local role authenticated;
set local request.jwt.claims to '{"sub":"c3000000-0000-4000-8000-0000000000c3","role":"authenticated"}';

select lives_ok($$select public.merge_row('guide_marks', pg_temp.f('m1'), 'PUT', jsonb_build_object(
  'org_id', pg_temp.f('org'), 'branch_id', pg_temp.f('br'), 'flow', 'patient_arrived', 'step', 'confirm_phone',
  'subject_kind', 'ticket', 'subject_id', 't1', 'state', 'done'), now())$$, '1: a member ticks a step');
select lives_ok($$select public.merge_row('guide_marks', pg_temp.f('m1'), 'PUT', jsonb_build_object(
  'org_id', pg_temp.f('org'), 'branch_id', pg_temp.f('br'), 'flow', 'patient_arrived', 'step', 'confirm_phone',
  'subject_kind', 'ticket', 'subject_id', 't1', 'state', 'done'), now())$$, '2: the same tick again');
select is((select count(*)::int from public.guide_marks where id = pg_temp.f('m1')), 1, '3: one row per tick');
select throws_ok($$select public.merge_row('guide_marks', gen_random_uuid(), 'PUT', jsonb_build_object(
  'org_id', pg_temp.f('org'), 'branch_id', pg_temp.f('br'), 'flow', 'day_end', 'step', 'close_day',
  'subject_kind', 'cash_day', 'subject_id', 'd1', 'state', 'skipped'), now())$$, 'P0001', 'invalid_value',
  '4: a required step is never skipped');
select throws_ok($$select public.merge_row('guide_marks', gen_random_uuid(), 'PUT', jsonb_build_object(
  'org_id', pg_temp.f('orgD'), 'branch_id', pg_temp.f('brD'), 'flow', 'day_end', 'step', 'count_close',
  'subject_kind', 'cash_day', 'subject_id', 'd1', 'state', 'done'), now())$$, 'P0001', 'not_allowed',
  '5: never in another clinic');
select throws_ok($$select public.set_my_help('maybe')$$, 'P0001', 'invalid_input', '6: Help is on, off or automatic');
select is(public.note_help_day(current_date) = public.note_help_day(current_date), true,
  '7: a sign-in day counts once');
select throws_ok($$select public.set_clinic_rules(pg_temp.f('org'), '{"guide":{"off_steps":["day_end.close_day"]}}')$$,
  'P0001', 'invalid_value', '8: a required step cannot be turned off');
select lives_ok($$select public.set_clinic_rules(pg_temp.f('org'), '{"guide":{"long_wait_min":15}}')$$,
  '9: a valid guide setting is saved');

select * from finish();
rollback;
