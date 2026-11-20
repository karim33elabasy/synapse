# Quickstart: validating slice 015

**Prerequisites.**
- Migrations P1 and P2 applied on dev, and `powersync/sync-config.yaml` deployed.
- A clinic with two branches and two PCs, each with a drawer.
- Doctors A–G, one per preset.
- Services: check-up 300, follow-up 0, crown 2,000 (lab cost fixed at 600), scaling 500.

**Gate.**

```bash
flutter analyze lib test
```

```bash
flutter test test/features/doctor_pay test/features/reports
```

The pgTAP file `supabase/tests/015_doctor_pay.test.sql` runs locally (pgTAP is not installed on dev).

| # | Scenario | Expected |
|---|---|---|
| Q1 | Set doctor C to "Percent after lab 50%". In the preview: a crown with lab 600. | 700 |
| Q2 | Doctor A, "Per shift 250": two shifts on Thursday; the first patient goes in during each. | 2 shift marks, 500. A second PC marks the same shift: still 2. |
| Q3 | Doctor B, 50%: an invoice of 1,000, paid 400 today and 600 next week. | 200 today, 300 next week |
| Q4 | Refund 200 of that invoice. | −100 on the refund day, with the reason |
| Q5 | Doctor C: a crown is paid in full, then a lab bill of 750 is linked after payout. | Next statement: −75 cost adjustment, with the bill |
| Q6 | Doctor F, "the higher of 300 a day or 40%": days earning 220 and 450. | 300 and 450 |
| Q7 | Pay doctor B 1,450 from the drawer, withholding 5%, then close the day. | The slip shows 72.50 withheld and 1,377.50 paid. Expected cash drops by 1,377.50, and the closing balances. |
| Q8 | A receptionist pays 2,000 when 1,450 is due. | A 550 advance needs approval. Once approved, the next months recover it in the chosen instalments. |
| Q9 | Change doctor B's percent from 1 Dec while there is a payout on 28 Nov; try to date it 25 Nov. | 25 Nov is refused ("pay settled up to 28 Nov"). 1 Dec is accepted, and November keeps 50%. |
| Q10 | Work offline on both PCs for an hour (payments, a refund, a payout), then sync. | Balances equal the same work done online. |
| Q11 | Close the last drawer of Main. | The owner's bell: "The day closed at Main: net …". The summary equals the closing and the statements. |
| Q12 | Income report for the month, grouped by doctor, then by service, then by branch. | The same total each time. The Excel file equals the screen. |
| Q13 | Month page (slice 014). | Doctors' shares filled; income − expenses − shares = net. |
| Q14 | A doctor with `show_statement` opens their statement in the room. | Their own only. |

A hand-calculated month for each preset is kept in `docs/test-sheets/015-doctor-pay.md` (written during
implementation). Statements must match it to the unit (SC-001).
