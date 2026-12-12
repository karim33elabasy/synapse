// Column names of the money tables (slice 005). Keep in step with the server migrations.

abstract class PaymentMethodsCols {
  static const String code = 'code';
  static const String kind = 'kind';
  static const String nameI18n = 'name_i18n';
  static const String needsReference = 'needs_reference';
  static const String sort = 'sort';
  static const String isActive = 'is_active';

  /// The money account a non-cash method pays into (null for cash: the drawer of the PC).
  static const String destAccountId = 'dest_account_id';
}

abstract class InvoicesCols {
  static const String number = 'number';
  static const String contactId = 'contact_id';
  static const String branchId = 'branch_id';
  static const String doctorId = 'doctor_id';
  static const String visitId = 'visit_id';
  static const String appointmentId = 'appointment_id';
  static const String replacesInvoiceId = 'replaces_invoice_id';
  static const String currency = 'currency';
  static const String subtotalMinor = 'subtotal_minor';
  static const String lineDiscountMinor = 'line_discount_minor';
  static const String invoiceDiscountMinor = 'invoice_discount_minor';
  static const String invoiceDiscountReasonCode = 'invoice_discount_reason_code';
  static const String invoiceDiscountReasonText = 'invoice_discount_reason_text';
  static const String totalMinor = 'total_minor';
  static const String payerShareMinor = 'payer_share_minor';
  static const String lineCount = 'line_count';
  static const String issuedAt = 'issued_at';
  static const String issuedBy = 'issued_by';
}

abstract class InvoiceLinesCols {
  static const String invoiceId = 'invoice_id';
  static const String itemId = 'item_id';
  static const String description = 'description';
  static const String qty = 'qty';
  static const String site = 'site';
  static const String listPriceMinor = 'list_price_minor';
  static const String unitPriceMinor = 'unit_price_minor';
  static const String priceSource = 'price_source';
  static const String discountMinor = 'discount_minor';
  static const String discountReasonCode = 'discount_reason_code';
  static const String discountReasonText = 'discount_reason_text';
  static const String invoiceDiscountShareMinor = 'invoice_discount_share_minor';
  static const String totalMinor = 'total_minor';
  static const String doctorId = 'doctor_id';
  static const String externalCostMinor = 'external_cost_minor';
  static const String sort = 'sort';

  /// A second earner on the line (assistant, anaesthetist; specs/015 R13), a doctor id.
  static const String assistantId = 'assistant_id';

  /// The approval this row cites (slice 007); null when none was needed.
  static const String approvalId = 'approval_id';
}

abstract class InvoiceVoidsCols {
  static const String invoiceId = 'invoice_id';
  static const String reasonCode = 'reason_code';
  static const String reasonText = 'reason_text';
  static const String voidedBy = 'voided_by';
  static const String voidedAt = 'voided_at';

  /// The approval this row cites (slice 007); null when none was needed.
  static const String approvalId = 'approval_id';
}

abstract class PaymentsCols {
  /// Snapshot of the method's money account at collection (null for cash).
  static const String accountId = 'account_id';
  static const String receiptNo = 'receipt_no';
  static const String groupId = 'group_id';
  static const String kind = 'kind';
  static const String contactId = 'contact_id';
  static const String branchId = 'branch_id';
  static const String invoiceId = 'invoice_id';
  static const String paymentMethodId = 'payment_method_id';
  static const String reversesPaymentId = 'reverses_payment_id';
  static const String amountMinor = 'amount_minor';
  static const String currency = 'currency';
  static const String reference = 'reference';
  static const String reasonCode = 'reason_code';
  static const String reasonText = 'reason_text';
  static const String receivedBy = 'received_by';
  static const String paidAt = 'paid_at';
  static const String cashDayId = 'cash_day_id';

  /// The approval this row cites (slice 007); null when none was needed.
  static const String approvalId = 'approval_id';

  /// The appointment this money was taken for (phase 3, review A item 22): the deposit on arrival; null otherwise.
  static const String appointmentId = 'appointment_id';

  /// The instalment agreement and the instalment (seq) this money was collected for (QA2 F53); null otherwise.
  static const String scheduleId = 'schedule_id';
  static const String scheduleSeq = 'schedule_seq';
}

abstract class ReviewFlagsCols {
  static const String entity = 'entity';
  static const String entityId = 'entity_id';
  static const String rule = 'rule';
  static const String details = 'details';
  static const String status = 'status';
  static const String decidedBy = 'decided_by';
  static const String decidedAt = 'decided_at';
  static const String reason = 'reason';
  static const String reversingEntity = 'reversing_entity';
  static const String reversingId = 'reversing_id';
  static const String createdAt = 'created_at';
  static const String updatedAt = 'updated_at';
}
