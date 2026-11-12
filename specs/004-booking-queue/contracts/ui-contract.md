# UI contract: Booking and Queue (slice 004)

Design system only (`docs/DESIGN_SYSTEM.md`): shared widgets, tokens, both themes, RTL and LTR, the
screen checklist of §13. Every screen works by keyboard. Times follow the clinic's clock setting
(12 or 24 hours); dates and days follow the clinic's time zone and week start.

## Routes

| Route | Screen | Replaces | Who |
| --- | --- | --- | --- |
| `/calendar` | Calendar: Day · Week · Confirm tomorrow | the "Soon" page for `calendar` | everyone who can see the clinic |
| `/queue` | Queue: Arrivals · Queue · Done | the "Soon" page for `queue` | everyone; actions need `queue.manage` |
| (sheet) | Book an appointment | — | `appointments.manage` |
| `/doctors/:id` | doctor profile gets a fourth tab, **Booking** | — | read for all, edit `doctors.manage` |
| `/settings/clinic` | two new sections: **Region and calendar**, **Booking and queue** | — | edit `settings.clinic` |

## Shortcuts

| Keys | Where | Action |
| --- | --- | --- |
| Ctrl+B | anywhere in the shell | open Book (with the patient if a patient profile is open) |
| Ctrl+Shift+W | anywhere in the shell | add a walk-in |
| Enter | Arrivals list, on a row | mark arrived |
| Ctrl+Enter | Queue | call next for the selected doctor |
| ← → | Calendar | previous or next day (mirrored in Arabic) |
| T | Calendar | today |

## Book (side sheet, 640)

1. **Patient**: the shell search field (name, phone or number); "same person or family member" when
   the phone is shared; "New patient" opens the slice 001 quick register inside the sheet.
2. **Service**: `AppSelect` of active services; shows the length.
3. **Doctor**: only doctors who offer the service (slice 003 `OfferedServices`); the patient's last
   doctor first; the doctor's way of taking patients under the name.
4. **Branch**: hidden with one branch.
5. **Day**: today and the next 13 days as chips with the count of free times; a date field for later.
6. **Time**: free times as a grid of chips grouped by period (morning, afternoon, evening);
   "over the limit" chips only when allowed, marked.
7. **Kind**: New / Follow-up (pre-selected when `FollowUp.isFollowUp`); **How**: At the desk / By phone;
   **Notes** (optional).
8. **Save** (Enter): says what is missing when it cannot save. After saving: a toast with
   "Ahmed — Monday 18:30 with Dr. Hala", and the sheet closes.

Warnings: "already booked today with this doctor" (continue or open it); "Dr. Hala doesn't work on
Friday" with the next working days as chips.

## Calendar

- **Day**: one column per doctor of the branch (filter by specialty); the doctor's working periods as
  a light band; appointments as blocks coloured by status (legend at the top); a "Time clash" badge
  in `danger`; "Late" in `warning`. Drag to move (keyboard: select, then "Change time"). Click a
  block: a side sheet with the details and Arrived, Change time, Cancel, Didn't come.
- **Week**: one doctor's week in `AppWeekGrid` with the appointments of each day.
- **Confirm tomorrow**: the list of `NextWorkingDay`'s booked patients (time, doctor, phone, state);
  per row Confirmed, No answer, Cancel (reason). The heading names the day ("Saturday 14 November").
- **End of day**: when late appointments remain after the doctor's last period, a bar offers
  "Mark 3 as didn't come".

## Queue

- **Arrivals**: today's booked patients not yet arrived, by time, with search; Enter or "Arrived".
  After arrival: the ticket number in display size and one line: "Ahmed is A-12 with Dr. Hala —
  3 before him".
- **Queue**: a doctor picker (all doctors as tabs or a select); four groups: Waiting (ordered by
  `QueueOrder`, each with its place number, ticket, name, due time, urgent mark), Called, In the room,
  Done (today). Big **Call next**; per row: In the room, Done, Called again later, Left, Move up,
  Move down, Urgent. Moves and urgent ask for a reason (`showAppReasonDialog` with the clinic's
  list).
- **Walk-in**: from the Queue header and Ctrl+Shift+W: patient (or new), doctor, then the "how busy"
  line ("2 waiting · next free time 20:00 · 4 more booked tonight") and Add. Nothing is reserved for
  walk-ins; when the owner's period maximum is reached: "The period is full", with "Add anyway" only
  when allowed.
- **Places**: under `booked_when_due` the waiting list refreshes each minute and shows each patient's
  current place.
- **Moves**: a link "Changes today (5)" opens the list of today's queue moves with who, when, why.

## Doctor profile › Booking tab

Way of taking patients (segmented: Fixed time · Walk-in only · Mixed), queue order (First due, first
served · Booked patients first once their time comes · Booked patients always first, each with a
one-line example), default length, most patients per period (blank = no limit), going over allowed, minutes
late before "didn't come", follow-up window. Each field has a one-line hint. "Use clinic defaults"
resets the doctor to the clinic's values.

## Clinic settings

- **Region and calendar**: Country (the seven markets first, then all); Time zone; First day of the
  week; Clock (12 or 24 hours); Currency (read-only with the reason once prices exist). Changing the
  country shows what it will set before applying.
- **Booking and queue**: the clinic-wide booking defaults (the same fields as the doctor tab) with
  "Apply to all doctors"; the two reason lists (move, cancel) with add, rename (per language), reorder
  and hide.

## States

Every list has loading, empty (with the next step: "No bookings today — press Ctrl+B to book"), and
failure states. Offline needs no special state: the sync status already says it.

## Strings

`booking.*` (book sheet, calendar, confirm list, reasons), `queue.*` (arrivals, queue, moves, walk-in),
`settings.clinic.region.*` and `settings.clinic.booking.*`; glossary rows for every key.
