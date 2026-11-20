# Test sheet: doctor pay (slice 015)

The hand-calculated numbers the doctor pay code must match to the unit (SC-001). The tests use the same numbers:

- `test/features/doctor_pay/doctor_pay_calculator_test.dart` (§1–§6);
- `test/features/doctor_pay/statement_builder_test.dart` (§7–§11).

Amounts are in EGP. The code works in piastres (minor units) and percents in basis points (50% = 5000). A share is
rounded half up once per line, on its size, so a take-back is the exact negative of what it takes back. A payment is
spread over lines by the largest remainder, so the parts add up to the payment.

## §1 The sample day, one doctor per preset

Branch B1, two shifts attended. Every line is paid in full, in cash.

| Line | Item (category) | Qty × price | Lab |
|---|---|---|---|
| L1 | Check-up (CHK) | 6 × 300 = 1,800 | – |
| L2 | Crown (PRO) | 1 × 2,000 | 600 |
| L3 | Scaling (PRO) | 1 × 500 | – |
| L4 | Follow-up (FU) | 1 × 100 | – |

| Doctor | Preset and numbers | L1 | L2 | L3 | L4 | Fixed | Top-up | Day total |
|---|---|---|---|---|---|---|---|---|
| A | Per shift 250 | – | – | – | – | 2 × 250 = 500 | – | **500** |
| B | Percent 50% | 900 | 1,000 | 250 | 50 | – | – | **2,200** |
| C | Percent after lab 50% | 900 | (2,000 − 600) × 50% = 700 | 250 | 50 | – | – | **1,900** |
| D | Per check-up 100; category FU rule 0 | 6 × 100 = 600 | 100 | 100 | 0 (rule) | – | – | **800** |
| E | Salary 8,000 + 20% | 360 | 400 | 100 | 20 | month: 8,000 (beside the day) | – | **880** |
| F | Higher of 300 a day or 40% | 720 | 800 | 200 | 40 | – | 0 | **1,760** |
| G | No pay | – | – | – | – | – | – | **0** |

Doctor F on smaller days: one line of 550 earns 40% = 220, so the day earns 300 (top-up 80). One line of 1,125 earns
450, which is above 300, so the day earns 450.

**The month per preset.** Each doctor works only this day, on 5 November, and the plans start on 1 October. The November
statement's closing balance equals the day total, except:
- E: 8,000 + 880 = 8,880, plus 8,000 for October in the opening balance;
- F: 1,760 (no top-up, because the day earned more than 300).

## §2 Payments

**Part payment.** Doctor B is on 50%, with an invoice line L1 of 1,000.

| Date | Event | Base | Share |
|---|---|---|---|
| 3 Nov | Payment P1 400 | 400 | 200 |
| 10 Nov | Payment P2 600 | 600 | 300 |
| 12 Nov | Refund R1 200 of P2 | −200 | −100 (on the refund day) |
| 4 Nov | (separately) Credit use C1 400 | 400 | 200, source `credit_use` |

**Two doctors on one payment.** Line L1 of 1,000 is doctor B's and line L2 of 2,000 is doctor B2's, both at 50%. A
payment of 1,000.00 is spread by what each line owes, 1 : 2:
- the exact parts are 333.333… and 666.666…;
- by the largest remainder they are 333.33 and 666.67 (sum 1,000.00);
- the shares are 166.665 → **166.67** and 333.335 → **333.34**.

**Production basis.** Doctor P is on 50%, production basis, with an invoice of 800 issued on 5 Nov.
- 5 Nov: +400, source `invoice`.
- 7 Nov, void V1: −400, source `void`.
- A payment on it earns nothing.

## §3 Discounts

A line priced 1,000 with a discount of 100, so it is 900. It is paid 900 at 50%.

| Rule | Working | Share |
|---|---|---|
| shared | 900 × 50% | **450** |
| clinic | grossed up to 1,000 × 50% | **500** |
| doctor | 1,000 × 50% − 100 | **400** |

## §4 Deductions

- **Lab.** Doctor C is on 50% after lab. A crown of 2,000 with lab 600 earns (2,000 − 600) × 50% = **700**, with cost
  600 recorded.
- **Card fee.** Doctor B is on 50% with a card fee of 2%. A card payment of 1,000 earns (1,000 − 20) × 50% = **490**,
  with fee 20 recorded. The same paid in cash earns **500**.
- **Linked lab bill.** The crown above is fully paid. A lab bill of 750 is linked on 20 Nov: −(750 − 600) × 50% =
  **−75**, source `cost_link`, dated 20 Nov, with cost 750 recorded.

## §5 Rules

Doctor R has a plan of 40%, with three rules:
- branch B1: 45%;
- category CHK: 60%;
- service "crown": 30%.

| Line | At B1 | At B2 |
|---|---|---|
| Check-up 300 (CHK) | category 60% = **180** | category 60% = 180 |
| Crown 2,000 (PRO) | service 30% = **600** | service 30% = 600 |
| Scaling 500 (PRO) | branch 45% = **225** | plan 40% = **200** |

## §6 Assistant and rounding

- **Assistant.** A crown of 2,000 (lab 600) is done by doctor C (50% after lab) and assisted by A2 (assistant amount 50).
  C earns **700**. A2 earns **50**, role `assistant`, on a row with its own id.
- **Rounding.** A line of 3.33 at 50% is 1.665, which rounds to **1.67**. Its full refund is **−1.67**.
- **Id.** The id is uuid v5 (global namespace) of `org-1earning|P1|L1|doctor`.
- **Plan versions.** An invoice dated 30 Oct is paid on 2 Nov. The October version (50%) applies, so the share is
  **500**, not the November 40%.

## §7 Statement: balances

Doctor S is on 50%. Earnings: 1,000 on 10 Oct, 300 on 2 Nov, and −50 (a refund) on 9 Nov.

The November statement:
- opening balance 1,000;
- lines +300 and −50;
- closing balance **1,250**;
- shares 250.

On every statement, each line's running balance equals the opening plus the lines so far, and the last one equals
the closing.

## §8 Statement: fixed parts

- **Per shift 250.** Two marks on 5 Nov (morning and evening) earn one line of 2 × 250 = **500**. A mark on 6 Nov that
  was undone earns nothing.
- **Per day 400.** A manual mark on 7 Nov, with no patients, earns **400**.
- **Salary 9,000 a month,** from 1 Oct (November has 30 days):

  | Statement | Opening | Month line |
  |---|---|---|
  | 1–10 Nov | 9,000 (October) | 9,000 × 10 ÷ 30 = **3,000** (10 of 30 days) |
  | 11–30 Nov | 12,000 | **6,000** |
  | 1–30 Nov | 9,000 | **9,000** |

  **The rule.** The salary accrues day by day: day d of a month of D days adds round(F × d ÷ D) − round(F × (d − 1) ÷
  D). Any split of a month adds up to the salary exactly.

## §9 Statement: guarantees ("the higher of")

| Plan | Work | Guarantee | Top-up | Total |
|---|---|---|---|---|
| 40%, guarantee 200 per shift | 5 Nov: two shifts, 300 earned | 400 | **100** | 400 |
| 40%, guarantee 300 per day | 5 Nov attended, 220 earned | 300 | **80** | 300 |
| | 6 Nov attended, 450 earned | 300 | 0 | 450 |
| | 7 Nov not attended, 100 earned | – | 0 | 100 |
| 40%, guarantee 10,000 per month (from 1 Nov) | November: 4,000 + 3,000 = 7,000 | 10,000 | **3,000**, dated 30 Nov | 10,000 |

A statement for 1–15 Nov has no month top-up yet, because the month has not ended.

## §10 Statement: money rows

**Payout with withholding.** Doctor S earns 1,450 on 10 Nov and is paid 1,450 with 5% withheld:
- withheld 72.50;
- cash out 1,377.50;
- payouts 1,450;
- closing balance **0**.

**Advance in 3 instalments.** An advance of 3,000 is given on 20 Oct, in 3 instalments of 1,000. Recovery starts the
next month and takes from each month's earnings as they come.

| Month | Earned | Due to recover | Recovered | Carried | Closing | Advance left | Due to pay |
|---|---|---|---|---|---|---|---|
| Oct | 0 | – | – | – | −3,000 | 3,000 | 0 |
| Nov | 5,000 | 1,000 | **1,000** | 0 | 2,000 | 2,000 | 4,000 |
| Dec | 600 | 1,000 | **600** | 400 | 2,600 | 1,400 | 4,000 |
| Jan | 5,000 | 1,000 + 400 | **1,400** | 0 | 7,600 | 0 | 7,600 |

"Due to pay" is the closing balance plus the advance left. A recovery line does not change the balance: it moves money
from "advance left" to what may be paid.

**Adjustments and reversals.** Doctor S earns 1,000 on 2 Nov.

| Date | Row | Effect |
|---|---|---|
| 5 Nov | Adjustment +500, "bonus" | +500 |
| 6 Nov | Its reversal −500, "typed twice" | −500 |
| 7 Nov | Payout 1,000, 50 withheld | −1,000 |
| 8 Nov | Its reversal, "not handed over" | +1,000, withholding −50 |

The net adjustments, payouts and withholding are all 0. The closing balance is **1,000**.

## §11 Late costs and still to come

- **Late cost.** The crown earned 700 on 20 Oct and was paid out on 31 Oct, so October closes at 0. A lab bill is linked
  on 3 Nov: −75. It shows in **November**, which closes at **−75**.
- **Still to come.** An unpaid invoice of 800 on a 50% doctor: **400**.

## Performance and offline (T062, T063)

These are recorded here when they are measured.

## Performance (T062)

Measured in the test runner on a seeded local database (50,000 payments and invoices, 100,000 lines, 50,000
earnings, 50,000 expenses, 30,000 visits and appointments, 730 cash days), `test/features/reports/reports_speed_test.dart`:

| Report (a full year) | Time |
|---|---|
| Daily summary (one day) | 347 ms |
| Income | 1.4 s |
| Expenses and net | 2.1 s |
| Doctors | 0.8 s |
| Services | 0.9 s |
| Cash days | 0.14 s |
| Debts | 0.44 s |
| Patients | 0.3 s |
| Appointments | 0.2 s |

All are under the 5 s goal. The payment-save overhead and the month statement were not timed separately; they run
inside the 1,611-test suite without slowing it noticeably. Time them on a reception PC during the owner's walk.

## Offline check (T063)

To do on two real PCs during the owner's walk (quickstart Q10).

