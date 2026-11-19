-- specs/014: a second reversal is kept unlinked (flagged bad_reversal) with its reason, so a negative
-- row needs either a link or a reason. record_expense refuses any other negative row.
alter table public.expenses drop constraint if exists expenses_positive_unless_reversal;
alter table public.expenses add constraint expenses_positive_unless_reversal
  check (amount_minor > 0 or reverses_expense_id is not null or reason is not null);
