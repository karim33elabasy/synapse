import 'package:dartz/dartz.dart';
import 'package:synapse/core/approvals/domain/entities/approval.dart';
import 'package:synapse/core/approvals/domain/entities/approver.dart';
import 'package:synapse/core/failure/failure.dart';

/// Approval requests on this PC (they sync like any other row).
abstract class ApprovalsRepo {
  /// Files a `pending` request for the working date [expiresOn]. Returns its id.
  Future<Either<Failure, String>> request({
    required ApprovalKind kind,
    required String entity,
    required String entityId,
    required String branchId,
    required String reason,
    required DateTime expiresOn,
    int? amountMinor,
    double? pct,
  });

  Future<Either<Failure, Approval?>> get(String id);

  /// Records the decision. [deviceId] is `'pin'` for a PIN decision, else this PC's id.
  Future<Either<Failure, void>> decide({
    required String id,
    required bool approve,
    required String approverId,
    required String deviceId,
    String? rejectReason,
  });

  /// Moves a pending request to `no_longer_needed` (the requester withdrew it) or `expired`.
  Future<Either<Failure, void>> close(String id, ApprovalStatus status);

  Stream<Either<Failure, List<Approval>>> watchPending();

  Stream<Either<Failure, List<Approval>>> watchForEntity(String entity, String entityId);

  /// An active member with their role's permissions and limits, or null when none matches.
  Future<Either<Failure, Approver?>> approver(String memberId);

  /// Active members who may approve requests, for the PIN dialog.
  Future<Either<Failure, List<Approver>>> approvers();
}
