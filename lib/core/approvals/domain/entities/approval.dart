enum ApprovalKind {
  discount('discount'),
  refund('refund'),
  voidBill('void'),
  lateChange('late_change'),
  overbook('overbook'),

  /// Take money (a payment or a deposit) without billing.collect.
  collect('collect'),

  /// An expense above the role's limit (specs/014).
  expense('expense'),

  /// A doctor payout above the balance, given by someone without doctors.manage (specs/015).
  doctorAdvance('doctor_advance');

  const ApprovalKind(this.value);
  final String value;

  static ApprovalKind? of(String? v) {
    for (final ApprovalKind k in ApprovalKind.values) {
      if (k.value == v) {
        return k;
      }
    }
    return null;
  }
}

enum ApprovalStatus {
  pending('pending'),
  approved('approved'),
  rejected('rejected'),
  expired('expired'),
  noLongerNeeded('no_longer_needed');

  const ApprovalStatus(this.value);
  final String value;

  static ApprovalStatus of(String? v) => ApprovalStatus.values.firstWhere(
    (ApprovalStatus s) => s.value == v,
    orElse: () => ApprovalStatus.pending,
  );
}

/// One approval request (specs/007 data-model §4).
class Approval {
  const Approval({
    required this.id,
    required this.branchId,
    required this.kind,
    required this.entity,
    required this.entityId,
    required this.requestedBy,
    required this.reason,
    required this.status,
    required this.expiresOn,
    required this.createdAt,
    this.amountMinor,
    this.pct,
    this.decidedBy,
    this.decidedAt,
    this.decidedDeviceId,
    this.rejectReason,
  });

  final String id;
  final String branchId;
  final ApprovalKind kind;
  final String entity;
  final String entityId;
  final String requestedBy;
  final int? amountMinor;
  final double? pct;
  final String reason;
  final ApprovalStatus status;
  final String? decidedBy;
  final DateTime? decidedAt;
  final String? decidedDeviceId;
  final String? rejectReason;

  /// The working date the request was made on (clinic-local, date only).
  final DateTime expiresOn;
  final DateTime createdAt;

  bool get isPending => status == ApprovalStatus.pending;
}
