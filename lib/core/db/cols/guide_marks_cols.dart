/// `guide_marks` (specs/013): a guided step ticked by hand or skipped, shared by every PC.
abstract class GuideMarksCols {
  static const String branchId = 'branch_id';
  static const String flow = 'flow';
  static const String step = 'step';

  /// `ticket`, `appointment`, `visit`, `cash_day`, `absence`, `member_day` or `practice`.
  static const String subjectKind = 'subject_kind';
  static const String subjectId = 'subject_id';

  /// `done` or `skipped`.
  static const String state = 'state';
  static const String reason = 'reason';
}
