/// `doctor_pay_plans` (specs/015): one dated version of a doctor's pay arrangement (merge_row).
abstract class DoctorPayPlansCols {
  static const String doctorId = 'doctor_id';

  /// The clinic date the version starts (`yyyy-MM-dd`).
  static const String validFrom = 'valid_from';
  static const String preset = 'preset';

  /// collection or production.
  static const String basis = 'basis';
  static const String fixedKind = 'fixed_kind';
  static const String fixedMinor = 'fixed_minor';
  static const String shareKind = 'share_kind';
  static const String shareValue = 'share_value';
  static const String discountRule = 'discount_rule';
  static const String deductExternal = 'deduct_external';
  static const String cardFeeBp = 'card_fee_bp';
  static const String guaranteeKind = 'guarantee_kind';
  static const String guaranteeMinor = 'guarantee_minor';
  static const String withholdingBp = 'withholding_bp';
  static const String assistKind = 'assist_kind';
  static const String assistValue = 'assist_value';
  static const String showStatement = 'show_statement';
  static const String note = 'note';
  static const String payEvery = 'pay_every';
  static const String payDay = 'pay_day';
  static const String targetMinor = 'target_minor';

  /// How the doctor earns on long treatments (instalment agreements, plans): on_collection,
  /// on_invoice, on_step or fixed_fee; null = the clinic's default (specs/032 §E).
  static const String longMode = 'long_mode';
}

/// `doctor_pay_rules` (specs/015): a share override per service, category or branch (merge_row).
abstract class DoctorPayRulesCols {
  static const String planId = 'plan_id';

  /// service, category or branch.
  static const String scope = 'scope';
  static const String targetId = 'target_id';
  static const String shareKind = 'share_kind';
  static const String shareValue = 'share_value';

  /// The earning mode of this service / category on long treatments; null = the doctor's.
  static const String earningMode = 'earning_mode';
}

/// `doctor_shifts_worked` (specs/015 R6): a shift attended; the id is deterministic (merge_row).
abstract class DoctorShiftsWorkedCols {
  static const String doctorId = 'doctor_id';
  static const String branchId = 'branch_id';

  /// The clinic date (`yyyy-MM-dd`).
  static const String date = 'date';
  static const String periodId = 'period_id';

  /// first_patient or manual.
  static const String how = 'how';
}

/// `doctor_earnings` (specs/015 R1): insert-only, sent through `record_doctor_earnings`.
abstract class DoctorEarningsCols {
  static const String doctorId = 'doctor_id';
  static const String branchId = 'branch_id';
  static const String earnedOn = 'earned_on';
  static const String source = 'source';
  static const String sourceId = 'source_id';
  static const String invoiceLineId = 'invoice_line_id';
  static const String role = 'role';
  static const String baseMinor = 'base_minor';
  static const String costMinor = 'cost_minor';
  static const String feeMinor = 'fee_minor';
  static const String discountMinor = 'discount_minor';
  static const String ruleSource = 'rule_source';
  static const String rateKind = 'rate_kind';
  static const String rateValue = 'rate_value';
  static const String planId = 'plan_id';
  static const String shareMinor = 'share_minor';

  /// case, step, step_fee or case_fee on the rows the server books for long treatments; null otherwise.
  static const String accrual = 'accrual';
}

/// `doctor_money` (specs/015 R7): payouts, advances and adjustments; insert-only, sent through
/// `record_doctor_money`. A mistake is a reversing row with a reason.
abstract class DoctorMoneyCols {
  static const String doctorId = 'doctor_id';
  static const String branchId = 'branch_id';

  /// payout, advance or adjustment.
  static const String kind = 'kind';
  static const String amountMinor = 'amount_minor';
  static const String withholdingMinor = 'withholding_minor';
  static const String currency = 'currency';
  static const String accountId = 'account_id';
  static const String cashDayId = 'cash_day_id';
  static const String instalments = 'instalments';
  static const String reason = 'reason';
  static const String periodTo = 'period_to';
  static const String reversesId = 'reverses_id';
  static const String approvalId = 'approval_id';

  /// The clinic day (`yyyy-MM-dd`).
  static const String paidAt = 'paid_at';
}
