# UI contract: Cash Day and Today Screen (slice 006)

Design system only; strings in `CashStrings`, `TodayStrings`; Arabic (Egyptian, feminine) and English, RTL/LTR;
keyboard complete; desktop first, tablet below 900 px. Premium details: generous spacing, one primary action per
card, numbers in tabular figures, motion only on state change (count reveal, step tick), skeletons while loading,
an empty state with a next action everywhere.

## Today (`/today`, the receptionist's home)

```
┌ Today · Sat 15 Nov ─────────────── [Cash day open · 09:02 ✓] [synced ●] ┐
│ [＋ New patient F2] [📅 Book F3] [✓ Check in F4] [💵 Collect F9] [☰ Queue F6] │
├──────────────────────────────────────┬───────────────────────────────────┤
│ Next appointments                     │ Money today (this PC)              │
│ 10:30 Ahmed M. · Dr Hala  [Arrived]   │ Cash 3,250 · Card 1,200 · …        │
│ 10:45 Mona S. · Dr Hala   [Arrive ▸]  │ Expected in drawer 3,750   [Close] │
│ …                                     ├───────────────────────────────────┤
│ Queue now                             │ Colleague                          │
│ Dr Hala: 4 waiting · in room: Ali     │ ▸ Ahmed M. arrived                  │
│ Dr Fouad: 1 waiting                   │   ✓ Confirm phone  ○ Collect 300 ▸  │
└──────────────────────────────────────┴───────────────────────────────────┘
```

- Tiles are 96 px tall, icon + label + shortcut; focus ring; the five shortcuts work anywhere in the shell.
- Cash chip: grey "No cash day" → button "Open the day"; green "Open since 09:02"; amber "Yesterday's day is still
  open" → "Close it".
- Appointment rows: status chip, "Arrive" in place (same as the arrivals list).
- Colleague panel: cards per flow, steps with a circle that becomes a tick (200 ms), "Skip", one button each;
  collapsed flows show "2 of 3 done".

## Open the cash day (dialog)

Working date (date field, default by the day change hour) → counted amount (money field, or the denomination grid
when the helper is on: rows "200 × [ ] = 0", running total) → Continue → reveal: "Last closing: 500.00 ·
difference +20.00" → reason when different → Open.

## Close the cash day (side sheet)

Step 1 Count (blind): the grid or the amount. Step 2 Review: expected cash (opening, cash in, cash out, transfers),
counted, difference (green 0, amber within threshold, red above) and reason; non-cash methods with "matches the
machine/bank" ticks; float suggestion ("Move 4,250.00 to Owner?" → makes the transfer). Step 3 Done: summary and
"Print closing" (A5/A4). `Esc` goes back a step; `Enter` continues.

## Transfer (dialog)

Destination chips (Owner, Safe, banks…), amount (default the float suggestion), note; above expected → confirm.

## Cash days list (Money → Cash days, owner: all PCs; receptionist: this PC)

Rows: date, PC, opening, expected, counted, difference chip, late entries badge; a row opens the closing report.
Owner actions: "Close this PC's day" for an open day of another PC; "Reverse" on a transfer.

## Settings → Money and receipts → Cash day (new section)

Threshold (money field), require open day (switch), day change hour (0–6 segmented), float (money field or none),
count helper (switch + denomination chips to hide), print closing (switch), methods to check (chips), transfer
destinations (drag-to-reorder list like payment methods: add bank/safe/owner/wallet, rename both languages, turn
off), home screen (segmented: receptionists only / everyone). "Needs internet to save" offline.

## Carry-overs

- Settings → Money and receipts → Receipts: logo picker (drop or choose a PNG/JPEG ≤ 512 KB), preview, remove.
- Settings → Services and prices: a "Diagnoses" tab (list, add, rename, turn off), same look as services.
