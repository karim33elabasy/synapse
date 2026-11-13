# Notes: slice 005 implementation log

- **Migration order changed** (the audit extension must exist before `record_money` writes audit rows):
  100000 payment_methods, 100100 visits, 100200 invoices, 100300 payments, 100400 review_flags,
  100500 money_views, **100600 extend_audit_log_money**, 100700 record_money, 100800 decide_review_flag,
  100900 extend_permissions_money (also re-creates `create_clinic` with the receptionist's 10% limit),
  101000 set_role_money, 101100 extend_set_clinic_rules_money (adds `organizations.brand`),
  101200 extend_merge_row_money, 101300 clinic_brand_bucket, 101400 publication_money. The admin
  migration (T063) comes after.
- **Starting payment methods** get server-made random ids (not `DeterministicId`): only the server
  creates them, so two PCs never race; owner-added methods use a PC-made id.
- Arabic PDF spike (T005): the `pdf` package shapes and orders Arabic itself; the embedded IBM Plex
  Sans Arabic builds a page without error (`test/core/documents/document_fonts_test.dart`). The visual
  check of joined letters is left to the owner's receipt preview.
- **Done on the app side so far**: local schema and sync config (T021), upload routing with a connector
  test (T022), `DiscountMath` and the other money rules with 10 tests (T024), entities (T025), failures
  (T026), numbering moved to `core/utils/money_number.dart` (T027), the billing data source with
  record/collect/deposit/void/refund and 3 offline tests (T028 billing part, T029), billing repo,
  use cases and locator registration (T031, T033 billing part). `MoneyNumber` lives in core because
  `NumberingService` is core and must not import a feature.
- **Waiting on the owner**: Supabase's confirmation prompt for migration `100600` timed out twice
  (the drop of the audit-log checks counts as destructive). Migrations `100000`–`100500` are applied
  on dev; `100600`–`101400` are written and committed but not applied.
