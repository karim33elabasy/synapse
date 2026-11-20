# Data Model: Doctor Pay and Reports (slice 015)

All amounts are integers in minor units, and all percents are basis points (40% = 4000). Every synced table has
`org_id`, `created_at`, `created_by` and `device_id`, plus `server_received_at`, RLS select for the clinic, and is in
the `powersync` publication. Mutable tables also have `updated_at`, `updated_by`, `deleted_at` and `field_times`, and
are written through `merge_row`.

## New tables

### doctor_pay_plans (mutable, versioned)

| Field | Type | Rule |
|---|---|---|
| id | uuid | |
| doctor_id | uuid | → doctors |
| valid_from | date | Not before the doctor's last payout date (server). Unique with doctor_id among rows not deleted. |
| preset | text | per_shift, percent, percent_after_lab, per_visit, salary_percent, guarantee_percent, none, custom |
| basis | text | collection (default) or production |
| fixed_kind | text | none, shift, day, month |
| fixed_minor | bigint ≥ 0 | |
| share_kind | text | none, percent, amount |
| share_value | bigint ≥ 0 | Basis points when percent (≤ 10000); minor units when amount |
| discount_rule | text | shared (default), clinic, doctor |
| deduct_external | boolean | Takes the line's lab or external cost off before the percent |
| card_fee_bp | int 0–1000 | 0 = off; taken off card-method payments before the percent |
| guarantee_kind | text | none, shift, day, month |
| guarantee_minor | bigint ≥ 0 | |
| withholding_bp | int 0–5000 | Taken off each payout |
| assist_kind / assist_value | text / bigint | none, percent, amount: for when this doctor is a line's assistant |
| show_statement | boolean | The doctor may open their own statement |
| note | text ≤ 300 | |

**Validation.**
- share_kind = percent requires share_value ≤ 10000.
- A guarantee requires guarantee_minor > 0.
- fixed_kind ≠ none requires fixed_minor > 0.

**Permission.** `doctors.manage`.

### doctor_pay_rules (mutable)

| Field | Type | Rule |
|---|---|---|
| id | uuid | |
| plan_id | uuid | → doctor_pay_plans |
| scope | text | service, category, branch |
| target_id | uuid | catalog_items, departments or branches by scope |
| share_kind | text | none, percent, amount |
| share_value | bigint ≥ 0 | as above |

**Validation.** Unique (plan_id, scope, target_id).

**Precedence.** The most specific rule applies, in this order:
1. service;
2. category;
3. branch;
4. the plan's share.

**Permission.** `doctors.manage`.

### doctor_shifts_worked (mutable, idempotent id)

| Field | Type | Rule |
|---|---|---|
| id | uuid | uuid v5 of `org‖'shift_worked|'‖doctor‖'|'‖date‖'|'‖period_id` |
| doctor_id, branch_id | uuid | |
| date | date | the clinic date |
| period_id | uuid | → doctor_periods; null for a manual mark outside a period |
| how | text | first_patient or manual |
| deleted_at | timestamptz | An undo of a manual mark the same day |

**Permission.** `doctors.pay` or `queue.manage`. A mark on an absent day is refused as `invalid_value`.

### doctor_earnings (insert-only, through `record_doctor_earnings`)

| Field | Type | Rule |
|---|---|---|
| id | uuid | uuid v5 of `org‖'earning|'‖source_id‖'|'‖line_id‖'|'‖role` |
| doctor_id, branch_id | uuid | |
| earned_on | date | the clinic day of the payment, refund, invoice, shift or linked bill |
| source | text | payment, refund, credit_use, invoice (production), void, shift, cost_link, backfill |
| source_id | uuid | the payment, invoice, void, shift mark or expense |
| invoice_line_id | uuid | null for a shift |
| role | text | doctor or assistant |
| base_minor | bigint | the collected part of the line (signed) |
| cost_minor, fee_minor, discount_minor | bigint ≥ 0 | the deductions used |
| rule_source | text | service, category, branch, plan, shift |
| rate_kind / rate_value | text / bigint | percent (basis points) or amount |
| plan_id | uuid | the plan version used (the snapshot) |
| share_minor | bigint | what was earned; negative for a take-back |

**Rules.**
- Insert-only.
- The same id is a duplicate with no effect.
- On the server, a row whose source does not belong to the clinic is `bad_row`. Nothing else is refused.

### doctor_money (insert-only, through `record_doctor_money`)

| Field | Type | Rule |
|---|---|---|
| id | uuid | |
| doctor_id, branch_id | uuid | |
| kind | text | payout, advance, adjustment |
| amount_minor | bigint | Payout and advance > 0. An adjustment is ≠ 0 (+ owed to the doctor, − owed by the doctor). A reversal is the negative of its original. |
| withholding_minor | bigint ≥ 0 | Payout only; ≤ amount |
| currency | text | the clinic's |
| account_id | uuid | Payout and advance; null for an adjustment |
| cash_day_id | uuid | Required when the account is a drawer |
| instalments | smallint 1–24 | Advance only; default 1 |
| reason | text ≤ 200 | Required for an adjustment and a reversal |
| period_to | date | Payout: the date up to which it settles (shown on the slip) |
| reverses_id | uuid | → doctor_money; one reversal per row |
| approval_id | uuid | For an advance by someone without `doctors.manage` |
| paid_at | date | the clinic day |

**Server flags.** `no_permission`, `account_not_allowed`, `late_entry`, `member_disabled`, `licence_expired`,
`bad_reversal`.

## Changed tables

| Table | Change |
|---|---|
| catalog_items | + `cost_kind` (none, fixed, percent) and + `cost_value` (minor units or basis points) |
| invoice_lines | + `assistant_id` (→ doctors, optional). `external_cost_minor` is now filled from the item's cost when the line is added. |
| expenses | + `invoice_line_id` (optional): a lab bill linked to the line it is for |
| approvals | kind + `doctor_advance` |
| review_flags | entity + `doctor_money` |
| roles | permissions + `doctors.manage`, `doctors.pay`, `reports.view`; limits + `max_doctor_payout_minor` |
| v_cash_day, v_cash_day_late | expected cash − drawer payouts (amount − withholding); late doctor_money rows |

## Worked-out values (not stored)

### Earning line (DoctorPayCalculator: written as doctor_earnings, also used for the preview)

| Field | Meaning |
|---|---|
| doctor_id, date, branch_id | The doctor, the day it was earned, and its branch |
| source | payment, refund, shift, day, month, guarantee_topup, cost_adjust, advance_recovery, adjustment, payout |
| invoice_line_id, payment_id | Where it came from |
| base_minor | The collected part (or the invoice part on the production basis) |
| deductions_minor | Lab or external cost share, card fee, and the doctor's discount share |
| rate | The basis points or amount used, and which rule (service, category, branch or plan) |
| share_minor | What the doctor earns (negative for a take-back) |
| plan_version | The `valid_from` of the plan version used |

### The calculation, per line paid

1. `part = payment × (line still owed ÷ invoice still owed)`. Parts are spread by largest remainder.
2. Lab and external cost: `cost_part = line.external_cost × part ÷ line.total` (when `deduct_external`).
3. Card fee: `fee_part = part × card_fee_bp` (when the method is a card).
4. Discount, by `discount_rule`:
   - shared: the base is the part as paid;
   - clinic: the base is grossed up by the line's discount ratio;
   - doctor: the line's discount comes off the share instead.
5. The share:
   - percent: `round_half_up((base − cost_part − fee_part) × rate ÷ 10000)`;
   - amount: `amount × qty × (part ÷ line.total)`.
6. A refund applies the same steps to the reversed payment's parts, with the sign flipped, on the refund's date.

### Statement

- Opening balance.
- Then each line of the period in date order.
- Then the closing balance: opening + Σ share + fixed + guarantee top-ups ± adjustments − payouts − advances +
  advance recoveries.
- "Still to come": what patients still owe on this doctor's lines, worked out at the plan rate.

## State

| Row | Change after it is written |
|---|---|
| doctor_money | None. It is corrected by a reversing row with a reason. |
| A plan version | Editable while no payout exists on or after its `valid_from`. After that, a new version from a later date. |
| A shift mark | Undo (deleted_at) the same day only. |
