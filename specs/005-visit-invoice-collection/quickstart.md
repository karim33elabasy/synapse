# Quickstart: validating slice 005

Prerequisites: slices 001–004 working on the dev project; the 16 migrations of
[contracts/server-contract.md](contracts/server-contract.md) applied; the PowerSync config with the
eight new queries deployed; two PCs (or two app copies with separate data folders) registered to Test
Clinic A. Use **Settings → Test tools → Fill a test clinic** for data.

## Automated checks (before every commit)

```bash
dart format --set-exit-if-changed .
```

```bash
flutter analyze
```

```bash
dart run tool/check_ui_rules.dart && bash tool/check_no_stubs.sh
```

```bash
flutter test
```

```bash
flutter test --tags sync
```

pgTAP: run `supabase/tests/money_security.test.sql` through `tool/pgtap_wrap.py` (12 checks pass).

## Scenarios (manual, each maps to a user story)

| # | Steps | Expected |
| --- | --- | --- |
| 1 (US1, SC-001) | Internet off. Book and check in a patient with Dr. Hala, mark done, `F8`, tick Consultation 300 and Scaling 500, collect 500 cash, `Enter` | Under one minute; receipt opens (A5); profile shows invoice "Partly paid", balance "Owes 300"; no connection message |
| 2 (US1) | Edit Scaling's price to 450 before saving | Line shows "list 500"; total 750; audit shows price edited |
| 3 (US2) | Settings → Money: fee due "On arrival". Check in a booked patient → Collect now 300. After the visit add X-ray 200 and collect | Two invoices (300 paid, 200 paid); nothing owed; history shows both |
| 4 (US2) | Same, but the first invoice unpaid ("Not yet") and the service changed | First invoice void "services changed", new invoice replaces it |
| 5 (US2) | Walk-in under "On arrival" | No invoice at arrival; billed at record visit |
| 6 (US3) | As receptionist (limit 10%): 5% line discount + 5% invoice discount on 800 | Allowed (10%); total rounds to whole pounds; reasons on the receipt |
| 7 (US3) | Try 6% + 5% | Save disabled: "Above your limit (10%)" |
| 8 (US4) | Patient owes 300 and 200 (two invoices); Collect 400 from the profile | Oldest paid; 100 left on the newer; one receipt |
| 9 (US4) | Deposit 1,000; later invoice 800 with "Use credit" | Credit 200 left; cash report would not count the credit use |
| 10 (US4) | Check in a patient who owes | Arrival shows "Owes 300 · Collect" |
| 11 (US5) | Receptionist voids an unpaid invoice with a reason | Void shown with reason and name; Refund not offered to her |
| 12 (US5) | Owner refunds 200 of 500 back in cash | Refund row −200 linked; invoice owes 200; refund receipt |
| 13 (US6) | Turn on "Print slip on arrival"; check in | Slip opens with the doctor's most used services and diagnoses |
| 14 (US7) | Dental service with tooth 36 + diagnosis "Caries" | Tooth on line and receipt; diagnosis in history, not on invoice |
| 15 (US8) | Receptionist limit 20%. PC 2 goes offline; the receptionist gives 15% and collects. Meanwhile, on PC 1, the owner lowers the limit to 10% and turns that receptionist off. Reconnect PC 2 | Payment kept; "To review" shows two items (above limit, member turned off); owner accepts one and reverses the other with a refund |
| 16 (edge, SC-004) | Both PCs offline collect the same invoice in full, reconnect | Both payments kept; invoice "Overpaid"; patient in credit; numbers differ |
| 17 (settings) | Add method "Vodafone Cash" (wallet, needs reference), reorder it first, turn off Card | Collect shows it first and asks for a reference; Card gone; old card payments still show Card |
| 18 (settings) | Receipts: A4, 2 copies, footer text, logo; Preview | Preview shows all; Arabic right to left |
| 19 (admin) | Admin console → Test Clinic A → Billing health | Counts, open review items by rule, numbering check green, settings read-only, **no amounts or names** |
| 20 (SC-002) | After all the above, compare a patient's balance on both PCs and in SQL `v_contact_balance` | Identical to the piastre |
