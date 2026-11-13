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
- **Server done (T012–T020)**: all migrations are on dev and recorded. pgTAP `money_security.test.sql`: 11 of 12
  checks passed on the first run; the 12th had a wrong expected number in the test itself (the 20% discount
  invoice totals 80.00, not 100.00), now fixed. It found and fixed a real bug in `record_money`
  (`v_flags || 'text'` read as an array literal; now `array_append`). Advisors: no ERROR; the usual WARNs
  for security-definer functions the app must call. The `record_money` function was first missing after the
  SQL-editor run and was applied again with `apply_migration`.
- **US2, US4, US5 (app side)**: Settings → Money and receipts (billing, payment methods with drag reorder,
  role limits and permissions, three reason lists, receipts), the invoice at check-in through the
  `ArrivalHooks` port (queue → billing, same transaction), the arrival prompt (collect now / not yet and the
  balance reminder), collect, deposit, credit use, void and refund dialogs on the patient's Money section.
  Reason lists now live in `ClinicRules` (discount, void, refund) and the glossary keys are
  `booking.reasons.<list>.<code>` so the existing reason editor works for them.
  Not done yet: `balance_reminded` event, the discount UI in the sheet (US3), slip (US6), tooth/diagnoses
  (US7), To review screen (US8), logo, setup-guide step, admin console, gallery and polish.

## Summary (T071)

**Built** (all 71 tasks done, with the deferrals below):
- Server: sixteen migrations on dev, `record_money`, `decide_review_flag`, `set_role_money`, money settings and
  brand in `set_clinic_rules`, admin billing health. pgTAP money_security 12/12 on dev plus the admin check by hand.
- App: record visit and collect sheet (services, price edit, line and invoice discounts with the role limit,
  site, diagnoses, part payment, credit, receipt), patient Money section (collect, deposit, void, refund,
  reprint), the invoice at check-in with the collect-now prompt and the balance reminder, the visit slip,
  To review, Settings → Money and receipts (billing, payment methods, role limits and permissions, three
  reason lists, receipts), setup-guide step, money data in Fill a test clinic.
- Admin console: Billing health tab, overview tiles, clinics column.

**Gate**: format, analyze, UI rules, no-stubs, `flutter test` (665 pass).

**Deferred** (backlog): logo upload and cache for receipts (the bucket exists), the `balance_reminded` event, a
screen to manage the diagnosis list (the sheet shows diagnoses once the catalog has items of kind
`diagnosis`), gallery entries and goldens, the Opus code-review pass.

**Owner manual checks** (quickstart.md):
1. Deploy the new `powersync/sync-config.yaml` in the PowerSync dashboard (`supabase-steps.md`); without it no
   PC receives the money tables, `roles.limits` or `organizations.brand`.
2. Scenarios 1–20 on two real PCs, in particular 15 and 16 (offline rule breach and the same invoice collected on
   two PCs).
3. Receipt preview in Arabic: the `pdf` package shapes Arabic itself; check the joined letters on a real print.
