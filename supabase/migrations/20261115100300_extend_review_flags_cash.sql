-- review_flags learns the cash entities and rules (specs/006 data-model §7).

alter table public.review_flags drop constraint review_flags_entity_check;
alter table public.review_flags add constraint review_flags_entity_check check (entity in
  ('invoices', 'invoice_voids', 'payments', 'cash_days', 'cash_day_closings', 'cash_transfers'));

alter table public.review_flags drop constraint review_flags_rule_check;
alter table public.review_flags add constraint review_flags_rule_check check (rule in
  ('over_discount_limit', 'no_permission', 'member_disabled', 'over_refund',
   'void_with_payments', 'licence_expired', 'totals_mismatch',
   'late_entry', 'cash_difference', 'expected_mismatch'));

alter table public.review_flags drop constraint review_flags_reversing_entity_check;
alter table public.review_flags add constraint review_flags_reversing_entity_check check (
  reversing_entity in ('invoice_voids', 'payments', 'cash_transfers'));
