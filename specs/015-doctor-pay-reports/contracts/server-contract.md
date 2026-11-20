# Server Contract: slice 015

Migrations follow the project's rules:
- patch live functions at exact anchors, raising if an anchor is not found exactly once;
- extend checks by reading the live constraint, in both the `ARRAY[...]` and the `'{...}'` forms;
- append flags with `array_append`;
- never refuse a well-formed member row on a business rule: keep it and flag it.

## P1 `20261210100000_doctor_pay_tables.sql`

- **New tables** `doctor_pay_plans`, `doctor_pay_rules`, `doctor_shifts_worked`, `doctor_earnings` and `doctor_money`, each with RLS
  select for the clinic, the stamp trigger, indexes on every foreign key, and a place in the publication.
- **Changed tables:**
  - `catalog_items` + `cost_kind`, `cost_value`;
  - `invoice_lines` + `assistant_id` (with its foreign key and index);
  - `expenses` + `invoice_line_id` (with its foreign key and index).
- **`merge_row` whitelist and permissions:**

  | Table | Permission |
  |---|---|
  | `doctor_pay_plans`, `doctor_pay_rules` | `doctors.manage` |
  | `doctor_shifts_worked` | `doctors.pay` or `queue.manage` (a function check) |
  | `catalog_items` cost fields | ride on the existing `catalog.manage` |

- **Plan guard.** A plan whose `valid_from` is on or before the doctor's last payout `paid_at` is refused as
  `plan_period_paid`.
- **Shift guard.** A shift mark on an absent day is refused as `invalid_value`.

## P2 `20261210100100_doctor_pay_rules.sql`

- **Permissions.** `permission_catalogue()`, `role_templates()`, `role_template_limits()` and `role_limits_valid()`
  gain:
  - `doctors.manage`, `doctors.pay` and `reports.view` (R10);
  - the limit `max_doctor_payout_minor`.

  Roles are backfilled, and `set_role_money` is patched.
- **Checks.**
  - approvals kind + `doctor_advance`;
  - review_flags entity + `doctor_money` (and reversing_entity);
  - rule + `over_payout_limit` (the others exist).
- **`record_doctor_money(p_row jsonb) → jsonb {id, flags[], duplicate?}`:**
  1. **Malformed row → `bad_row`.** Ids, kind and amount must be well formed. An advance or a payout must be > 0. A
     reason is required for an adjustment and a reversal. The doctor, branch, account and cash day must belong to
     the clinic. A drawer payment needs a cash day.
  2. **Duplicate.** The same id returns `duplicate: true`.
  3. **Author.** It must be `auth.uid()`, else `not_author`.
  4. **Flags on a kept row:**
     - `no_permission`:
       - a payout without `doctors.pay`;
       - an advance or adjustment without `doctors.manage`, unless an approved `doctor_advance` approval names
         this row with an amount ≥ the advance, decided by someone with `doctors.manage`;
     - `account_not_allowed`: another device's drawer, or a non-drawer account without `cash.oversee`;
     - `over_payout_limit`: a payout above the role limit;
     - `late_entry`: the cash day is already closed;
     - `member_disabled` and `licence_expired`;
     - `bad_reversal`: a second reversal (kept and unlinked, with its reason).
  5. **Insert,** then write the flags.
- **`record_doctor_earnings(p_rows jsonb) → jsonb {ids, duplicates}`.** A batch insert of one payment's rows.
  - The author must be `auth.uid()`.
  - The source, line, doctor and plan must belong to the clinic, else `bad_row`.
  - The same id is skipped.
  - No business rule refuses a row; the shares were worked out on the PC under the plan it had.
- **`decide_review_flag`.** It accepts `p_reversing_entity = 'doctor_money'`.
- **Cash views.** `v_cash_day` gains `doctor_payouts_minor` (appended at the end), and expected cash subtracts it.
  `v_cash_day_late` gains the late `doctor_money` rows.
- **`set_clinic_rules`.** It gains the reasons list `doctor_adjust`.

## pgTAP `supabase/tests/015_doctor_pay.test.sql`

1. A receptionist's drawer payout is kept with no flags, and a second upload of the same row is a duplicate.
2. A receptionist's advance with no approval is kept and flagged `no_permission`; with an approved
   `doctor_advance` approval it has no flags.
3. A payout above `max_doctor_payout_minor` is flagged `over_payout_limit`.
4. A payout on a closed cash day is flagged `late_entry`.
5. `v_cash_day.expected_minor` drops by the payout minus its withholding.
6. A plan version dated on or before the last payout is refused as `plan_period_paid`.
7. A shift mark on an absent day is refused. A second mark of the same shift (same id) is one row.
8. Earnings: the same batch sent twice makes one set of rows, and a row naming another clinic's line is `bad_row`.
9. Another clinic cannot read any of the five tables, and `merge_row` on `doctor_pay_plans` without
   `doctors.manage` is `not_allowed`.

## Sync

`powersync/sync-config.yaml` gains five streams (the new tables) and the new columns on `catalog_items`,
`invoice_lines` and `expenses`. Deploy it after the migrations.
