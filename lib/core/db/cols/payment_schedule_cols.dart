/// `payment_schedules` (specs/032 §D): an instalment agreement on an invoice and/or a treatment plan.
abstract class PaymentSchedulesCols {
  static const String branchId = 'branch_id';
  static const String contactId = 'contact_id';
  static const String invoiceId = 'invoice_id';
  static const String treatmentPlanId = 'treatment_plan_id';
  static const String totalMinor = 'total_minor';
  static const String currency = 'currency';

  /// JSON text: `[{"seq":0,"due_on":"2027-01-01","amount_minor":300000}, ...]`; seq 0 is the down payment.
  static const String instalments = 'instalments';

  /// `active` or `cancelled`.
  static const String status = 'status';
  static const String note = 'note';

  /// How the doctor earns on this agreement (specs/032 §E); null = the doctor's / clinic's default.
  static const String earningMode = 'earning_mode';
}
