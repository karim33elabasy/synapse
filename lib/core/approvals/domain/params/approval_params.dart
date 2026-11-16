import 'package:equatable/equatable.dart';
import 'package:synapse/core/approvals/domain/entities/approval.dart';

class RequestApprovalParams extends Equatable {
  const RequestApprovalParams({
    required this.kind,
    required this.entity,
    required this.entityId,
    required this.branchId,
    required this.reason,
    this.amountMinor,
    this.pct,
  });

  final ApprovalKind kind;
  final String entity;
  final String entityId;
  final String branchId;
  final String reason;
  final int? amountMinor;
  final double? pct;

  @override
  List<Object?> get props => <Object?>[kind, entity, entityId, branchId, reason, amountMinor, pct];
}

class ApproveWithPinParams extends Equatable {
  const ApproveWithPinParams({
    required this.approvalId,
    required this.approverId,
    required this.pin,
  });

  final String approvalId;
  final String approverId;
  final String pin;

  // The PIN is left out of equality and of any printout.
  @override
  List<Object?> get props => <Object?>[approvalId, approverId];
}

class DecideApprovalParams extends Equatable {
  const DecideApprovalParams({required this.approvalId, this.rejectReason});

  final String approvalId;
  final String? rejectReason;

  @override
  List<Object?> get props => <Object?>[approvalId, rejectReason];
}

class CancelApprovalParams extends Equatable {
  const CancelApprovalParams({required this.approvalId});

  final String approvalId;

  @override
  List<Object?> get props => <Object?>[approvalId];
}

class WatchApprovalsForEntityParams extends Equatable {
  const WatchApprovalsForEntityParams({required this.entity, required this.entityId});

  final String entity;
  final String entityId;

  @override
  List<Object?> get props => <Object?>[entity, entityId];
}
