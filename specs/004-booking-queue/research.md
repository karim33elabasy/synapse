# Research and decisions: Booking and Queue (slice 004)

Each decision lists what was chosen, why, and what was rejected. The owner asked for the app to fit
**Egypt first and the Gulf countries**, with **settings the clinic owner can change**; R1 and R2
carry most of that. Decisions build on slices 002 (devices, sync, roles) and 003 (doctors, working
hours, services, `merge_row`).

## R1. Clinic rules: one owner-editable settings object, country gives the defaults

**Decision.** The clinic's rules live in the existing `organizations.settings` object, edited by the
owner in **Settings › Clinic › Region and calendar** and **Settings › Clinic › Booking and queue**.
The country is a preset, not a lock: choosing it fills the other fields, and every field stays
changeable.

| Setting | Key | Egypt | Saudi Arabia | UAE | Kuwait | Qatar | Bahrain | Oman |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Country | `country` | EG | SA | AE | KW | QA | BH | OM |
| Time zone | `organizations.timezone` | Africa/Cairo | Asia/Riyadh | Asia/Dubai | Asia/Kuwait | Asia/Qatar | Asia/Bahrain | Asia/Muscat |
| First day of week | `week_start` | Saturday | Sunday | Monday | Sunday | Sunday | Sunday | Sunday |
| Currency | `organizations.currency` | EGP | SAR | AED | KWD | QAR | BHD | OMR |
| Phone region | from `country` | EG | SA | AE | KW | QA | BH | OM |
| Clock | `clock` | 12h | 12h | 12h | 12h | 12h | 12h | 12h |

New keys: `clock` (`'12h'|'24h'`), `booking` (clinic-wide booking defaults, R5), `reasons`
(owner-edited reason lists, R6). `country` and `week_start` already exist (slice 003).

- **Currency** is changeable only while the clinic has no prices and no money rows (slice 003
  prices are in the currency's minor units; converting silently would corrupt them). After that the
  field is read-only with a plain explanation.
- **Phone numbers** are parsed with the clinic's country as the default region. Today every call site
  uses `EG`; a Saudi `0501234567` would be refused. This slice threads the clinic region through the
  phone helper for patients and doctors (FR-044). Numbers are still stored in E.164, so a clinic that
  changes country keeps valid numbers.
- **UAE week start**: since 2022 the UAE public sector week runs Monday–Friday; private clinics vary,
  so Monday is only a suggestion.
- **Digits** stay Western (design system §3). **Hijri dates**, a **Gulf Arabic** wording and **VAT**
  are out of scope (backlog and slice 005).

**Rationale.** One settings object, one screen, one source of truth that already syncs. A country
preset removes most typing while the owner keeps control, which is what the owner asked for.

**Alternatives.** A separate `clinic_settings` table (more sync and RLS work for no gain); hard-coding
Egyptian behaviour (blocks the Gulf); a settings value per branch (no pilot needs it; one clinic, one
country).

## R2. Times are stored as the clinic's local day and clock time, not instants

**Decision.** An appointment stores `date` (the clinic's day, `YYYY-MM-DD`) and `starts` / `ends`
(`HH:MM`, 5-minute steps), like slice 003's periods. Arrival, call and done moments are stored as
instants (`timestamptz`) because they are real events.

**Rationale.** "Booked for 18:30" is a promise in the clinic's wall-clock time. Egypt brought back
summer time in 2023; storing an instant would move booked times by an hour across a change, and a
clinic that corrects its time zone would see every booking shift. Gulf time zones have no summer
time, so local time is exact there too. An overnight period (for example 18:00–01:00) keeps its
appointments on the day the period started (spec edge case).

**Alternatives.** Instants for everything (wrong across summer-time changes); minutes since midnight
as integers (works, but breaks the `HH:MM` convention slice 003 set).

## R3. Queue order: the owner's rule, built on stored keys every PC agrees on

**Decision (clarified 2026-11-12).** The owner picks the queue rule, as a clinic default and per
doctor (`queue_rule`):

| Rule | Order after urgent patients | Moves by itself? |
| --- | --- | --- |
| `first_due` (default) | everyone by `due_key`: a booked patient who came within the lateness limit is due at the booked start, a walk-in or late arrival at the arrival time | no |
| `booked_when_due` | booked patients whose start has come (clinic time), by start; then everyone else by `due_key` | yes, as booked times arrive |
| `booked_always` | every booked patient present (not late), by start; then walk-ins and late arrivals by arrival | no |

Every ticket stores `due_key` (minutes of the clinic day), `urgent`, and whether it was booked on time
(`booked_on_time`, set at arrival). `QueueOrder.of(tickets, rule, clinicNow)` is a pure function of
those fields, the rule and the clinic's current minute. Ties go to the earlier `ticket_no`.

- A manual move sets the moved ticket's `due_key` halfway between its new neighbours and marks it
  `pinned`; pinned tickets are ordered by `due_key` alone, so the move holds under every rule.
  "Called again later" places the ticket just after the next patient the same way.
- The stored fields merge field by field (last writer wins, `merge_row`), so two PCs that worked
  offline hold the same fields. Under `first_due` and `booked_always` they show the same order at
  once. Under `booked_when_due` they also agree, because both use the clinic's time zone and the
  server-checked device clock (slice 002 warns about a PC whose clock is off).
- Under `booked_when_due` the queue screen shows each patient's current place, refreshed every minute,
  because places can change as booked times arrive.

**Rationale.**
- Clinics differ: some reward the booked patient, some keep strict arrival order. The owner asked to
  choose per clinic and per doctor.
- `first_due` stays the default because it never reshuffles. What the receptionist told a patient
  ("3 before you") stays true, and it is the easiest to explain.
- One stored model serves all three rules; there is no server logic, and it works offline.

**Alternatives.**
- One fixed rule for everyone (rejected by the owner).
- A server-assigned position (needs the internet).
- An integer position (renumbers rows on every move, so offline merges conflict).

## R4. Ticket numbers: PC code + a daily serial, from the local counter

**Decision.** `ticket_no` is `<device code>-<serial>` (for example `A-12`), the serial running per PC
and per clinic day. The next value comes from slice 001's `local_counters` (counter id
`ticket:<device code>:<date>`) inside the arrival transaction. At start-up the counter is raised to
the highest serial already used today on this PC, as patient numbers do. A retired ticket (an undone
arrival) keeps its number.

**Rationale.** Two PCs can never collide because the device code differs (slice 002 issues unique
codes per branch); a reinstalled PC cannot repeat a number (reconcile); short enough to call out.

**Alternatives.** A per-doctor number ("number 5 with Dr. Hala") collides between two offline PCs; a
server sequence needs the internet. The queue screen still shows each patient's place ("3 before
you") so reception can say both.

## R5. Booking settings: one row per doctor, clinic-wide defaults in settings

**Decision.** `doctor_booking_settings` has one row per doctor: `mode` (`fixed_time`, `walk_in`,
`mixed`), `queue_rule`, `default_minutes`, `max_per_period`, `allow_over`, `late_after_min`,
`follow_up_days`. A doctor without a row uses the clinic defaults in `settings.booking`; the
defaults themselves start at the values of FR-030. "Apply to all doctors" writes a row per doctor.

**Rationale.** In the pilot clinics each doctor works his own way, and the owner thinks per doctor.
The Master Plan's shared, named policies can come in slice 010 as templates; nothing here blocks that.

**Alternatives.** Shared `booking_policies` referenced by doctors (one more concept for the owner to
learn now); per-specialty settings (a specialty often mixes doctors who work differently).

## R6. Reasons: starting lists as keys, owner edits as text per language

**Decision.** The reasons for moving a patient and for cancelling start as glossary keys in both
languages (urgent case, elderly, child, doctor's request, came back from a test; patient called,
doctor away, booked by mistake). The owner can rename, reorder, hide or add reasons; edits are stored
in `settings.reasons` with a text per language (`{"ar": "…", "en": "…"}`). Each recorded move or
cancellation stores the reason's code and its text at the time, so later renames do not rewrite
history. "Other" with typed text is always available.

**Rationale.** Clinics have their own words ("جاي يشوف التحاليل"), and Gulf clinics may phrase things
differently from Egyptian ones; the owner decides without a new version of the app.

## R7. Appointments are one table for bookings and walk-ins

**Decision.** Every visit, booked or walk-in, is an `appointments` row (`kind`: `new`, `follow_up`,
`walk_in`, `urgent`); walk-ins have no `starts` / `ends`. Arrival creates a `queue_tickets` row.
Statuses: `booked`, `confirmed`, `arrived`, `in_room`, `done`, `no_show`, `cancelled` (spec FR-028).
The status machine is a pure rule (`AppointmentStatusRules`); "undo arrival" and "called again later"
are the only backward steps, both recorded.

**Rationale.** One place for history, counts and the calendar; the queue only for today's flow.

## R8. Free times are computed on the PC from slice 003's hours

**Decision.** `FreeTimes.of(day, doctor, branch, service)`:

1. take the in-force schedule for the day (`ScheduleResolver.inForce`) and its periods for the
   branch;
2. step through each period from its start in steps of the service length (or `default_minutes`);
3. drop times that overlap a live appointment of that doctor;
4. stop at `max_per_period` (booked plus walk-ins) unless `allow_over`.

Nothing is reserved for walk-ins (clarified 2026-11-12): every free time can be booked ahead.

Overnight periods (ending after midnight) keep the start day.

**Rationale.** Works offline, instant, uses the rules already tested in slice 003.

## R9. Time clashes are found on each PC and shown, not resolved by the server

**Decision.** A pure rule `ClashFinder` marks live appointments of the same doctor and day whose times
overlap and that were made on different PCs (`device_id`). The calendar shows the mark; each PC
raises one in-app alert per clash (id derived from the two appointment ids, so it is raised once).
Moving or cancelling one appointment clears the mark everywhere, because the mark is recomputed from
synced data.

**Rationale.** No server trigger, no stored flag to merge, and the same answer on every PC. The full
conflicts screen is slice 010's.

**Alternatives.** A server trigger writing `status = 'conflict'` (loses the real status and needs the
internet before anyone sees it).

## R10. Records of what happened

**Decision.**
- `queue_moves` (insert-only, synced and readable): one row per move, urgent mark, "called again
  later" and undone arrival, with the reason code and text, who and when. The owner reads it on the
  queue screen.
- `audit_log` (insert-only, existing): one row per sensitive action, as the constitution requires:
  queue move, cancellation, time change, no-show, undone arrival.
- `events` (insert-only, existing): booking, arrival, call, done, cancellation, no-show and
  confirmation call (`event_type_key`s added in this slice).
- Confirmation calls are stored on the appointment (`confirm_state`, `confirm_at`, `confirm_by`) plus
  an event per call, rather than in their own table.

**Rationale.** Constitution V (reason + audit row) and the Phase 2 need for history (events), with the
fewest tables.

## R11. Permissions

**Decision.** Two new permission keys: `appointments.manage` (book, change time, cancel, confirm,
mark no-show) and `queue.manage` (arrival, walk-in, call, in the room, done, move, urgent). The
receptionist and owner role templates get both. Changing a doctor's booking settings needs
`doctors.manage`; the clinic rules need `settings.clinic` (both owner-only today). The server checks
the same keys in `merge_row` and the insert policies.

## R12. Screens and where they live

**Decision.**
- **Calendar** (rail item, today "Soon"): day columns per doctor, the week of one doctor, and the
  "Confirm tomorrow" tab.
- **Queue** (rail item, today "Soon"): Arrivals (today's booked), Queue (per doctor or all), Done.
- **Book**: a side sheet opened from anywhere with **Ctrl+B**, from the calendar, and from a patient's
  profile.
- **Booking settings**: a fourth tab in the doctor profile.
- **Clinic rules**: two new sections in Clinic settings.

Shortcuts: Ctrl+B book, Ctrl+Shift+W walk-in, Enter on an arrivals row marks arrived, Ctrl+Enter
calls next. Full contract in `contracts/ui-contract.md`.

## R13. "Confirm tomorrow" means the next working day

**Decision.** The list shows the next day after today on which the branch has at least one booked
appointment, so a Thursday afternoon list in Egypt shows Saturday, and a Thursday list in Saudi Arabia
shows Sunday, without a weekend setting.

**Rationale.** Derived from data, nothing more for the owner to set, right for both markets.

## R14. Performance

Live queries per branch and day, with server and local indexes on `(org_id, branch_id, date)` and
`(org_id, doctor_id, date)`. Targets: every action under 1 s on screen with 60 tickets and 6 doctors
(SC-005); the free-time calculation under 50 ms for a 6-hour period.

## R15. Offline test

Two PCs offline for an evening: book, arrive, walk in, move, call; one clash on purpose; reconnect.
Checks: no repeated ticket number, the same order on both, the clash shown on both, every move in
`queue_moves`. Runs with slice 002's PowerSync instance (tag `sync`), as in slice 003.

## R16. Walk-ins are decided by the receptionist, with a "how busy" line

**Decision (clarified 2026-11-12).** No places or time are reserved for walk-ins. When she adds a
walk-in, the step shows `DoctorBusy.of(day, now)`: the number waiting, the next free time between
today's bookings (from `FreeTimes` with the doctor's default length), and the number still booked
today. The period maximum (`max_per_period`) still applies when the owner set one.

**Rationale.** Reception knows the doctor's pace and the waiting room better than a fixed share; the
owner asked for walk-ins to be handled dynamically. The line gives her the facts to decide in a second.

**Alternatives.** A number of places per period, or a share of the period's time (both rejected by the
owner).

