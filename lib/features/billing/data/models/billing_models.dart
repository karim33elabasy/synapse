import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/billing_cols.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';

/// Rows of the money tables to entities.
abstract class BillingModels {
  static int _i(Object? v) => (v as num?)?.toInt() ?? 0;

  static String? _s(Object? v) {
    final String? t = v as String?;
    return t == null || t.isEmpty ? null : t;
  }

  static PaymentMethodEntity method(DbRow r) {
    Map<String, dynamic> names = const <String, dynamic>{};
    try {
      final Object? decoded = jsonDecode((r['name_i18n'] as String?) ?? '{}');
      if (decoded is Map<String, dynamic>) {
        names = decoded;
      }
    } on FormatException {
      // an unreadable name list shows the glossary text
    }
    return PaymentMethodEntity(
      id: r['id'] as String,
      code: r['code'] as String,
      kind: PaymentMethodKind.values.firstWhere(
        (PaymentMethodKind k) => k.name == r['kind'],
        orElse: () => PaymentMethodKind.other,
      ),
      nameAr: names['ar'] as String? ?? '',
      nameEn: names['en'] as String? ?? '',
      needsReference: _i(r['needs_reference']) == 1,
      sort: _i(r['sort']),
      isActive: _i(r['is_active']) == 1,
      destAccountId: _s(r[PaymentMethodsCols.destAccountId]),
    );
  }

  static InvoiceLineEntity line(DbRow r) => InvoiceLineEntity(
    id: r['id'] as String,
    invoiceId: r['invoice_id'] as String,
    itemId: _s(r['item_id']),
    description: r['description'] as String,
    qty: _i(r['qty']),
    site: _s(r['site']),
    listPriceMinor: r['list_price_minor'] == null ? null : _i(r['list_price_minor']),
    unitPriceMinor: _i(r['unit_price_minor']),
    priceSource: PriceSource.values.firstWhere(
      (PriceSource s) => s.name == r['price_source'],
      orElse: () => PriceSource.rule,
    ),
    discountMinor: _i(r['discount_minor']),
    discountReasonText: _s(r['discount_reason_text']),
    invoiceDiscountShareMinor: _i(r['invoice_discount_share_minor']),
    totalMinor: _i(r['total_minor']),
    sort: _i(r['sort']),
  );

  static InvoiceEntity invoice(DbRow r, List<InvoiceLineEntity> lines) => InvoiceEntity(
    id: r['id'] as String,
    number: r['number'] as String,
    contactId: r['contact_id'] as String,
    branchId: r['branch_id'] as String,
    doctorId: _s(r['doctor_id']),
    visitId: _s(r['visit_id']),
    appointmentId: _s(r['appointment_id']),
    currency: r['currency'] as String,
    subtotalMinor: _i(r['subtotal_minor']),
    lineDiscountMinor: _i(r['line_discount_minor']),
    invoiceDiscountMinor: _i(r['invoice_discount_minor']),
    invoiceDiscountReasonText: _s(r['invoice_discount_reason_text']),
    totalMinor: _i(r['total_minor']),
    issuedAt: DateTime.parse(r['issued_at'] as String),
    paidNetMinor: _i(r['paid_net']),
    voided: _i(r['voided']) == 1,
    voidReasonText: _s(r['void_reason']),
    lines: lines,
  );

  static PaymentEntity payment(DbRow r) => PaymentEntity(
    id: r['id'] as String,
    receiptNo: r['receipt_no'] as String,
    groupId: r['group_id'] as String,
    kind: switch (r['kind']) {
      'deposit' => PaymentKind.deposit,
      'refund' => PaymentKind.refund,
      'credit_use' => PaymentKind.creditUse,
      'opening_balance' => PaymentKind.openingBalance,
      _ => PaymentKind.payment,
    },
    contactId: r['contact_id'] as String,
    invoiceId: _s(r['invoice_id']),
    methodId: _s(r['payment_method_id']),
    reversesPaymentId: _s(r['reverses_payment_id']),
    amountMinor: _i(r['amount_minor']),
    currency: r['currency'] as String,
    reference: _s(r['reference']),
    reasonText: _s(r['reason_text']),
    receivedBy: r['received_by'] as String,
    paidAt: DateTime.parse(r['paid_at'] as String),
    accountId: _s(r[PaymentsCols.accountId]),
  );

  static ReviewFlagEntity flag(DbRow r) {
    Map<String, dynamic> details = const <String, dynamic>{};
    try {
      final Object? decoded = jsonDecode((r['details'] as String?) ?? '{}');
      if (decoded is Map<String, dynamic>) {
        details = decoded;
      }
    } on FormatException {
      // no details to show
    }
    return ReviewFlagEntity(
      id: r['id'] as String,
      entity: r['entity'] as String,
      entityId: r['entity_id'] as String,
      rule: switch (r['rule']) {
        'over_discount_limit' => ReviewRule.overDiscountLimit,
        'no_permission' => ReviewRule.noPermission,
        'member_disabled' => ReviewRule.memberDisabled,
        'over_refund' => ReviewRule.overRefund,
        'void_with_payments' => ReviewRule.voidWithPayments,
        'licence_expired' => ReviewRule.licenceExpired,
        'late_entry' => ReviewRule.lateEntry,
        'cash_difference' => ReviewRule.cashDifference,
        'expected_mismatch' => ReviewRule.expectedMismatch,
        'approval_invalid' => ReviewRule.approvalInvalid,
        'payment_account_mismatch' => ReviewRule.paymentAccountMismatch,
        'clock_backdated' => ReviewRule.clockBackdated,
        'clock_future' => ReviewRule.clockFuture,
        'over_payout_limit' => ReviewRule.overPayoutLimit,
        'no_pay_order' => ReviewRule.noPayOrder,
        'account_not_allowed' => ReviewRule.accountNotAllowed,
        'bad_reversal' => ReviewRule.badReversal,
        'over_expense_limit' => ReviewRule.overExpenseLimit,
        'instalment_double' => ReviewRule.instalmentDouble,
        _ => ReviewRule.totalsMismatch,
      },
      details: details,
      status: r['status'] as String,
      createdAt: DateTime.parse(r['created_at'] as String),
      reason: _s(r['reason']),
      label: (r['label'] as String?) ?? '',
      amountMinor: _i(r['amount_minor']),
      memberName: (r['by_name'] as String?) ?? '',
      decidedBy: _s(r['decided_by']),
    );
  }
}
