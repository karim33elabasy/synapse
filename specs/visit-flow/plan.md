# Plan: the visit flow, from booking to checkout

**Status**: plan only, nothing built. **Implementer**: Claude Opus. **Base**: `main` at `97f00db` (the only branch).
**Data**: every row on dev is test data; migrations may drop or rewrite it freely.
**Tests**: keep them few (budget at the end). Run the gate once per phase, not per task.

## 1. What is wrong today

| # | Problem | Where |
| --- | --- | --- |
| P0 | Today screen crashes: `ticket_no` is text (`A-12`) and is cast to a number | `lib/features/today/data/datasources/local_today_datasource.dart:164`, `TodayTicket.ticketNo` is `int` |
| P1 | Booking asks for a **service** first and filters doctors by it. Reception cannot know the service before the doctor sees the patient | `book_sheet.dart`, `BookCubit.save` (`BookMissing.service`), walk-in sheet |
| P2 | New visit or follow-up is one number of days per doctor or clinic. No per-specialty rule, no "the doctor decides", no free or paid, and the sheet never shows *why* | `FollowUp.isFollowUp`, `follow_up_days` |
| P3 | At checkout the diagnosis list is optional, small and hidden; nothing is written when the doctor's diagnosis is not on the list | `record_visit_sheet.dart:120` |
| P4 | Checkout does not end with the next step (follow-up decision, next appointment) | `record_visit_sheet.dart`, `billing_actions.dart` |

What already works and stays: price from the list with edit and reason (`price_edited` audit), several services on one invoice,
part payment, deposit, receipt, `diagnosis_recorded` and `visit_recorded` events, fee on arrival or on visit (`money.fee_due`).

## 2. The flow we want

```
BOOK (phone or desk)            ARRIVE                 AFTER THE DOCTOR (checkout)
1 patient                       check in               1 diagnosis: chips + doctor's words
2 specialty OR doctor           fee now (if the        2 what was done: services, price, discount
3 day and time                  clinic charges         3 pay: all, part or later
4 new / follow-up (suggested,   on arrival)            4 follow-up: the doctor's decision
  with the reason shown)        ticket number          5 next appointment
```

Reception never picks a service when booking. The system picks the **entry service** itself: the doctor's
consultation, or the follow-up service, from the visit type. It gives the slot length and the fee.

## 3. Decisions (defaults chosen; owner confirms the three marked ❓)

1. **Booking by specialty or doctor.** Step 2 is one field with two tabs: specialty chips (department colour) or
   doctor search. Choosing a specialty lists its doctors with each one's next free time, soonest first.
2. **Entry service.** For a doctor, the active `catalog_items` row of `service_type = 'consultation'` (new) or
   `'follow_up'` (follow-up) in the doctor's department, respecting `doctor_services` rules. None found: the slot
   uses `default_minutes` and no fee is prepared (reception adds services at checkout). `appointments.item_id` keeps
   holding it; it is set by the app, never typed.
3. **Follow-up policy, three levels: doctor → specialty → clinic** (first one set wins). Fields:
   - `mode`: `auto` (within N days of the last finished visit with that doctor), `doctor_decides` (only when the
     doctor granted one at checkout), `none`.
   - `days`: 0–365 (default 14).
   - `fee`: `free` or `paid` (paid = the follow-up service's price).
   - `max_free`: how many free follow-ups one visit gives (default 1; null = no limit).
4. **The sheet explains itself.** Under the type field: "Last visit with Dr Hala: 12 Sep (63 days ago). Follow-up
   was until 26 Sep → **New visit**", or "…5 days ago → **Free follow-up** (until 20 Nov)". First visit: "No
   earlier visit with this doctor".
5. **Reception has the last word.** She can switch the type. A switch away from the suggestion writes one audit
   row (`visit_kind_overridden`, with the suggestion and the choice). No reason dialog (speed).
6. **Diagnosis = the clinic's diagnosis list, shown as tags.** Keep `catalog_items(kind='diagnosis')` and
   `visit_items(kind='diagnosis')`: they already sync and already write `diagnosis_recorded`, which Phase 2 turns
   into marketing tags (Master Plan §8.10). No `tags` table now. Chips are filtered to the doctor's specialty first,
   then "all"; multi-select; search; "+ add" creates a new one in place (permission `catalog.manage`, otherwise
   the typed text is saved as the visit note).
7. **Diagnosis rule per clinic**: `off` | `ask` (default: a warning line, save allowed) | `required`.
8. ❓ **Treatment plan.** Now: several services on one invoice with part payment ("root canal 2,000, paid 500,
   owes 1,500"). Sessions, per-session progress and instalment dates stay for slice 017. *Alternative: wait and
   build 017 first.*
9. ❓ **Free follow-up and the invoice.** A free follow-up makes no invoice at arrival and pre-ticks nothing at
   checkout. *Alternative: a 0.00 invoice line so the visit shows in money reports.*
10. ❓ **Who may set "doctor decides" at checkout**: anyone with `visits.record` (reception types what the doctor
    said). *Alternative: Owner only.*

## 4. Data changes

All through migrations in `supabase/migrations/2026111710xxxx_*.sql`, applied to dev, then `get_advisors`.

| Change | Detail |
| --- | --- |
| `organizations.settings.booking.follow_up` | `{mode, days, fee, max_free}`; replaces `booking.follow_up_days` (kept readable as the fallback for `days`) |
| `organizations.settings.visit` (new key) | `{diagnosis: 'off'|'ask'|'required', ask_next_appointment: bool, book_by: 'both'|'doctor'|'specialty'}` |
| `departments.follow_up` | `jsonb null`, same shape; whitelist in `merge_row` (`catalog.manage`) |
| `doctor_booking_settings` | add `follow_up_mode text null`, `follow_up_fee text null`, `follow_up_max_free smallint null` (null = inherit); `follow_up_days` becomes nullable |
| `visits` | add `follow_up_until date null`, `follow_up_fee text null check in ('free','paid')`: the doctor's grant; whitelist in `merge_row` |
| `appointments` | add `follow_up_of uuid null` (the visit it follows), `kind_suggested text null`; whitelist in `merge_row` |
| `set_clinic_rules` | accept `booking.follow_up` and key `visit` with validation |
| `audit_log` | action `visit_kind_overridden` |
| PowerSync | add the new columns to `powersync/sync-config.yaml` (owner deploys) |
| Local schema | `lib/core/db/schema.dart`, cols files, `test/core/db/schema_test.dart` |

No change to money tables or `record_money`.

## 5. Work, in order

### Phase 0 · Crash fix (do first, commit alone)
- `TodayTicket.ticketNo` → `String`; `_build` reads `(t['ticket_no'] as String?) ?? ''`; `guided_flows.dart` passes it as text;
  fix `test/features/today/guided_flows_test.dart`.
- Make `_i` tolerant: `v is num ? v.toInt() : int.tryParse('$v') ?? 0`.

### Phase 1 · Follow-up rule (domain first)
- `lib/features/booking/domain/rules/follow_up_policy.dart`: `FollowUpPolicy {mode, days, fee, maxFree}`,
  `FollowUpPolicy.resolve(doctor, department, clinic)`, and
  `VisitKindAdvisor.advise({policy, lastVisit, grant, usedFree, day}) → VisitAdvice {kind, free, until, reasonKey, reasonArgs}`.
- Replace `FollowUp.isFollowUp` callers. `BookingSql.lastDone` returns the last finished **visit** (date, id,
  `follow_up_until`, `follow_up_fee`) and how many follow-ups already used it (`appointments.follow_up_of`).
- Migrations of §4 + local schema + `merge_row` + `set_clinic_rules`.

### Phase 2 · Booking without a service
- `BookState`: drop `service` as an input; add `departmentId`, `advice`, `entryService` (computed).
- `BookCubit`: `chooseDepartment`, doctors of a department sorted by next free time (reuse `_watchDays` data),
  `_advise()` replaces `_checkFollowUp()`, `save()` no longer needs a service (`BookMissing.service` removed) and
  writes `item_id = entryService?.id`, `follow_up_of`, `kind_suggested`, plus the override audit row.
- Free times use `entryService?.durationMin ?? settings.defaultMinutes`.
- `book_sheet.dart`: order patient → specialty/doctor → day → time → type with the reason line → source → notes.
  Remove the service select and the "no services yet" guide (keep "no doctors yet").
- `walk_in_sheet.dart` + `WalkInCubit`: same (specialty or doctor, type advice, no service).
- Arrival billing (`LocalBillingDatasource.arrived`): skip the invoice when the appointment is a free follow-up.

### Phase 3 · Checkout sheet
Restructure `record_visit_sheet.dart` into four labelled blocks on the same sheet (no wizard, one Save):
1. **Diagnosis**: chips (specialty first), search, "+ add", doctor's words (`visits.notes`). Applies the
   `visit.diagnosis` rule.
2. **Services**: as today; the entry service is pre-ticked when the fee is due on visit and not yet billed.
3. **Payment**: as today.
4. **Follow-up and next visit**: shown per policy. `doctor_decides`: "Follow-up? No / Free / Paid, within N days"
   → `visits.follow_up_until/fee`. `auto`: a read-only line "Free follow-up until 28 Nov". Then
   "Book the next visit" (when `visit.ask_next_appointment`): after Save, opens the book sheet with patient,
   doctor and type prefilled.
- `RecordVisitParams` gains `followUpUntil`, `followUpFee`; `_saveVisit` writes them.
- Patient profile: diagnosis chips of past visits (read-only) in the details section.

### Phase 4 · Settings (the owner's rules)
- Settings → Clinic → **Visit flow** section: follow-up default (mode, days, fee, max free), diagnosis rule, ask
  for next appointment, book by.
- Specialty dialog: "Follow-up for this specialty" (inherit or set).
- Doctor → Booking tab (`booking_settings_form.dart`): follow-up fields with "inherit".
- Setup guide: no new step.

### Phase 5 · Strings, docs, gate
- Every string through `tool/add_strings.py` (all five language files).
- Update `docs/Master Plan.md` §7.3–7.5, `docs/glossary.md`, `docs/backlog.md`, `specs/visit-flow/notes.md`.
- Test clinic (`test_clinic_datasource.dart`): bookings without a chosen service, one granted follow-up.
- Gate once: format, analyze, UI rules, no-stubs, tests.

## 6. Tests (small)

| Test | Cases |
| --- | --- |
| `follow_up_policy_test.dart` | 6: inherit order; auto inside/outside days; doctor-decides with and without a grant; `max_free` used up; `none` |
| `booking_offline_test.dart` (extend) | 1: book without a service → entry service and advice saved; override writes the audit row |
| `record_collect_flow_test.dart` (adjust) | existing case kept green; +1: diagnosis `required` blocks Save |
| pgTAP `booking_security` (extend) | 2: `merge_row` accepts the new columns; `set_clinic_rules` refuses a bad `follow_up.mode` |

Existing tests that pick a service in the book sheet must be updated, not deleted.

## 7. Out of scope

Treatment plans with sessions and instalments (017), marketing tags and rules (021), doctor's own screen (028+),
insurance pricing (016).
