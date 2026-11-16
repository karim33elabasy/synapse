/// Columns of `approvals` (slice 007) and of the PC-only PIN attempt counter.
abstract class ApprovalsCols {
  static const String branchId = 'branch_id';
  static const String kind = 'kind';
  static const String entity = 'entity';
  static const String entityId = 'entity_id';
  static const String requestedBy = 'requested_by';
  static const String amountMinor = 'amount_minor';
  static const String pct = 'pct';
  static const String reason = 'reason';
  static const String status = 'status';
  static const String decidedBy = 'decided_by';
  static const String decidedAt = 'decided_at';
  static const String decidedDeviceId = 'decided_device_id';
  static const String rejectReason = 'reject_reason';
  static const String expiresOn = 'expires_on';
}

abstract class ApprovalPinAttemptsCols {
  static const String memberId = 'member_id';
  static const String failedCount = 'failed_count';
  static const String lockedUntil = 'locked_until';
  static const String updatedAt = 'updated_at';
}
