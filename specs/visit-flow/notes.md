# Visit flow: what was built

Plan: `specs/visit-flow/plan.md`. Branch `claude/keen-cray-0nswum`.

## Built

| Phase | What |
| --- | --- |
| 0 | Today no longer crashes on text ticket numbers (`A-12`). |
| 1 | `FollowUpPolicy` (mode, days, fee, max free) resolved doctor → specialty → clinic; `VisitKindAdvisor` returns the type and the reason. |
| 2 | Booking without a service: specialty chips or doctor, entry service chosen by the app, advice line, override kept as `visit_kind_overridden`. Walk-in has the same advice and a new/follow-up switch. A free follow-up has no `item_id`, so arrival makes no invoice. |
| 3 | Checkout sheet: diagnosis tags (specialty first, search, add, doctor's words), services, payment, follow-up decision saved to `visits.follow_up_until/fee`, "book the next visit". Patient profile shows past diagnoses. |
| 4 | Settings: follow-up rule in the clinic's booking defaults, per specialty (Services → specialty → Follow-up rule) and per doctor (Booking tab, may inherit); Settings → Clinic → Visit flow (booking start, diagnosis rule, next-visit offer). |
| 5 | Strings in all five files, Master Plan §7.3–7.6, backlog, test clinic. |

## Decisions taken as the plan's defaults

1. Treatment plan = several services on one invoice with part payment; sessions wait for slice 017.
2. A free follow-up makes no invoice.
3. Anyone with `visits.record` records the doctor's follow-up decision.
4. A required diagnosis is met by a tag **or** the doctor's words.
5. Adding a diagnosis at checkout needs `catalog.manage`; without it the typed text goes to the doctor's words.
6. "Apply to all doctors" leaves each doctor's follow-up rule on inherit.

## Server (dev)

- `20261117100000_visit_flow_columns.sql`: applied.
- `20261117100100_visit_flow_functions.sql`: the policy check, the specialty constraint, `merge_row` and
  `set_clinic_rules` are applied (as exact patches of the functions on dev, checked afterwards).
- **Not applied:** the audit action `visit_kind_overridden`. Paste `specs/visit-flow/apply-audit.sql` into the SQL
  editor. Until then, an override row made on a PC is refused by the server (the booking itself syncs).
- PowerSync: deploy `powersync/sync-config.yaml` (new columns on departments, doctor_booking_settings,
  appointments, visits).

## Not verified

The owner asked to stop test runs. `flutter analyze`, the UI rules check and the no-stubs check pass. The test
suite was not run after Phase 1; the planned extra cases (booking offline, required diagnosis, pgTAP) are not written.
`book_arrive_call_test.dart` (second case) hangs; it also hangs on the commit before this work (`156d019`), so it
is not caused by the visit flow. The cause was not found.
