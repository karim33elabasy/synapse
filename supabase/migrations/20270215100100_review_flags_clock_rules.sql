-- Review D item 23 (part 1 of 2): two review-flag rules for the PC clock.
--   clock_backdated — a money row stamped earlier than a row the same PC sent before it (clock set back);
--   clock_future    — a money row stamped more than 5 minutes after it reached the server (clock ahead).
-- Rebuilds the rule check (has a DROP CONSTRAINT): apply from the main session. Until it is applied the
-- trigger of 20270215100200_clock_flags skips the flag (it catches the check violation), so uploads never fail.

alter table public.review_flags drop constraint if exists review_flags_rule_check;
alter table public.review_flags add constraint review_flags_rule_check check (rule = any (array[
  'over_discount_limit', 'no_permission', 'member_disabled', 'over_refund', 'void_with_payments',
  'licence_expired', 'totals_mismatch', 'late_entry', 'cash_difference', 'expected_mismatch',
  'approval_invalid', 'payment_account_mismatch', 'over_expense_limit', 'account_not_allowed',
  'bad_reversal', 'over_payout_limit', 'clock_backdated', 'clock_future']::text[]));
