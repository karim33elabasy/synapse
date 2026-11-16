import 'package:dartz/dartz.dart';
import 'package:synapse/core/approvals/data/approvals_local.dart';
import 'package:synapse/core/approvals/domain/entities/approval.dart';
import 'package:synapse/core/approvals/domain/entities/approver.dart';
import 'package:synapse/core/approvals/domain/repo/approvals_repo.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';

class ApprovalsRepoImpl with RepoExecutor implements ApprovalsRepo {
  const ApprovalsRepoImpl({required this.local, required this.identity});

  final ApprovalsLocal local;
  final CurrentIdentity identity;

  @override
  Future<Either<Failure, String>> request({
    required ApprovalKind kind,
    required String entity,
    required String entityId,
    required String branchId,
    required String reason,
    required DateTime expiresOn,
    int? amountMinor,
    double? pct,
  }) => execute(
    () => local.insertPending(
      kind: kind,
      entity: entity,
      entityId: entityId,
      branchId: branchId,
      requestedBy: identity.memberId,
      reason: reason,
      expiresOn: expiresOn,
      amountMinor: amountMinor,
      pct: pct,
    ),
  );

  @override
  Future<Either<Failure, Approval?>> get(String id) => execute(() => local.get(id));

  @override
  Future<Either<Failure, void>> decide({
    required String id,
    required bool approve,
    required String approverId,
    required String deviceId,
    String? rejectReason,
  }) => execute(
    () => local.decide(
      id: id,
      approve: approve,
      approverId: approverId,
      deviceId: deviceId,
      rejectReason: rejectReason,
    ),
  );

  @override
  Future<Either<Failure, void>> close(String id, ApprovalStatus status) =>
      execute(() => local.close(id, status));

  @override
  Stream<Either<Failure, List<Approval>>> watchPending() => executeStream(local.watchPending);

  @override
  Stream<Either<Failure, List<Approval>>> watchForEntity(String entity, String entityId) =>
      executeStream(() => local.watchForEntity(entity, entityId));

  @override
  Future<Either<Failure, Approver?>> approver(String memberId) =>
      execute(() => local.approver(memberId));

  @override
  Future<Either<Failure, List<Approver>>> approvers() => execute(local.approvers);
}
