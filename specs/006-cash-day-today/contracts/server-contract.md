# Server contract: Cash Day (slice 006)

Dev project `cusbnavrvygblecvqlcj`. Each step: migration file first, the same SQL to dev, advisors, record in
`docs/SUPABASE.md`, pgTAP. Destructive statements (dropping a check or a policy) are written as one migration per
change so the confirmation prompt is short; if the prompt cannot be answered, the owner pastes the file.

## Migrations (in order)

| # | File (`supabase/migrations/`) | What |
| --- | --- | --- |
| 1 | `20261115100000_create_cash_accounts.sql` | table (mergeable), RLS select, unique live drawer per device, an "Owner" account per existing clinic, `create_clinic` seeds it |
| 2 | `20261115100100_create_cash_days.sql` | `cash_days`, `cash_day_closings` (unique `cash_day_id`), `cash_transfers`; insert-only, select only |
| 3 | `20261115100200_link_payments_cash_day.sql` | FK `payments.cash_day_id → cash_days`; index `(org_id, cash_day_id)` |
| 4 | `20261115100300_extend_review_flags_cash.sql` | entities and rules of data-model §7 (drop and add the two checks) |
| 5 | `20261115100400_create_cash_views.sql` | `v_cash_day`, `v_cash_day_late` (`security_invoker`) |
| 6 | `20261115100500_extend_record_money_cash.sql` | the three tables; rules of research R6 |
| 7 | `20261115100600_extend_permissions_cash.sql` | `cash.manage`, `cash.oversee` in templates and roles; `set_role_money` accepts them |
| 8 | `20261115100700_extend_set_clinic_rules_cash.sql` | validates `settings.cash` (data-model §1) |
| 9 | `20261115100800_extend_merge_row_cash.sql` | whitelist `cash_accounts` (`settings.clinic`; a drawer row also by `cash.manage` for its own device); `catalog_items` of kind `diagnosis` already allowed |
| 10 | `20261115100900_extend_audit_log_cash.sql` | entity `cash_days`, `cash_transfers`, actions of data-model §10 |
| 11 | `20261115101000_publication_cash.sql` | `cash_accounts`, `cash_days`, `cash_day_closings`, `cash_transfers` |
| 12 | `20261115101100_extend_admin_money_cash.sql` | `admin_money_health.cash`: open > 24 h, closings 30 d, differences, late entries; `admin_list_clinics.days_left_open` |

## `record_money` additions

- Tables `cash_days`, `cash_day_closings`, `cash_transfers` (author check, shape check, insert-or-skip as before).
- `late_entry`: a `payments` or `cash_transfers` row with `cash_day_id` whose closing already exists.
- `cash_difference`: `abs(difference_minor) > settings.cash.difference_threshold_minor`.
- `expected_mismatch`: the closing's `expected_minor` ≠ `v_cash_day.expected_minor` at insert.
- `no_permission`: `cash.manage` for days, closings and transfers; `cash.oversee` for a transfer reversal or a
  closing with `closed_elsewhere`.

## Sync (`powersync/sync-config.yaml`)

Four new queries (explicit columns). Owner deploys the config.

## pgTAP `supabase/tests/cash_security.test.sql` (6 checks)

1. No direct insert/update/delete on the three tables; another clinic sees none.
2. A late payment (its day closed first) is kept and flagged `late_entry`.
3. A closing with a difference above the threshold is kept and flagged `cash_difference`.
4. A closing whose expected differs from the rows is flagged `expected_mismatch`.
5. A transfer reversal by a receptionist is kept and flagged `no_permission`.
6. `v_cash_day.expected_minor` = opening + cash rows − transfers for a mixed day.
