-- Corrections any time today (queue flow review, point 3). Every step a ticket takes (called, went
-- in, done, not here, left, called later, doctor changed) is kept as an insert-only queue_moves row
-- with what the ticket was before it (snapshot = {"from": {...}, "to": "<status after>"}), so "Undo
-- last step" can put the ticket back in its ORIGINAL place, offline, on any PC. A correction is a
-- new row, action step_undone, naming the step it reverts (undoes) and an audit_log row
-- queue_step_undone (who, when, what), visible to the owner.
--
-- 1. queue_moves.snapshot (jsonb), queue_moves.undoes (uuid); wider action and reason checks.
-- 2. One correction per step: a unique index on undoes, and a trigger that checks the reverted row
--    is a step of the same ticket in the same clinic.
-- 3. audit_log accepts queue_step_undone.
-- 4. merge_row refuses a ticket going back to "booked" (undone) while money paid on its visit was
--    not refunded: "money_on_visit". The refund goes through the existing refund / approval flow.
--    Patched on the live definition by an exact anchor (raises if the anchor moved).

alter table public.queue_moves add column if not exists snapshot jsonb;
alter table public.queue_moves add column if not exists undoes uuid;

alter table public.queue_moves drop constraint if exists queue_moves_action_check;
alter table public.queue_moves add constraint queue_moves_action_check check (action in (
  'move', 'urgent', 'not_urgent', 'called_later', 'undo_arrival',
  'called', 'went_in', 'done', 'not_here', 'left', 'doctor_changed', 'step_undone'));

alter table public.queue_moves drop constraint if exists queue_moves_reason;
alter table public.queue_moves add constraint queue_moves_reason check (
  action in ('called_later', 'not_urgent', 'called', 'went_in', 'done', 'not_here', 'left',
             'step_undone')
  or reason_code is not null);

alter table public.queue_moves drop constraint if exists queue_moves_snapshot_check;
alter table public.queue_moves add constraint queue_moves_snapshot_check check (
  snapshot is null or jsonb_typeof(snapshot) = 'object');

alter table public.queue_moves drop constraint if exists queue_moves_undoes_check;
alter table public.queue_moves add constraint queue_moves_undoes_check check (
  undoes is null or action = 'step_undone');

create unique index if not exists queue_moves_undoes_once on public.queue_moves (undoes)
  where undoes is not null;

create or replace function public._queue_move_undoes_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.undoes is not null and not exists (
      select 1 from public.queue_moves m
      where m.id = new.undoes and m.org_id = new.org_id and m.ticket_id = new.ticket_id
        and m.action <> 'step_undone' and m.snapshot is not null) then
    raise exception 'stale_transition' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

drop trigger if exists queue_moves_undoes_guard on public.queue_moves;
create trigger queue_moves_undoes_guard before insert on public.queue_moves
  for each row execute function public._queue_move_undoes_guard();

alter table public.audit_log drop constraint if exists audit_log_action_check;
alter table public.audit_log add constraint audit_log_action_check check (action = any (array[
  'member_created', 'password_reset', 'member_disabled', 'member_enabled', 'role_changed',
  'device_registered', 'idle_lock_changed', 'sync_change_discarded', 'department_changed',
  'item_changed', 'doctor_changed', 'period_changed', 'period_ended', 'schedule_changed',
  'queue_moved', 'queue_urgent', 'queue_arrival_undone', 'appointment_cancelled',
  'appointment_rescheduled', 'appointment_no_show', 'booking_settings_changed',
  'clinic_rules_changed', 'visit_changed', 'price_typed', 'price_edited', 'discount_given',
  'invoice_voided', 'payment_refunded', 'payment_method_changed', 'money_settings_changed',
  'role_money_changed', 'review_accepted', 'review_reversed', 'void_duplicate', 'cash_day_opened',
  'cash_day_closed', 'cash_transfer_made', 'cash_transfer_reversed', 'cash_settings_changed',
  'diagnosis_changed', 'visit_kind_overridden', 'role_created', 'role_saved', 'role_copied',
  'role_deleted', 'member_role_reassigned', 'approval_requested', 'approval_decided',
  'approval_expired', 'approval_pin_locked', 'approval_policy_changed', 'patient_family_changed',
  'patient_guardian_changed', 'alert_added', 'alert_changed', 'alert_removed', 'payer_changed',
  'payer_catalogue_changed', 'flag_changed', 'flag_catalogue_changed', 'consent_changed',
  'patient_merged', 'patient_rules_changed', 'booking_policy.set', 'booking_policy.follow',
  'appointment_overbooked', 'conflict_kept_both', 'conflict_moved', 'conflict_renumbered',
  'gender_changed', 'doctor_day_status_set', 'queue_doctor_changed', 'queue_step_undone']));

do $do$
declare
  v_def text;
  v_anchor text := E'  if p_table = ''queue_tickets'' and not (p_data ? ''undo_of'') then\n';
begin
  select pg_get_functiondef('public.merge_row(text,uuid,text,jsonb,timestamp with time zone)'::regprocedure) into v_def;
  if position('money_on_visit' in v_def) > 0 then
    return;
  end if;
  if position(v_anchor in v_def) = 0 then
    raise exception 'merge_row anchor not found (money_on_visit)';
  end if;
  v_def := replace(v_def, v_anchor,
    E'  if p_table = ''queue_tickets'' and (p_data ->> ''status'') = ''undone'' then\n'
    || E'    select to_jsonb(t) into v_old from public.queue_tickets t where t.id = p_id;\n'
    || E'    if v_old is not null and (v_old ->> ''status'') <> ''undone'' and exists (\n'
    || E'        select 1 from public.payments p\n'
    || E'        join public.invoices i on i.id = p.invoice_id and i.org_id = v_org\n'
    || E'        where i.appointment_id = (v_old ->> ''appointment_id'')::uuid and p.kind = ''payment''\n'
    || E'          and not exists (select 1 from public.invoice_voids v where v.invoice_id = i.id)\n'
    || E'          and p.amount_minor + coalesce((select sum(r.amount_minor) from public.payments r\n'
    || E'                                         where r.reverses_payment_id = p.id), 0) > 0) then\n'
    || E'      raise exception ''money_on_visit'' using errcode = ''P0001'';\n'
    || E'    end if;\n'
    || E'  end if;\n\n'
    || v_anchor);
  execute v_def;
end
$do$;
