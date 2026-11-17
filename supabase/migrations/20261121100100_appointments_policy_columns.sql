-- Slice 010: booking modes, periods, booking numbers, extra bookings (data-model §2-4).
-- Written only through merge_row. No unique index on booking_no: offline duplicates must survive (FR-040).

alter table public.appointments
  add column booking_mode      text not null default 'fixed_time'
    check (booking_mode in ('fixed_time', 'period', 'booking_order', 'walk_in')),
  add column period_id         uuid,
  add column booking_no        smallint check (booking_no is null or booking_no between 1 and 999),
  add column policy_snapshot   jsonb not null default '{}'::jsonb,
  add column is_extra          boolean not null default false,
  add column extra_reason_code text
    check (extra_reason_code is null
           or extra_reason_code in ('vip', 'emergency', 'doctor_asked', 'follow_up', 'other')),
  add column extra_reason_text text check (char_length(extra_reason_text) <= 200),
  add column extra_by          uuid references public.members (id),
  add column extra_approved_by uuid references public.members (id),
  add column extra_approval_id uuid;

alter table public.appointments
  add constraint appointments_period_fk foreign key (period_id, org_id)
    references public.doctor_periods (id, org_id),
  add constraint appointments_extra_approval_fk foreign key (extra_approval_id, org_id)
    references public.approvals (id, org_id);

-- Existing walk-in rows (demo data) take the walk_in mode before the new check applies.
update public.appointments set booking_mode = 'walk_in' where kind = 'walk_in';

alter table public.appointments drop constraint appointments_times;

alter table public.appointments
  add constraint appointments_times check (
    (booking_mode = 'fixed_time' and starts is not null and ends is not null)
    or (booking_mode <> 'fixed_time' and starts is null and ends is null)),
  add constraint appointments_walk_in_mode check (kind <> 'walk_in' or booking_mode = 'walk_in'),
  add constraint appointments_period_required check (
    booking_mode not in ('period', 'booking_order') or period_id is not null),
  add constraint appointments_booking_no_mode check (
    (booking_mode = 'booking_order' and booking_no is not null)
    or (booking_mode <> 'booking_order' and booking_no is null)),
  add constraint appointments_extra check (
    not is_extra or (extra_reason_code is not null and extra_by is not null)),
  add constraint appointments_extra_other_text check (
    extra_reason_code is distinct from 'other'
    or char_length(btrim(coalesce(extra_reason_text, ''))) > 0);

create index appointments_period_idx on public.appointments
  (org_id, doctor_id, branch_id, date, period_id) where deleted_at is null;
create index appointments_period_no_idx on public.appointments
  (org_id, doctor_id, branch_id, date, period_id, booking_no)
  where deleted_at is null and booking_no is not null;
create index appointments_period_fk_idx on public.appointments (period_id, org_id)
  where period_id is not null;
create index appointments_extra_by_idx on public.appointments (extra_by) where extra_by is not null;
create index appointments_extra_approved_by_idx on public.appointments (extra_approved_by)
  where extra_approved_by is not null;
create index appointments_extra_approval_idx on public.appointments (extra_approval_id, org_id)
  where extra_approval_id is not null;

alter table public.contacts
  add column needs_completion boolean not null default false;
create index contacts_needs_completion_idx on public.contacts (org_id)
  where needs_completion and deleted_at is null;

alter table public.queue_tickets
  add column late_reason text check (late_reason is null or late_reason = 'arrived_late'),
  add column booking_no  smallint check (booking_no is null or booking_no between 1 and 999);
