# Notes: slice 003 (services, prices and doctors)

Running record of decisions, verifications and open items for the tasks in `tasks.md`.

## Phase 1 (T001–T009): helpers

- `tool/check_no_stubs.sh` prints `No stubs` (clean at this point).
- Money is held in minor units with `CurrencyCode` (EGP/SAR/AED/QAR/USD/EUR 2 decimals; KWD/BHD/OMR/JOD
  3; unknown 2). Ceiling: 1,000,000 main units.
- `MoneyInput` accepts Western and Arabic-Indic digits, the decimal point `.` or `٫`, and a comma as
  decimal only when it is the single separator and not followed by three digits. Letters after the
  number (currency words) are ignored.
- Tests: `test/core/utils/money_test.dart` (10 checks, T007).

## Phase 2 (T010–T025): server, dev project `cusbnavrvygblecvqlcj`

All migrations were written as files in `supabase/migrations` and applied with the same SQL through
the Supabase MCP `apply_migration` (same name). In order:

| Task | Migration | Result |
| --- | --- | --- |
| T010 | `create_departments` | RLS on (checked) |
| T011 | `create_catalog_items` | RLS on; a 7-minute duration is refused by the check constraint (checked) |
| T012 | `create_item_prices` | RLS on; one of branch/doctor required |
| T013 | `create_price_changes` | RLS on; an update of a history row is refused by the insert-only trigger (checked with a rolled-back probe) |
| T014 | `create_catalog_search_text` | `catalog_search_text('أحمد فاطمة','{"en":"Scaling"}','ab1')` = `احمد فاطمه scaling ab1` (checked) |
| T015 | `create_doctors` | also adds the `item_prices.doctor_id` foreign key |
| T016 | `create_doctor_services` | |
| T017 | `create_doctor_schedules` | |
| T018 | `create_doctor_periods` | |
| T019 | `create_merge_row` | `merge_row('nope', …)` as the caller raises `invalid_op` (checked) |
| T020 | `extend_permissions_catalog` | owner has `catalog.manage` and `doctors.manage`; receptionist has neither (checked) |
| T021 | `extend_audit_log_catalog` | constraints widened; insert policy extended |
| T022 | `extend_org_settings_region` | every organization has `country` = `EG` (checked) |
| T023 | `publication_catalog` | eight tables listed in `pg_publication_tables` (checked) |

Deviation: T024 asks for `currency` and `timezone` in the organizations query. Both columns already
exist on the server (`EGP`, `Africa/Cairo`), so no migration was needed.

### Advisors (dev, after Phase 2)

- Security: no ERROR. New WARN: `merge_row` is executable by `authenticated` as `SECURITY DEFINER`.
  Expected (the same as `merge_contact`): it checks the caller, the organization, the permission and
  every foreign id itself (research R1). Recorded here as required by T019.
- Performance: INFO only. Unindexed foreign keys on the new `created_by`, `updated_by`, `device_id`
  columns follow the existing tables (the same INFO lints appear for `contacts`, `events`, `members`).
  Unused-index notices on the new indexes are expected: no rows exist yet.
- Pre-existing items (unchanged): `member_devices` and `platform_admins` have RLS and no policies (by
  design, server-only); leaked-password protection is disabled (Pro plan feature).

### pgTAP

`supabase/tests/catalog_security.test.sql` (T025): 19 of 19 `ok` on dev, run inside a transaction that
is rolled back. Covers isolation of the eight tables, receptionist refusals, the owner's create, the
later-field-wins rule, a foreign department id, a repeated id, the insert-only history row and the
hamza-insensitive search.

## Open items

- None blocking Phase 3. The Karim-only checks (T122) remain for the end of the slice.
