# Quickstart: Clinic Expenses (014)

## Prerequisites

- A test clinic in Egypt with two branches and two PCs in branch 1.
- Members:
  - Owner.
  - Receptionist Nour: `expenses.record`, limit 500.
  - Accountant Hala: both permissions.
- X1–X3 applied, and `powersync/sync-config.yaml` deployed.

## Automated checks

- `flutter test test/features/expenses`:
  - month-summary maths;
  - the template due rules;
  - the expected-cash formula.
- pgTAP `supabase/tests/014_expenses.test.sql` through MCP, in a block that rolls back.

## Walks

| Q | Steps | Expected |
|---|---|---|
| Q1 | Nour opens the day with 1,000, collects 600 cash, presses F8 and records Cleaning 150 to "Om Ahmed". | The sheet takes under 20 s. The money card expects 1,450. The closing shows an Expenses line of 150, and the difference is 0 when 1,450 is counted. |
| Q2 | Nour records Hospitality 650. | Save reads "Ask for approval (limit 500)". The owner enters the PIN, and the expense is saved with the approval. |
| Q3 | Offline, Nour records Courier 80 with a photo, then reconnects. | It saves at once, marked "photo waiting". After reconnecting, the photo uploads, PC 2 opens it, and the expense appears there within a minute. |
| Q4 | Hala records Rent 20,000 from the bank with a reference, and Lab 800 from the owner for Dr Sara. | The drawer is unchanged. The bank and owner totals for the day show −20,000 and −800. |
| Q5 | Hala reverses the Lab expense with the reason "Wrong doctor". | A −800 row is added today and linked. The month's net returns to its previous value. A second reversal is not offered. |
| Q6 | The owner sets the templates "Internet, 600, bank, day 10" and "Rent, 20,000, bank, day 1". On day 10, Hala opens the desk. | "Next steps" shows "Internet is due: 600". "Record" opens the form prefilled. After saving, it is no longer due this month. |
| Q7 | Settings › Expenses: rename Lab to "معامل الأسنان", turn off Marketing, and turn on "Reception may use" for Office. | Nour's quick sheet shows Office. Marketing is gone from new expenses, and old ones keep it. |
| Q8 | Close the day on PC 1. Then an expense recorded offline earlier on PC 1 syncs late. | It is kept, listed as a late entry, and shown in "To review". |
| Q9 | Test month: payments 50,000, refunds 2,000, expenses 31,000 across two branches. | The month page shows income 48,000, expenses 31,000 and net 17,000. Each branch's figures add up to the clinic's. The category totals match the lists. |
| Q10 | A Saudi clinic with VAT on records Electricity 1,150 with VAT 150 and a supplier tax number. | The month page shows a VAT total of 150. An Egyptian clinic does not see the VAT fields. |
| Q11 | Run Q1, Q4 and Q9 in English, in Arabic (male and female address) and in Gulf Arabic. | All texts are translated, with the right digits and currency. |
