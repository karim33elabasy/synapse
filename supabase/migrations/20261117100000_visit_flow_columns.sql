-- Visit flow (specs/visit-flow/plan.md §4): follow-up policy at three levels (doctor, specialty, clinic), the
-- doctor's follow-up grant on a visit, and on an appointment the visit it follows and the type the system
-- suggested. All nullable: null means "inherit" (policy) or "not set" (grant).

alter table public.departments
  add column follow_up jsonb check (follow_up is null or jsonb_typeof(follow_up) = 'object');

alter table public.doctor_booking_settings
  add column follow_up_mode text check (follow_up_mode in ('auto', 'doctor_decides', 'none')),
  add column follow_up_fee text check (follow_up_fee in ('free', 'paid')),
  add column follow_up_max_free smallint check (follow_up_max_free between 0 and 20);

alter table public.visits
  add column follow_up_until date,
  add column follow_up_fee text check (follow_up_fee in ('free', 'paid'));

alter table public.appointments
  add column follow_up_of uuid,
  add column kind_suggested text check (kind_suggested in ('new', 'follow_up', 'walk_in', 'urgent'));

create index appointments_follow_up_of_idx on public.appointments (org_id, follow_up_of)
  where follow_up_of is not null;
