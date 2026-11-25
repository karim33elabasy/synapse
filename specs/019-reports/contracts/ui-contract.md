# UI Contract: 019

Binding rules for every screen here are those of 016–018's UI contracts (`docs/DESIGN_SYSTEM.md`): only `App*`
components and tokens; light and dark; Arabic (Egyptian, Egyptian male, Gulf, MSA) and English, RTL and LTR; checked at
1366, 1024 and 800 wide; the five data states (loading, empty, error, partial, full); keyboard only; a local action
answers within 100 ms; nothing dental-only; every setting, tile and column heading has an `AppDescription` or an
`AppInfoTip` (the help rule) that says what is counted and from which date.

**Visibility (FR-003, FR-004).** For a member without `reports.money_ads`, nothing on any Growth screen shows ad spend,
ROAS, the campaign filter, ad alerts, the weak-ad suggestion, message cost, the "Synapse earned you" card, the
"brought back" amount or Weekly reports — the widgets are not built, not merely hidden. Without `reports.growth` the
Growth section is not listed. No Growth figure appears on Today, Desk, Inbox, Automation or a person's profile; the
only new things reception sees are "Do now" call lines made by a suggestion and the lost-reason list.

**Wording.** "Synapse earned you" («Synapse كسّبك»), never "caused", "brought you because of"; each figure says what it
counts ("money paid by people Synapse brought or brought back; each payment counted once; some of them might have come
anyway", FR-015). Figures are exact money from the clinic's currency helper; ROAS as "×1.8" left to right in Arabic too
(018).

**Before screens are coded, an HTML mock-up of the Growth section** (`specs/019-reports/mockup/growth.html`: the card,
the dashboard with alerts and suggestions, the earned detail, the funnel, flows and messages, a weekly report) is shown
to the owner for approval, like 016–018.

## Reports tab (change)

A **Growth** section («النمو») listed **first** for `reports.growth`: entries Growth dashboard (with the card for
`reports.money_ads`), Funnel, Flows and messages, Weekly reports (`reports.money_ads`), and From ad to cash (018, moved
here from Money for `reports.money_ads`; Money keeps a link). Today's summary and the Phase 1 reports are unchanged
(FR-001).

## Growth dashboard (`/reports/growth`)

(sample clinic, October 2026, opened on 25 November)

```text
┌─ Growth ─────────────────────────────── [Last month ▾] [All branches ▾] ┐
│ ┌ Synapse earned you ─────────────────────────────────────────────────┐   │
│ │ October 30,000 £ ⏳ · 22 people   Since 1 Sep 32,000 £ · 23 people    │   │
│ │ ▸ New patients from ads 25,500 · Follow-up flows 500 · Brought back 4,000│
│ │ Spent through Synapse 13,785.50 → after it 16,214.50                  │   │
│ │ Money paid by people Synapse brought or brought back… [How is this counted?] │
│ │ Since the start prepared 25 Nov 05:10                       [Open ›]  │   │
│ └──────────────────────────────────────────────────────────────────────┘   │
│ Alerts (2)  ⚠ Ad «Checkup 50%» spent 3 days, no lead [Open ad] [Hide 7 days]│
│ Tiles: Leads 37 ▲12% · Bookings · Arrivals · Revenue · Spend · ROAS ×1.8 ·  │
│        Pending money · Recall not booked 5 · Unanswered 5 waiting, 2 late · │
│        WhatsApp number: High · 2K a day · read 25 Nov 03:20                 │
│ Suggestions  [Call 5 people for recall] 4,000 £ estimate [Make call tasks] … │
└───────────────────────────────────────────────────────────────────────────┘
```

- **Period** (`AppSegmented` presets today, this week, last week, this month (default), last month, and two
  `AppDateField`s for a custom range ≤ 400 days) and **branch** (`AppSelect`); the previous period of the same length
  is compared on every tile (`AppDeltaChip`, new). Spend, ROAS and the number say "whole clinic" with a branch chosen.
- **Card** (`reports.money_ads` only, `AppCard` + `AppKpiTile`s): this month and since the start, people behind each,
  three parts, "also" never added, "still counting ⏳" (`AppValueMark`, 018), spend and after-spend line, the plain
  sentence and **How is this counted?** (`AppSideSheet`: the three parts, the 90 / 120-day windows, the order, refunds,
  what never counts). "Since the start … prepared on …" from the server's months; offline the PC's month with the
  same mark. A new clinic: zero with "Synapse starts counting from [date]".
- **Tiles** (`AppKpiTile` + `AppDeltaChip`): the ten of FR-018 in that order; each opens its list with the same
  period and filter (FR-019): leads → the people list filtered; bookings, arrivals → the Appointments report (015);
  revenue → Income (015); spend, ROAS → From ad to cash (018) on the same period; pending money → a people sheet
  (balances, planned services); recall not booked → a people sheet with **Make call tasks**; unanswered → the Inbox's
  waiting list; WhatsApp → Settings › Messages. A figure that cannot be computed: "—" with the hint (FR-021): "ads not
  connected", "this period needs the internet", "not read yet".
- **Alerts** (`AppBanner` per alert, warning tone, word + icon): the sentence, what to do, the button to the right
  place, **Hide for 7 days** (asks nothing; undo in the snackbar). "Checked on this PC" mark for provisional ones (R19).
- **Suggestions** (`AppSuggestionCard`, new): sentence with the count, money at stake with "estimate" mark, the
  button, a menu **Done** / **Not now** (14 days). Ordered by money at stake. None → "Nothing to suggest now" with the
  reason (FR-036 US6-5). A button the member cannot use says what to ask ("Ask the Synapse team to turn it on").
  **Make call tasks** asks once (`AppDialog`): "Make 12 call tasks for reception? People who already have one are
  skipped." → snackbar "12 call tasks made".

## Synapse earned you › detail (`/reports/growth/earned`)

- Months since the start (table: month, ads, flows, brought back, total, spend, after spend, marks), each month opens
  its people; a part opens its people.
- **People** (`AppSideSheet` 560): name, part, source (ad name / flow name), counted payments and refunds with dates,
  "also" reasons; each row opens the profile. 50 a page.

## Funnel (`/reports/growth/funnel`)

- Filters: period (cohort by first contact), branch, source (all, from ads, boosted post, direct, unknown), campaign
  (`reports.money_ads` only).
- `AppFunnel` (new): six steps with counts, step-to-step and overall shares, "skipped" counts; accessible as a table.
  Median first message → booking.
- **Why people were lost** (`AppTable`): reasons from the list, "other (written)", not interested / stop, can't reach,
  went quiet, AI concerns of people who did not book; each row opens its people.

## Flows and messages (`/reports/growth/flows`)

- Line on top: "Synapse brought you back **3** patients this month (**3** since the start)" and, for
  `reports.money_ads`, "who paid 4,000 £".
- Groups (new leads, bring back, next treatment, reminders and care) with totals; per flow: entered, sent, delivered,
  read, replied, not interested / stop, booked after, arrived after, money "after the flow" (017's words), message
  cost (`reports.money_ads` only). A flow opens its 017 flow screen.
- **Messages** (`AppTable`, sortable): per step and template the rates; a warning chip with the sentence and a link to
  the step (FR-027). Sort by stop rate from the quality alert's button.

## Weekly reports (`/reports/growth/weekly`, `/reports/growth/weekly/:week`; `reports.money_ads` only)

- List: weeks newest first (52 on the PC), state chip (Ready, No activity, Clinic off), late-entries mark.
- A report: the frozen figures with the week before (`AppDeltaChip`), earned with parts, alerts open in the week, the
  top 3 suggestions with their buttons (pressing re-checks the rule and says "No longer needed" when it does not hold),
  "1 late entry arrived after this report was prepared"; "Prepared Saturday 7 Nov 05:10". Opens offline.
- The notice: bell line "Your weekly report is ready" and the Windows notice (016); opening it closes the notice.

## Changes elsewhere

- **Journey "Mark lost"** (patients, 016): `AppSelect` of the nine reasons + optional note; required reason; older
  journeys show their text as "Other (written)".
- **Flow settings** (Automation, 017): "Report group" `AppSelect` with help ("Reminders and care never count in
  'Synapse earned you'"), suggested value preselected; `automation.manage` only.
- **Role editor:** `reports.growth` in the Reports group; turning it on turns on `inbox.view` and `automation.view`
  with a line saying why; turning either off turns `reports.growth` off.
- **Desk "Do now":** a suggestion's call shows "Call Ali — recall not booked (suggestion)".

## Admin console (`admin/index.html`)

- **Overview › Growth card** (all clinics): earned this month, open alerts by kind (count chips), last weekly report
  date, last daily run; a row opens clinic › Growth.
- **Clinic › Growth:** start date (editable, reason asked), week start, thresholds table (default, clinic value, reset),
  months table, alerts of 30 days, weekly reports list, **Prepare now**; every change to `platform_audit`.

## New shared components (gallery first)

| Component | Notes |
|---|---|
| `AppDeltaChip` | change against the previous period: arrow icon + signed number + percent + word ("up", "down", "same"); neutral colour unless told which way is good; "—" when the previous is zero |
| `AppFunnel` | horizontal steps with bars, counts, shares and skipped counts; keyboard focus per step; table semantics |
| `AppSuggestionCard` | icon, sentence, figure, money mark, primary action (or the "ask" line), overflow menu; loading skeleton |

Golden pictures: each in light and dark, Arabic and English.

## Strings

`lib/core/strings/growth_strings.dart` (`GrowthStrings`, keys `growth.*`), with the explanation of every figure, each
alert's sentence and action, each suggestion's sentence and button, the "How is this counted?" sheet and the nine loss
reasons. Glossary rows: Synapse earned you, brought back, report group, still counting, funnel, went quiet, pending
money, recall not booked, money at stake, weekly report.
