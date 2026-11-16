-- review_flags gains the rule `approval_invalid` (specs/007 data-model §7).
alter table public.review_flags drop constraint review_flags_rule_check;
alter table public.review_flags add constraint review_flags_rule_check check (rule in
  ('over_discount_limit', 'no_permission', 'member_disabled', 'over_refund',
   'void_with_payments', 'licence_expired', 'totals_mismatch',
   'late_entry', 'cash_difference', 'expected_mismatch', 'approval_invalid'));
