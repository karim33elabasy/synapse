/// `expense_categories` (specs/014): the clinic's own expense items.
abstract class ExpenseCategoriesCols {
  static const String nameI18n = 'name_i18n';
  static const String presetKey = 'preset_key';
  static const String sort = 'sort';

  /// Offered in the receptionist's quick sheet.
  static const String desk = 'desk';
  static const String isActive = 'is_active';

  /// Who the item is charged to: `clinic`, `branch` or `doctor`.
  static const String scope = 'scope';
}

/// `expenses` (specs/014): money paid out; insert-only, a mistake is reversed with a reason.
abstract class ExpensesCols {
  static const String branchId = 'branch_id';
  static const String categoryId = 'category_id';
  static const String amountMinor = 'amount_minor';
  static const String currency = 'currency';
  static const String accountId = 'account_id';
  static const String cashDayId = 'cash_day_id';
  static const String paidTo = 'paid_to';
  static const String note = 'note';
  static const String reference = 'reference';
  static const String doctorId = 'doctor_id';
  static const String vatMinor = 'vat_minor';
  static const String supplierTaxNo = 'supplier_tax_no';
  static const String templateId = 'template_id';
  static const String approvalId = 'approval_id';
  static const String reversesExpenseId = 'reverses_expense_id';
  static const String reason = 'reason';
  static const String photoPath = 'photo_path';

  /// The clinic day it counts on (`yyyy-MM-dd`).
  static const String spentAt = 'spent_at';
  static const String recordedBy = 'recorded_by';

  /// The invoice line a lab bill is for (specs/015 R5): corrects the doctor's share openly.
  static const String invoiceLineId = 'invoice_line_id';

  /// The outside party (lab, supplier, service company) the expense is for.
  static const String vendorId = 'vendor_id';

  /// 1 when the expense pays down what the clinic owes [vendorId] (0: bought and paid on the spot).
  static const String paysVendor = 'pays_vendor';
}

/// `vendors`: the outside parties the clinic deals with (a lab, a supplier, a service company).
abstract class VendorsCols {
  static const String name = 'name';

  /// `lab`, `supplier`, `service` or `other`.
  static const String kind = 'kind';
  static const String phone = 'phone';
  static const String phone2 = 'phone2';
  static const String address = 'address';
  static const String taxNo = 'tax_no';
  static const String notes = 'notes';
  static const String defaultCategoryId = 'default_category_id';
  static const String isActive = 'is_active';
}

/// `vendor_bills`: what a vendor billed the clinic on account; insert-only, a mistake is reversed.
abstract class VendorBillsCols {
  static const String branchId = 'branch_id';
  static const String vendorId = 'vendor_id';
  static const String amountMinor = 'amount_minor';
  static const String currency = 'currency';

  /// The day on the vendor's bill (`yyyy-MM-dd`).
  static const String billedOn = 'billed_on';
  static const String dueOn = 'due_on';
  static const String reference = 'reference';
  static const String note = 'note';
  static const String categoryId = 'category_id';
  static const String doctorId = 'doctor_id';
  static const String contactId = 'contact_id';
  static const String invoiceLineId = 'invoice_line_id';
  static const String photoPath = 'photo_path';
  static const String reversesBillId = 'reverses_bill_id';
  static const String reason = 'reason';
}

/// `expense_templates` (specs/014): a monthly expense recorded with one tap (never by itself).
abstract class ExpenseTemplatesCols {
  static const String branchId = 'branch_id';
  static const String categoryId = 'category_id';
  static const String amountMinor = 'amount_minor';
  static const String accountId = 'account_id';
  static const String paidTo = 'paid_to';
  static const String note = 'note';

  /// 1–28, or 0 for the last day of the month.
  static const String dayOfMonth = 'day_of_month';
  static const String isActive = 'is_active';
}

/// `upload_queue` (device-only, specs/014 R7): files waiting to reach the clinic's storage.
abstract class UploadQueueCols {
  static const String bucket = 'bucket';
  static const String path = 'path';
  static const String localPath = 'local_path';
  static const String entity = 'entity';
  static const String entityId = 'entity_id';
  static const String attempts = 'attempts';
  static const String lastError = 'last_error';
  static const String nextAt = 'next_at';
  static const String createdAt = 'created_at';
}
