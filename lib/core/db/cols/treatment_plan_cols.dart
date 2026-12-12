/// `treatment_plans` (specs/031): a plan for one patient, proposed by a doctor, accepted or declined.
abstract class TreatmentPlansCols {
  static const String branchId = 'branch_id';
  static const String contactId = 'contact_id';
  static const String doctorId = 'doctor_id';
  static const String title = 'title';
  static const String notes = 'notes';

  /// `proposed`, `accepted`, `declined`, `done`, `cancelled`.
  static const String status = 'status';
  static const String proposedAt = 'proposed_at';
  static const String decidedAt = 'decided_at';
  static const String decidedBy = 'decided_by';

  /// A journey lost reason code (`price`, `fear`, ...).
  static const String declineReason = 'decline_reason';
  static const String declineNote = 'decline_note';

  /// How the doctor earns on this plan (specs/032 §E); null = the agreement's / doctor's / clinic's.
  static const String earningMode = 'earning_mode';

  /// A fixed fee per case for the plan's doctor, earned when the plan is done.
  static const String doctorFeeMinor = 'doctor_fee_minor';
}

/// `treatment_plan_items`: one step of a plan (a service or a few words, the teeth, the stage it belongs to, the
/// price estimated when planned, done / skipped, the visit that did it, the lab dates).
abstract class TreatmentPlanItemsCols {
  static const String planId = 'plan_id';
  static const String itemId = 'item_id';
  static const String label = 'label';

  /// FDI tooth numbers, comma separated ("11,21"), or a few words ("upper arch").
  static const String site = 'site';
  static const String stage = 'stage';
  static const String sort = 'sort';
  static const String qty = 'qty';
  static const String priceMinor = 'price_minor';

  /// `planned`, `done`, `skipped`.
  static const String status = 'status';
  static const String doneAt = 'done_at';
  static const String visitId = 'visit_id';
  static const String notes = 'notes';
  static const String labName = 'lab_name';
  static const String labSentOn = 'lab_sent_on';
  static const String labDueOn = 'lab_due_on';
  static const String labReceivedOn = 'lab_received_on';
  static const String labTryInOn = 'lab_try_in_on';

  /// Another doctor for this step (an outside surgeon); null = the plan's doctor.
  static const String doctorId = 'doctor_id';

  /// A fixed fee for this step's doctor, earned when the step is done.
  static const String doctorFeeMinor = 'doctor_fee_minor';
}
