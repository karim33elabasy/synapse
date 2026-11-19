# Server contract: Clinic Expenses (014)

Every patch is made at exact anchors on the live definition. The migration raises when an anchor is not found
exactly once, and skips a patch that is already applied. Checks are read from the live constraint and then extended.

## X1 `20261202100000_expenses_tables.sql`

- **Tables.** Create `expense_categories`, `expense_templates` and `expenses` as in data-model.md, with RLS (select
  for the caller's clinic) and indexes on every FK.
  - Unique index `expenses_reverses_key` on `(reverses_expense_id)` where not null.
  - Index `(org_id, spent_at)`.
  - Index `(cash_day_id)`.
- **Presets.** Insert the preset categories with deterministic ids for every existing clinic. Patch `create_clinic` so
  a new clinic gets them too.
- **merge_row.** Whitelist `expense_categories` (name_i18n, sort, desk, is_active, deleted_at, updated_at, device_id)
  and `expense_templates` (branch_id, category_id, amount_minor, account_id, paid_to, note, day_of_month, is_active,
  deleted_at, updated_at, device_id). Both need the permission `expenses.manage`.
- **Sync.** Add all three tables to the powersync publication.

## X2 `20261202100100_expense_rules.sql`

- **Permissions catalogue.** Add `expenses.record` and `expenses.manage`. Role presets get them through
  `role_templates()` (anchors), and existing clinics' roles are backfilled.
- **Role limits.** `role_template_limits()` gains `max_expense_minor`, and existing roles are backfilled.
  `set_role_money` accepts `max_expense_minor` (an integer from 0 to 10^12).
- **Approvals.** The `approvals` checks add `expense`, with an amount required. `approver_ok` maps kind `expense` to
  `expenses.manage`.
- **Review flags.** The checks add entity `expenses` and the rules `over_expense_limit`, `account_not_allowed` and
  `bad_reversal`. `reversing_entity` adds `expenses`.
- **`record_expense(p_row jsonb) returns jsonb`.** It is security definer, has an empty search_path and is granted to
  authenticated. Its rules are in data-model.md. It returns `{"id": …, "flags": […]}`.
- **`decide_review_flag`.** For entity `expenses`, the decision `reversed` inserts the reversing expense (on the
  original's account and today's date; for a drawer, the decider's open cash day, or no cash day with the flag
  `late_entry` when none is open) and links it.
- **`set_clinic_rules`.**
  - The key `expenses` takes `{record_vat: boolean}`.
  - The reasons list `expense_reverse` holds up to 20 reasons of at most 80 characters each.

## X3 `20261202100200_clinic_files_bucket.sql`

- Create the private bucket `clinic-files` with `file_size_limit` 2 MB and the mime types `image/jpeg` and
  `image/png`.
- Policies:
  - select and insert where `(storage.foldername(name))[1]` is in the caller's clinic ids;
  - no update or delete.

## pgTAP `supabase/tests/014_expenses.test.sql`

1. A drawer expense is inserted, and the second call with the same id does nothing.
2. A receptionist's expense of 600 with a limit of 500 is kept and flagged `over_expense_limit`.
3. The same expense with an approved `expense` approval of ≥ 600 is not flagged.
4. A bank expense by a receptionist is kept and flagged `account_not_allowed`.
5. An expense on a closed cash day is kept and flagged `late_entry`.
6. A reversal makes −amount. A second reversal is kept and flagged `bad_reversal`.
7. An account from another clinic gets `bad_row`. A member of another clinic cannot read the expense.
8. `merge_row` on `expense_categories` without `expenses.manage` gets `not_allowed`.
