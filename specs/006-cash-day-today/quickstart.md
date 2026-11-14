# Quickstart: validating slice 006

Prerequisites: slices 001–005 on dev; the slice 006 migrations applied; the PowerSync config with the four new
queries deployed; two PCs of Test Clinic A.

Gate before every commit: format, analyze, UI rules, no-stubs, `flutter test`; pgTAP `cash_security.test.sql`
(6 checks).

| # | Steps | Expected |
| --- | --- | --- |
| 1 (US1) | Internet off. Today → "Open the day" → count 500.00 with the notes grid | Then "Last closing —" shown; day open; Today chip green |
| 2 (US1) | Next morning open with 480.00 after closing at 500.00 | Difference −20.00 needs a reason |
| 3 (US1) | Set the PC clock to last week, try to open | Refused: fix the clock |
| 4 (US2) | Collect 300 cash, 200 card, refund 50 cash | Money card: cash 250, card 200; expected 750 |
| 5 (US2) | Close the day, then try to collect cash | Asked to open a new day first |
| 6 (US3) | Close with 740.00 counted (blind) | Expected shown after the count; −10.00 needs a reason; report prints |
| 7 (US3, clarification 3) | Close with a difference of −80.00 (threshold 50.00) | "To review" item for the owner |
| 8 (US4) | Transfer 500 to Owner; then 5,000 (above expected) | Expected drops by 500; second asks to confirm |
| 9 (US4) | Owner reverses the transfer with a reason | Reversing entry on today's day; expected back up |
| 10 (US5) | PC 2 offline: collect cash, close; reconnect with the closing uploaded first | Payment kept; late entry on the closing; "To review" item |
| 11 (US6) | Sign in as receptionist | Today opens; F2/F3/F4/F9/F6 open the five actions |
| 12 (US7) | A new person checks in a booked patient and follows the colleague to the end | Visit recorded and collected in under 3 minutes |
| 13 (US8) | After the last period ends | End-of-day steps appear |
| 14 (US9) | Upload a logo, print a receipt offline | Logo on the receipt |
| 15 (US9) | Add diagnosis "Caries", tick it on a visit; check in a patient who owes | Diagnosis on the visit; history shows the reminder |
| 16 (settings) | Kuwait clinic (KWD): helper shows 20 … 0.005; threshold default 5.000 | Totals exact to 3 decimals |
| 17 (settings) | Day change hour 4; open a day at 01:30 | Working date is yesterday |
| 18 (SC-001) | Compare a closed day's expected on both PCs and in `v_cash_day` | Identical |
| 19 (admin) | Leave a day open > 24 h | Admin console shows it under Cash days |
