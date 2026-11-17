-- Slice 010 / T024: approvals gain the `overbook` kind (entity = appointments, entity_id = the appointment id).
alter table public.approvals drop constraint if exists approvals_kind_check;
alter table public.approvals add constraint approvals_kind_check
  check (kind in ('discount', 'refund', 'void', 'late_change', 'overbook'));

alter table public.approvals drop constraint if exists approvals_overbook_no_money;
alter table public.approvals add constraint approvals_overbook_no_money
  check (kind <> 'overbook' or (amount_minor is null and pct is null));
