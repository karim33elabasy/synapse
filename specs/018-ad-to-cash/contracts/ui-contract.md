# UI Contract: 018

Binding rules for every screen here are those of 016's and 017's UI contracts (`docs/DESIGN_SYSTEM.md`): only `App*`
components and tokens; light and dark; Arabic (Egyptian, Egyptian male, Gulf) and English, RTL and LTR; checked at
1366, 1024 and 800 wide; the five data states (loading, empty, error, partial, full); keyboard only; a local action
answers within 100 ms; nothing dental-only; every setting and every column heading has an `AppDescription` or an
`AppInfoTip` (the help rule).

**Visibility (FR-024, 017 decision 2).** Ad spend, costs, ROAS and money per ad appear in **two places only**:
**Reports › From ad to cash** in the app (permission `reports.money_ads`: the owner role and the Synapse team) and the
admin console. Nowhere else: not Today, Desk, Inbox, Automation, a person's profile, Settings (beyond the connection
state), any printout or export. A person's profile keeps 016's ad name only.

**Before the report is coded, an HTML mock-up of the report (tree, figures, marks, people drill-down) and of Settings ›
Ads is shown to the owner for approval** (`specs/018-ad-to-cash/mockup/ad-to-cash.html`), like 016 and 017.

## Reports › From ad to cash (`/reports/ad-to-cash`)

Listed first in the Reports tab's "Money" section, only for `reports.money_ads`. Arabic name «من الإعلان للخزنة».

```text
┌─ From ad to cash ──────────────────────────────────── [October 2026 ▾] [New people only ▾] ─┐
│ Spend updated 26 Oct, 03:20 · Sample data                                                      │
│ ┌ Spend ───┐ ┌ New leads ┐ ┌ Booked ┐ ┌ Paying ┐ ┌ Paid (90 days) ┐ ┌ ROAS ┐ ┌ Tracking ────┐ │
│ │ 18,400 £ │ │ 40       │ │ 22     │ │ 14     │ │ 61,500 £ ⏳     │ │ ×3.3 │ │ Ad 32 · Direct│ │
│ └──────────┘ └──────────┘ └────────┘ └────────┘ └────────────────┘ └──────┘ │ 5 · Unknown 3 │ │
│ Campaign / ad set / ad      Spend  Conv. (Meta) Leads Booked Came Paying Paid 90d  Total  Cost/  ROAS│
│ ▾ Implants — Oct            9,200    41 (44)     18    10     8     6   31,000  33,500  1,533  ×3.4│
│   ▾ Cairo 25–55             5,100    22 (23)     10     6     5     4   21,000  …                  │
│       ad «Implant offer»    3,000 …                                            [People ›]           │
│ ▸ Braces …                                                                                      │
│ Ad not in a connected account   —     3            3     1 …                  —                    │
│ From a boosted post             —     2 …                                                          │
│ Direct message · Unknown        (counts only, no cost)                                             │
└──────────────────────────────────────────────────────────────────────────────────────────────────┘
```

- **Period** (two `AppDateField`s with month presets in an `AppSegmented`; default the last full month): people counted by their
  first-touch date (decision 5), money in their first 90 days and in total.
- **Who** (`AppSegmented`): **New people** (default) · **New and returning via ad** (decision 6, FR-018).
- **Key figures** (`AppKpiTile`, new; the Reports tab's figure cards are not reused because they carry no marks): spend, new leads, booked, paying patients, paid in 90 days, ROAS, and the
  **tracking rate** tile (known ad · direct message · unknown, as numbers and a bar with its accessible table).
- **Tree table** (`AppTreeTable`, new): campaign → ad set → ad; each parent is the sum of its children (FR-016).
  Columns: spend (account currency), conversations (ours, Meta's in brackets, FR-020), new leads, booked, came,
  paying, paid 90 days, paid total, cost per lead, cost per booking, cost per paying patient, ROAS. Narrow widths
  keep the name, spend, paying, paid 90 days and ROAS and move the rest into the row's detail sheet. Sort by any
  column; the tree keeps its levels.
- **Marks** (`AppValueMark`, new; word + icon, never colour alone): "may still change" on spend of days younger than
  7 days; "still counting ⏳" on 90-day figures of a period ended less than 90 days ago; "last month's rate" /
  "rate not entered"; "removed at Meta" on an ad; "sample data" on the whole page in a sample clinic.
- **Dashes** (FR-021): "—" with an info tip naming why ("no spend in this period", "no bookings yet", "no rate").
- **Currencies** (FR-022): when the account's currency differs from the clinic's, spend shows in its own currency
  and costs and ROAS in the clinic's, with a line "1 USD = 50.10 EGP (October rate)".
- **Time zones:** when the ad account's zone differs from the clinic's, a muted line says so.
- **Buckets** under the tree: "Ad not in a connected account", "From a boosted post", "Direct message",
  "Unknown" (FR-019), outcomes only.
- **Also touched**: in an ad's detail sheet, "Also touched N people (their first ad was another)"; never in totals.
- **People of an ad** (`AppSideSheet` 560, FR-023): name, stage chip (Lead, Booked, Came, Paid), first-touch date,
  paid 90 days, total; each row opens the profile. 50 a page.
- **States:** no connection → empty state "Ads are not connected yet. The Synapse team connects your ad account" (no
  button for the owner); broken or old (> 36 h) → `AppBanner` warning "Spend not updated since 23 Oct. The Synapse
  team has been told." in plain words (FR-041); offline → the figures from this PC with "Spend updated on …" (FR-026).
- **No print, PDF or Excel** button (R24).

## Settings › Ads (`/settings/ads`)

Visible to every member with `settings.clinic` (state only) and to `reports.money_ads`:

- Connection: state chip (Not connected, Connected, Sample, Broken + reason in words), ad account names with
  currency and time zone, dataset name, last pull. **No token field, no money** (US1-5).
- **Send outcomes to Meta** (the settings switch row used by Settings › Messaging rules, `reports.money_ads` only, written offline through `merge_row`):
  description "When people who came from a Meta ad book, come or pay, the clinic tells Meta (numbers are scrambled
  first; nothing medical is sent), so Meta finds more people like them". Every clinic, Gulf included, starts on
  (owner 2026-11-25; the Gulf line "Off until you turn it on" was removed). Turning it on asks once (`AppDialog`) and names what is shared.
- A line "Test mode (Synapse team)" when on.

## Role editor (existing, change)

`reports.money_ads` shown in the Reports group, locked with "Only the clinic owner and the Synapse team" (R25).

## Admin console (`admin/index.html`, new **Ads** card and clinic page)

- **Ads card** (all clinics): state, mode (live/sample), last pull and its result, spend yesterday and this month
  (account currency), tracking rate, outcomes this week (sent / accepted / refused / skipped / too late), alerts with
  their `platform_audit` time (FR-039, FR-040).
- **Clinic › Ads:** connect form (ad account ids, dataset id optional, page id optional, token write-only), the check's
  answer in words, **Connect sample account** with the variant picker, **Go live**, **Reconnect**, **Disconnect**,
  **Pull now** (4 an hour, disabled with the reason), monthly **rates** table (month, from, rate, entered by), **Test
  mode** with the test code (write-only), **Sending** switch, outcomes by reason with a sample of refused ones (hashed
  fields only), pull runs of the last 14 days.
- **Platform › Ads events:** the event map (qualified, booked, arrived, paid → Meta name or "not sent").

## New shared components (gallery first)

| Component | Notes |
|---|---|
| `AppTreeTable` | expandable rows with level indent (start side), sums, sort, keyboard (`→` open, `←` close), sticky first column, accessible as a table with `aria-level` semantics |
| `AppKpiTile` | label, value, a mark, an info tip; loading skeleton |
| `AppValueMark` | a small word + icon next to a value (may still change, still counting, sample, removed, rate) |

Golden pictures: each in light and dark, Arabic and English.

Mock-up notes (T002, 2026-11-25, waiting for the owner's approval): figures, ROAS (×1.8) and "35 / 39" read left to
right in Arabic too; the tree's open/close keys follow the reading direction (→ opens in English, ← in Arabic); the
totals row stays last whatever the sort; at 800 the tree keeps name, spend, paying, paid 90 days and ROAS.

## Strings

`lib/core/strings/ad_cash_strings.dart` (`AdCashStrings`, keys `adcash.*`), with the explanation of every figure
(what it counts, from which date, why it can be a dash). Glossary rows: ROAS, cost per paying patient, tracking rate,
first touch, conversion rate, outcome, dataset, test mode.
