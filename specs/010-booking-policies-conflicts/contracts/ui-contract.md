# UI contract: All booking policies and conflicts

Arabic first (RTL), English second; every string in `assets/translations/{ar,en}.json`. Western or Eastern digits
follow the region setting (Kuwait case). Every tap target ≥ 48 px, desk usable with mouse only, keyboard only, or
touch. No screen awaits the network.

## Routes

| Route | Who | Replaces |
|-------|-----|----------|
| `/` → Desk | any member with `appointments.manage` or `queue.manage` | slice 006 Today |
| `/room` | members whose home is `room.use` (Doctor role) | — |
| `/settings/booking` | `booking.settings` | doctor booking settings sheet |

## Desk (one screen) — `features/desk/presentation/desk_page.dart`

```
┌ Top bar: branch · date · sync dot · [F2 Walk-in] [F3 Phone booking] · search ─────────┐
├ Doctor cards (wrap grid) ─────────────────────────────┬ Do now (right in LTR, left RTL) ┤
│ Dr name · room · In room: patient · Next: #12 Mona    │ ● Dr Sara is ready — Next in    │
│ waiting 4 · [Next in] [Out] · Ready badge · period 18/25│ ● Ahmed out — To pay 350       │
│ conflict chip (if any)                                 │ ● Mona waiting 34 min          │
├ Arriving now (booked, due within 30 min, not arrived) ─┤ … (max 7, "Show all")          │
│ name · time/# · doctor · [Arrived]                      │                                │
├ Day strip: one row per doctor, periods as bars, bookings as dots, extras ringed ─────────┤
└──────────────────────────────────────────────────────────────────────────────────────────┘
```

| Element | Behaviour |
|---------|-----------|
| Walk-in (F2) | sheet: patient search/new (name+phone), doctor (only those working now), fee → creates appointment `walk_in` + ticket + visit fee item; ≤ 3 taps for a known patient |
| Phone booking (F3) | sheet: name + phone only (sets `needs_completion`), doctor, day; shows the doctor's policy: times grid (fixed), period list with load "18/25" (period), next number "#19" (order) |
| Next in | `planNextIn`; on `Changed` show snackbar "Already changed — refreshed"; on `Done` snackbar with **Undo** (5 s) |
| Out | marks in-room done; if items unpaid, a To pay item appears at the top of Do now |
| Arrived | if `needs_completion`, opens the short completion form first; fee-on-arrival per clinic rules |
| Do now item | one primary action button; tapping does the thing, not navigates, where possible |
| Full period | button text changes to "Full — Add extra" (with permission) or "Full — Ask approval"; reason picker required |
| Conflict chip | opens the conflict sheet: what clashes, actions Move / Cancel / Keep both (keep = no change, stays listed) |

States: loading skeleton ≤ 300 ms; empty "No doctors working now — open schedules"; offline banner never blocks.

## Room — `features/room/presentation/room_page.dart`

Large-type tablet/PC view for one doctor: current patient (name, age, alerts), next 3, **Ready for next** (big
button, sets `room_signals`), record services (when `work_mode` allows or always for the doctor), patient file
read-only beyond own visits. No booking, money, or other doctors.

## Booking policies — `settings/presentation/booking_policies/`

Tree: Institution → Branches → Departments → Doctors. Each key shows value + "from Branch" tag; edit → if lower
levels override, dialog **Apply to lower levels?** [Keep theirs] [Apply to all] [Choose…]. "Go back to following"
on any overridden key. Plain-language labels, e.g. "Patients come by number" for `booking_order`.

## Shortcuts

F2 Walk-in · F3 Phone booking · Ctrl+F search · Enter on a doctor card = Next in · Ctrl+Z within 5 s = Undo.

## Golden / widget tests

`desk_page_test` (AR + EN, 1366×768 and 1920×1080), `doctor_card_test` (states: idle, ready, conflict, full),
`do_now_list_test` (ordering, disappears when resolved), `room_page_test` (doctor scope), `booking_policies_test`
(apply-down dialog).
