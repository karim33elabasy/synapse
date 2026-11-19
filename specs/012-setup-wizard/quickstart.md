# Quickstart: validating the Setup Wizard

## Prerequisites

- The app is built from this branch.
- The migrations in [supabase-steps.md](supabase-steps.md) are applied on the dev project.
- `powersync/sync-config.yaml` is deployed.
- An **empty clinic** is created from the admin console, with an owner account. Set "Branches allowed" to 2 for Q3.
- Two devices: PC 1 (Windows) and PC 2 (Android tablet or a second PC).

## Rule checks (no app needed)

```bash
flutter test test/features/setup test/features/catalog
```

These run:

- [contracts/recipe-cases.json](contracts/recipe-cases.json) through `ClinicRecipe`;
- the `SetupStatus` page rules;
- `PresetMerge` with diagnoses;
- `BulkChangePlan.setAll`;
- `BranchRules`.

The pgTAP files `supabase/tests/012_*.sql` cover:

- `manage_branch`: permission, licence, code lock, last active;
- `staff_readiness`: org scope;
- the `payments.account_id` flag.

## Scenarios in the app

### The guide itself

| # | Do | Expect |
|---|---|---|
| Q1 | Sign in as the owner on PC 1. | The guide opens on Identity, showing "Step 1 of 9 · about 20 minutes". |
| Q2 | Fill the identity page, choose a logo, and pick "Polyclinic". | The receipt preview shows the name, phone and logo. Later pages show "Set up for: Polyclinic". PC 2 shows the same name after sync. |
| Q3 | On Branches, rename the first branch, add "Heliopolis" (code suggested), then try a third branch. | The second branch is saved with an audit row. The third shows the licence message and nothing is created. Register PC 2 in Heliopolis: it appears as "A" under Heliopolis. |
| Q4 | Tick Dermatology and Dentistry, untick two services, and add one service and one diagnosis. | The lists are grouped. Re-ticking adds no duplicates. Both diagnosis lists show in the visit screen. There are two departments. |
| Q5 | On Prices, "Set all to 300" for Dermatology, "+10 %" for Dentistry, a Heliopolis price for Consultation, and a doctor price for Dr Hany. | Previews show old → new. "Exceptions (2)" appears. Booking each case shows the right price. |
| Q6 | Add six doctors with hours. Close the app halfway, and reopen on PC 2. | The guide resumes on PC 2 at the first unfinished page (the progress is the clinic's). |
| Q7 | On Booking style, pick "In periods" for Dermatology and "By booking number" for Dentistry, and give one dentist "At a fixed time". | The advanced booking policies screen shows the same three values. Booking follows each style. |
| Q8 | On Money, tick InstaPay → bank account, Vodafone Cash → "+ Add account" (owner wallet), and Card → bank. | Collect one payment of each. The cash day shows cash only, and the account totals show the rest. |
| Q9 | On Staff, add two receptionists and print the slip. Sign one in on PC 2 and choose a PIN. | That one shows "Ready" and the other "Not signed in yet". |
| Q9b | On Ready, "Practice with a pretend patient". Walk all six steps and print the receipt. Then "Start for real". | The orange bar is on every screen and the watermark is on the receipt. After "Start for real": 0 practice patients, bookings, tickets, visits, invoices or payments on PC 1, PC 2 or the server. The next real patient code and receipt number are the first of the series. The guide is in review mode and the desk opens. |
| Q9c | Kill the app during practice, then restart. | The app opens on the real data, and `practice.db` is gone. |

### Clinic situations (patient and staff flows, research §1.4–1.5)

Run each with a fresh empty clinic, choosing the situation on page 1 and accepting every recommended answer.

| # | Situation | Walk | Expect |
|---|---|---|---|
| Q10 | One doctor (`solo`) | The assistant (room assistant role) books by number, takes the fee on arrival, calls the patient by voice, and records the visit. | The fee is asked at check-in and the slip prints. The assistant sees no money totals and cannot close the cash day. |
| Q11 | Polyclinic, 2 branches | Reception in each branch books by specialty, checks in and collects. The owner opens Today. | Each branch sees only its own queue and drawer. The owner sees both. The consultant works in periods and the popular doctor by booking number. |
| Q12 | Dental | A fixed-time booking. Check-in asks for no fee. The doctor records two procedures on the room screen. Reception collects half. | Checkout shows the balance owed. A follow-up is offered only when the doctor grants one. |
| Q13 | Sessions | A 45-minute booking. The fee on arrival. | No follow-up suggestion. |
| Q14 | With cashier | Reception checks in (no collect button). The cashier PC collects into its own drawer. The room screen calls the patient. | The reception PC has no money buttons, and the cashier's day counts the payment. |
| Q15 | Charity | Walk-in only, with a fixed small fee. | A ticket on arrival, first come first served. No booking calendar slots. |

## Offline

| # | Do | Expect |
|---|---|---|
| Q16 | With PC 1 offline, fill specialties, prices, booking style and money. Try "Add branch" and "Add staff". | The offline pages save and sync later. Branch and staff show "Needs the internet" and keep the input. "Start for real" works offline. |

## Sign-off

- `flutter analyze lib test` shows no new issues.
- `dart run tool/check_ui_rules.dart` passes.
- `bash tool/check_no_stubs.sh` passes.
- `python3 tool/make_male_arabic.py --check` passes.
- Q1–Q16 pass in Arabic (male and female address) and English, at desktop and tablet widths.
- SC-001: Q1–Q9 for a one-branch clinic take under 30 minutes for an owner who has not seen the app.
