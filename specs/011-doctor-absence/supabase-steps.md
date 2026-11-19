# Supabase steps: Doctor Absence

Each migration patches live functions (`merge_row`, the booking guard, `_arrivals_stopped`, `set_clinic_rules`) by exact
anchors on their `pg_get_functiondef` text, and raises if an anchor moved. Each step is recorded in `docs/SUPABASE.md`
in the same commit. Run `get_advisors` (security and performance) after each step.

| # | File (`supabase/migrations/`) | Story | What |
|---|---|---|---|
| M1 | `20261129100000_doctor_absences.sql` | US1 | Table `doctor_absences` with RLS and indexes `(org_id, doctor_id, from_date)`. New permission `doctors.absence` added to the owner and receptionist presets and to every role with `appointments.manage`. `merge_row` support with permission, branch scope and date rules. Audit actions added. |
| M2 | `20261129100100_day_status_window.sql` | US1 | `doctor_day_status`: add `absence_id`, `from_min`, `to_min`, `start_min`, `ends_min`. Migrate `leaves_at` rows to `available` + `ends_min`. `merge_row` accepts the new columns and requires `doctors.absence` for absent rows. |
| M3 | `20261129100200_day_guard_window.sql` | US1 | The booking guard respects the window, `start_min` and `ends_min`, and raises `doctor_away` with the next working date. |
| M4 | `20261129100300_absence_decisions.sql` | US2 | Table `absence_decisions` (insert-only) with RLS, a branch-scope check, the `reverses_id` / `round` check and events. |
| M5 | `20261129100400_covered_for.sql` | US2 | `appointments` and `queue_tickets` get `covered_for_doctor_id`. `merge_row` rule for a doctor change with `covered_for`. Number uniqueness and conflict detection use `coalesce(covered_for_doctor_id, doctor_id)`. |
| M6 | `20261129100500_call_items_groups.sql` | US3 | `call_items`: add `absence_id`, `group_key`, `outcome`, prices, and the new `change` values. Permission lowered to `appointments.view` with branch scope. Flag key `check_phone`. `set_clinic_rules` accepts `patient_whatsapp`. |
| M7 | (reserved) | US6 | An RPC to end or shorten an absence server-side, only if the pilot shows partial uploads of many rows. |
| M8 | `20261129100700_shift_change_audit.sql` | US4 | Audit action `doctor_shift_changed`. Events for late and leaving early. `doctor_absences.kind` (`absence` or `shift`): the parent record of a shift change's listed bookings and calls. |
| M9 | `20261129100800_arrivals_absent_guard.sql` | US5 | `_arrivals_stopped` also refuses a new arrival or ticket for a doctor who is absent at that time. |

## PowerSync (`powersync/sync-config.yaml`), which the owner deploys from the PowerSync dashboard

- **New tables:**
  - `doctor_absences`: all columns (with `kind`, M8), by org.
  - `absence_decisions`: by org.
- **New columns:**
  - `doctor_day_status`: `absence_id`, `from_min`, `to_min`, `start_min`, `ends_min`.
  - `appointments` and `queue_tickets`: `covered_for_doctor_id`.
  - `call_items`: `absence_id`, `group_key`, `outcome`, `old_price_minor`, `new_price_minor`.

## Owner's manual steps

1. Deploy the sync config after M1–M6 are applied. Without it, other PCs do not see absences or decisions.
2. Check **Settings › Roles**: give "Record doctor absence" to any custom role that should have it. Roles that had
   "Manage appointments" already get it.
3. Optional: set the clinic WhatsApp number (**Settings › Clinic › Patient messages**) to turn on the WhatsApp button
   on call rows.
