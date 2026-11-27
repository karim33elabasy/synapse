-- Review E (B3): "Undo last step" on a waiting walk-in used to undo its arrival and leave the walk-in
-- appointment `arrived` with only an undone ticket: on no list. The app now cancels the walk-in
-- appointment when its arrival is undone; this repairs the ones already left behind (Elmagd had two:
-- 56f8396c… on 2026-11-20 and 72ce76d4… on 2026-11-27). A state change with a reason, never a delete.
-- Safe to run again: only appointments still in that state are touched.
with orphans as (
  select a.id, a.org_id
  from public.appointments a
  where a.status in ('arrived', 'in_room')
    and a.deleted_at is null
    and (a.kind = 'walk_in' or a.booking_mode = 'walk_in')
    and exists (select 1 from public.queue_tickets t
                where t.appointment_id = a.id and t.status = 'undone' and t.deleted_at is null)
    and not exists (select 1 from public.queue_tickets t
                    where t.appointment_id = a.id and t.status <> 'undone' and t.deleted_at is null)
),
fixed as (
  update public.appointments a
  set status = 'cancelled',
      cancel_reason_code = 'arrival_undone',
      cancel_reason_text = 'Arrival undone; walk-in closed by the review E repair',
      updated_at = now()
  from orphans o
  where a.id = o.id
  returning a.id, a.org_id
)
insert into public.audit_log (org_id, actor_member_id, entity, entity_id, action, diff, reason)
select f.org_id, null, 'appointments', f.id, 'appointment_cancelled',
       jsonb_build_object('status', jsonb_build_object('from', 'arrived', 'to', 'cancelled'),
                          'repair', 'review_e_orphan_walk_in'),
       'Arrival undone; walk-in closed by the review E repair'
from fixed f;
