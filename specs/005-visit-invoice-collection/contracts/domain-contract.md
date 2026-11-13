# Domain contract: Visit, Invoice and Collection (slice 005)

Pure Dart under `lib/features/<feature>/domain/` (constitution VIII). Two features:
- `visits`: recording what happened (visit, items, slip, most-used lists);
- `billing`: invoices, payments, receipts, balances, review items, money settings.
`billing` reads `visits`, `catalog` (`PriceResolver`), `booking`/`queue` domain only.

Every use case returns `Future<Either<Failure, T>>` or a `Stream`, is registered in
`lib/core/utils/services_locator.dart` and listed in `test/core/utils/services_locator_test.dart`.

## Rules (pure, fully unit-tested)

| Rule | Contract |
| --- | --- |
| `Money` | `int minor` value type; `+`, `-`, `percentOf(pct, roundMinor, favour)`; never `double` in stored values |
| `DiscountMath.apply(lines, invoiceDiscount, roundMinor)` | returns lines with `discount`, `invoiceShare` (largest remainder, Σ shares = invoice discount exactly), `total`; percent discounts rounded up to `roundMinor` in the patient's favour; never a negative total |
| `DiscountMath.percentGiven(invoice)` | (line + invoice discounts) × 100 ÷ subtotal, as an exact rational compared with the limit |
| `DiscountLimit.check(percentGiven, maxPct?)` | `ok` or `overLimit(maxPct)`; `null` max = no limit |
| `InvoiceStatus.of(total, paidNet, voided)` | `open` \| `partlyPaid` \| `paid` \| `overpaid` \| `void` (data-model §6) |
| `PaymentSplit.oldestFirst(openInvoices, amount)` | `[(invoiceId, amount)]` + `extraToCredit`; invoices ordered by `issuedAt`, then number |
| `RefundRules.maxRefund(payment, earlierRefunds)` | payment − Σ earlier refunds; a request above it → `RefundTooLarge` |
| `VisitBillingDiff.of(invoicesOfAppointment, tickedServices)` | `nothing` \| `replace(voidId, newLines)` \| `extra(newLines)` \| `needsRefund(paidLinesRemoved)` (research R11) |
| `MoneyNumber.invoice / receipt(branch, device, serial)` | `CAI-A-I000123` / `CAI-A-R000123` |
| `ToothSite.isValid(text)` | FDI permanent `11–48`, primary `51–85`, or free body-part text ≤ 40 |
| `MostUsed.rank(counts, catalogOrder)` | services and diagnoses for the doctor, top first, ties by catalog order |

## Entities

`VisitEntity`, `VisitItemEntity`, `InvoiceEntity` (+ derived `status`, `paidNet`), `InvoiceLineEntity`,
`PaymentEntity`, `PaymentMethodEntity`, `ReviewFlagEntity`, `PatientBalance` (`owed` > 0 or
`credit` > 0), `MoneySettings` (data-model §1, with defaults), `RoleMoney` (`maxDiscountPct?`,
the five permissions), `ReceiptDocument` (everything a receipt prints, already in the screen's
language), `VisitSlipDocument`.

## Use cases

| Use case | Does | Failures |
| --- | --- | --- |
| `WatchVisitDraftUsecase(appointmentId?, contactId, doctorId)` | stream: most-used services and diagnoses, ticked booked service, prices, patient balance and credit | `NotFound` |
| `ResolveLinePriceUsecase(itemId, doctorId, branchId)` | list price and source via `PriceResolver` | — |
| `RecordVisitAndBillUsecase(draft, discounts, collect?)` | **one transaction**: visit + items (mergeable), `VisitBillingDiff` outcome (void / new / extra invoice + lines), optional payment rows, numbers, events, audit (price typed or edited, discount); returns invoice and receipt ids | `NoService`, `PriceMissing(line)`, `OverDiscountLimit(max)`, `ReasonRequired`, `NoPermission`, `NeedsRefund(lines)` |
| `CreateArrivalInvoiceUsecase(appointmentId)` | called by slice 004's arrival when `fee_due = on_arrival` and the appointment has a service; same transaction as the arrival | `PriceMissing` (arrival continues, invoice skipped with a notice) |
| `CollectUsecase(contactId, invoiceId?, amount, methodId, reference?, useCredit)` | payment rows (one invoice, or `PaymentSplit` from the profile), extra to `deposit`, `credit_use` pair, receipt number, events | `ReferenceRequired`, `MethodOff`, `NoPermission`, `NothingOwed` |
| `TakeDepositUsecase(contactId, amount, methodId, reference?)` | `deposit` row, receipt, event | as above |
| `VoidInvoiceUsecase(invoiceId, reason)` | `invoice_voids` row, audit, event | `HasPayments`, `AlreadyVoid`, `NoPermission`, `ReasonRequired` |
| `RefundUsecase(paymentId, amount, reason, to: cash(methodId) \| credit)` | `refund` row (and `deposit` for credit), receipt, audit, event | `RefundTooLarge`, `NoPermission`, `ReasonRequired` |
| `WatchPatientMoneyUsecase(contactId)` | stream: balance, invoices with status, payments, deposits, refunds (newest first) | — |
| `WatchBalanceAtArrivalUsecase(contactId)` | stream for the arrival step's "Owes 300" / "In credit 200"; writes `balance_reminded` once per arrival | — |
| `BuildReceiptUsecase(receiptNo, copy: bool)` | `ReceiptDocument` from local rows + settings + brand | `NotFound` |
| `BuildVisitSlipUsecase(appointmentId)` | `VisitSlipDocument` | `NotFound` |
| `PrintDocumentUsecase(doc)` / `SavePdfUsecase(doc, path)` | through `DocumentPrinter` (data: `pdf` + `printing`) | `PrintFailed` |
| `WatchReviewFlagsUsecase()` | owner's "To review" list with the money row and member names | — |
| `DecideReviewFlagUsecase(flagId, accept \| reverse(reason))` | reverse: saves the void or refund locally first, then calls `decide_review_flag` (online) | `Offline`, `AlreadyDecided`, `NoPermission` |
| `WatchMoneySettingsUsecase` / `SaveMoneySettingsUsecase(patch)` | `set_clinic_rules` (online, as slice 004 rules) | `Offline`, `Invalid(field)` |
| `WatchPaymentMethodsUsecase` / `SavePaymentMethodUsecase` / `ReorderPaymentMethodsUsecase` | `merge_row` rows; keeps one active cash method | `LastCashMethod` |
| `SaveRoleMoneyUsecase(roleId, patch)` | `set_role_money` (online) | `Offline`, `NoPermission`, `OwnerKeepsReview` |
| `SaveClinicBrandUsecase(logoBytes?, phone, address)` | Storage upload + `set_clinic_rules` | `Offline`, `FileTooLarge`, `BadImage` |

Permission checks on the PC use the current member's role (synced `roles`) before saving; the server
re-checks and flags (research R2, R9).

## Repositories (domain interfaces)

`VisitsRepo` (draft, record, most-used, history), `BillingRepo` (invoices, payments, balances,
numbers, review flags), `MoneySettingsRepo` (settings, methods, role money, brand),
`DocumentPrinter` (print, save). Data implementations use `AppDatabase` (local), `merge_row` via the
sync queue, `record_money` via the connector, and Supabase RPCs for the online-only settings.
