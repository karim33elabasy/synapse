# Research and decisions: Cash Day and Today Screen (slice 006)

Each decision gives the choice, why, and what was rejected. They follow the constitution (III money is
append-only, II offline-first, IV the database is the authority, VI the reception UX contract), the Master Plan
(§6.6, §7.2, §7.8) and the three clarifications (one drawer per PC, blind count, difference threshold). The
owner's direction for this plan: *"premium UI and UX, the Supabase logic too, every scenario a clinic in Egypt or
the Gulf can meet, chosen in settings, best practices."*

## R1 · A drawer is a cash account that belongs to one PC

- **Decision**: a new `cash_accounts` table (Master Plan §6.2) holds every place money can sit: `drawer`, `safe`,
  `bank`, `owner`, `wallet`. Each PC's drawer is a `drawer` row with `device_id`; the PC creates it on the first
  opening with a deterministic id (`DeterministicId.of(org, 'drawer:<device id>')`), so a re-registered PC that
  re-opens never makes a second drawer. The owner names the other accounts (e.g. "CIB current account", "Safe",
  "Dr. Ahmed (owner)").
- **Why**: clarification 1 (one drawer per PC); transfers need named destinations; slices 1B (expenses, payouts)
  reuse the same accounts.
- **Rejected**: a drawer column on `devices` (no place for banks and safes); a free-text destination on transfers
  (no totals per destination).

## R2 · Every cash-day row is insert-only, through `record_money`

- **Decision**: `cash_days` (opening), `cash_day_closings` (closing) and `cash_transfers` are insert-only and
  uploaded through `record_money` (extended), like the slice 005 money rows. A day is open while it has no closing
  row. A transfer is reversed by a new transfer that points to it (`reverses_transfer_id`), never deleted.
  `payments.cash_day_id` (present since slice 005, always null until now) is set on the PC.
- **Why**: constitution III ("cash days and transfers are insert-only; a day is closed when it has a closing
  row"); the same keep-and-flag door means a closing made offline by a member turned off meanwhile is kept and
  flagged, never lost.
- **Rejected**: a `status` column on `cash_days` updated at close (needs a merge rule, two PCs could disagree).

## R3 · Expected cash is computed, never stored or typed

- **Decision**: expected cash of a day = `opening_minor`
  \+ Σ `payments.amount_minor` of that day whose method kind is `cash` (payments and deposits positive, cash refunds
  negative)
  − Σ `cash_transfers.amount_minor` out of the drawer of that day (a reversal adds it back).
  Credit use (no method) and non-cash methods never count. The same SQL runs on the PC (closing screen, Today
  card) and on the server (`v_cash_day`). The closing row stores `expected_minor` as a snapshot of what the PC
  saw, and the server re-checks it (R6). Expenses and doctor payouts (slice 1B) add `− Σ` terms later.
- **Why**: FR-006, SC-001 ("expected equals the sum of its rows"); a snapshot lets the owner see what the
  receptionist saw, and the server check catches rows that arrived late.

## R4 · Blind count, with a denomination helper

- **Decision**: opening and closing ask for the counted amount **before** showing the previous closing or the
  expected cash (clarification 2). Counting can be done with a **denomination helper**: a grid of the currency's
  notes and coins with a count per row and a running total, so the receptionist counts the drawer on screen
  instead of on paper. The grids per currency are data (`core/region`):

  | Currency | Notes and coins in the helper |
  | --- | --- |
  | EGP | 200, 100, 50, 20, 10, 5, 1 (note and coin), 0.50, 0.25 |
  | SAR | 500, 200, 100, 50, 20, 10, 5, 1, 0.50, 0.25 |
  | AED | 1000, 500, 200, 100, 50, 20, 10, 5, 1, 0.50, 0.25 |
  | KWD | 20, 10, 5, 1, 0.500, 0.250, 0.100, 0.050, 0.020, 0.010, 0.005 |
  | QAR | 500, 100, 50, 10, 5, 1, 0.50, 0.25 |
  | BHD | 20, 10, 5, 1, 0.500, 0.100, 0.050, 0.025, 0.010, 0.005 |
  | OMR | 50, 20, 10, 5, 1, 0.500, 0.100, 0.050, 0.025, 0.010, 0.005 |

  The owner turns the helper on or off and hides denominations the clinic never sees (Settings → Cash day).
  Only the total is saved (with the per-denomination counts as `details` for the owner's eye).
- **Why**: a blind count stops "type the expected number"; counting on screen is faster and shows the arithmetic,
  which matters in currencies with three decimals (Kuwait, Bahrain, Oman).
- **Rejected**: storing counts per denomination as rows (no use beyond the closing).

## R5 · The working date and late-night clinics

- **Decision**: the working date is chosen at opening, defaulting to "today" by the clinic's **day change hour**
  (Settings → Cash day; default 04:00): before that hour, "today" is still yesterday's date. A day left open from
  an earlier date must be closed (blind count, reason) before a new one opens on that PC (FR-011).
- **Why**: Egyptian and Gulf clinics often work past midnight (evening shifts to 1–2 a.m.); Ramadan hours shift
  later still. One setting covers all of it.
- **Rejected**: calendar date only (splits one evening into two days).

## R6 · What the server checks and flags (never refuses)

`record_money` gains three tables and these rules (each writes a `review_flags` row, never a refusal):

| Rule | When |
| --- | --- |
| `late_entry` | a payment or transfer arrives whose `cash_day_id` already has a closing that reached the server first |
| `cash_difference` | a closing's `|counted − expected|` is above the clinic's threshold (clarification 3) |
| `expected_mismatch` | a closing's `expected_minor` differs from what the server computes from the rows it holds then (a row was missing on the PC) |
| `no_permission`, `member_disabled`, `licence_expired` | as in slice 005, for the new tables (`cash.manage`) |

The owner decides each in "To review" (slice 005 screen). Reversing a late entry or a difference is a new row on
the **current** open day (a correction is never written into a closed day).

## R7 · Clock guard

- **Decision**: opening and closing are refused on the PC when its clock is earlier than the last server time it
  has seen (`ServerTimeService`, slice 002) (FR-003, constitution III). The message says what to fix ("Set the PC's
  date and time, then try again").
- **Why**: a back-dated clock could open a day "yesterday" and hide money.

## R8 · Transfers and destinations

- **Decision**: `cash_transfers`: from the open day's drawer to a `cash_accounts` row (bank, safe, owner, wallet).
  A transfer above the expected cash asks to confirm (FR-013). Only `cash.oversee` (Owner) reverses one. The
  closing suggests a transfer of everything above the **float** (Settings → Cash day: amount to keep in the drawer
  for change, default 0 = off), e.g. "Keep 500.00 for change; move 4,250.00 to the owner?".
- **Why**: covers "drawer to bank", "drawer to owner" and the very common "drawer to the safe" in Gulf clinics;
  the float suggestion is what experienced receptionists do anyway.

## R9 · Settings (the owner's "choose it in settings")

A new **Settings → Cash day** section (in the Money and receipts screen), saved through `set_clinic_rules`
(`settings.cash`):

| Setting | Values | Default |
| --- | --- | --- |
| Difference that goes to To review | an amount in the clinic currency | 50.00 (EGP, SAR, AED, QAR); 5.000 (KWD, BHD, OMR) |
| Require an open day before collecting cash | on / off (off = cash is still attached to a day opened automatically with opening 0 and a "To review" flag) | on |
| Day change hour | 0–6 | 4 |
| Float to keep in the drawer | amount or none | none |
| Count with notes and coins | on / off; hidden denominations | on; none hidden |
| Print the closing report on close | on / off | on |
| Non-cash methods to check at closing | which methods show a "matches the bank / machine" tick | card and transfer kinds |
| Transfer destinations | add, rename, turn off (banks, safe, owner, wallet) | "Owner" |
| Home screen | Today screen for: receptionists only / everyone | receptionists only |

All settings are data; nothing branches by country in code (constitution IX). The country preset (slice 004)
fills the threshold and denominations from the currency.

## R10 · The Today screen

- **Decision**: a new `today` feature at route `/today` (replacing the "coming soon" placeholder). Layout,
  desktop: a header with the date, cash day chip and sync state; a row of five large action tiles with their
  shortcuts (`F2` New patient, `F3` Book, `F4` Check in, `F9` Collect, `F6` Queue; the keys the screens already
  use); below, two columns: **start side** today's appointments (next first, status chips, arrive in place) and
  the queue per doctor (count waiting, now in the room); **end side** the money card (collected today on this
  PC's day, by method, expected cash) and the **colleague** panel. Tablet: one column, tiles in a 3+2 grid.
  Every number is a live query (FR-017).
- **Why**: Master Plan §7.2; constitution VI.
- **Rejected**: making the queue screen the home (no money, no guidance).

## R11 · The two guided flows: fixed steps, state on the PC

- **Decision**: a small pure rule `GuidedFlows.of(state)` builds the steps from live data:
  - **A patient arrives** (for each ticket arrived in the last 2 hours whose flow is not done): confirm the phone
    (opens the patient sheet) · collect the fee (when the invoice at arrival is open; shows the amount) · "Number
    5 for Dr X" (opens the queue) — each step is done when its condition holds (phone confirmed tick, invoice paid,
    seen) or skipped.
  - **A patient leaves the doctor** (for each ticket marked done today without a recorded visit): enter what the
    doctor wrote (opens Record visit) · collect the rest (shows what is owed) · book the next visit (opens booking).
  - **Start of day**: open the cash day. **End of day** (after the last working period of today): N still waiting ·
    count the drawer · close the day.
  Ticks and skips are kept in a local-only table (`guided_steps`), so they survive a restart and never sync.
- **Why**: FR-018–FR-020; the data-driven engine is slice 013, so the rule is code now but already returns
  "steps as data" (trigger, text key, action, done).

## R12 · Carried over from slice 005

- **Logo**: upload from Settings → Money and receipts to the `clinic-brand` bucket (created in slice 005) as
  `<org>/logo.png|jpg`, ≤ 512 KB; `brand.logo_path` saved through `set_clinic_rules`; each PC downloads it once
  (and when the path changes) into its app data folder; receipts, slips and closings print it; offline uses the
  cached file.
- **"Owes" history entry**: the arrival prompt writes one `balance_reminded` event per arrival.
- **Diagnosis list**: a "Diagnoses" tab in Settings → Services and prices: add, rename (both languages), turn off
  (catalog items of kind `diagnosis`, through `merge_row`, `catalog.manage`).

## R13 · Permissions

- `cash.manage` (open, close, transfer): Owner and Receptionist. `cash.oversee` (reverse a transfer, close another
  PC's day from the owner's PC, see every PC's days): Owner. Both editable in Settings → Money and receipts →
  roles (the slice 005 role card).

## R14 · Admin console

- **Decision**: the Billing health tab gains a **Cash days** block: days open for more than 24 hours, closings in
  the last 30 days, differences above the threshold, late entries; counts only (no amounts). One new field in the
  clinics list: "days left open".
- **Why**: support can see a clinic that never closes its days; privacy as in slice 005.

## R15 · Tests (owner's budget: small)

- Rules: `CashMath.expected`, `CashMath.difference`, `WorkingDate.of(now, changeHour)`, denominations totals,
  `GuidedFlows.of` (6 cases).
- Data (TestDatabase): open, collect cash and card, transfer, close; a closed day refuses new money; the next day
  opens (3 cases).
- One widget flow: blind closing (count → expected shown → reason → closed).
- pgTAP `cash_security.test.sql`: no direct writes; isolation; late entry flagged; difference above threshold
  flagged; expected mismatch flagged; reversal of a transfer by a receptionist flagged `no_permission` (6 checks).
