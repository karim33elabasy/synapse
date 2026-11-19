-- specs/014: covering indexes for the composite foreign keys the advisor flagged.
create index if not exists expense_templates_org_idx on public.expense_templates (org_id);
create index if not exists expenses_cash_day_fk_idx on public.expenses (cash_day_id, org_id);
create index if not exists expenses_reverses_fk_idx on public.expenses (reverses_expense_id, org_id);
drop index if exists public.expenses_cash_day_idx;
