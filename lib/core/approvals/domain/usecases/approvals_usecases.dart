import 'package:dartz/dartz.dart';
import 'package:synapse/core/approvals/data/pin_lock.dart';
import 'package:synapse/core/approvals/domain/approval_rules.dart';
import 'package:synapse/core/approvals/domain/entities/approval.dart';
import 'package:synapse/core/approvals/domain/entities/approval_policy.dart';
import 'package:synapse/core/approvals/domain/entities/approver.dart';
import 'package:synapse/core/approvals/domain/params/approval_params.dart';
import 'package:synapse/core/approvals/domain/repo/approvals_repo.dart';
import 'package:synapse/core/auth/data/pin_hasher.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/approval_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/clinic_time.dart';

typedef MemberReader = CurrentMember? Function();
typedef PolicyReader = ApprovalPolicy Function();

/// The clinic's current working date (clinic-local, shifted by the day-change hour), at midnight.
DateTime workingDateOf(DateTime nowUtc, String timezone, int dayChangeHour) {
  final ClinicNow n = ClinicTime.at(nowUtc, timezone);
  return n.minutes < dayChangeHour * 60 ? n.date.subtract(const Duration(days: 1)) : n.date;
}

Failure _reasonFailure(String reason) => switch (reason) {
  'no_permission' => const NotAllowedFailure(),
  'self_approval' => const ValidationFailure(
    field: 'approval',
    messageKey: ApprovalStrings.approvalsErrSelf,
  ),
  'wrong_branch' => const ValidationFailure(
    field: 'approval',
    messageKey: ApprovalStrings.approvalsErrBranch,
  ),
  _ => const ValidationFailure(field: 'approval', messageKey: ApprovalStrings.approvalsErrLimit),
};

const Failure _notPending = ValidationFailure(
  field: 'approval',
  messageKey: ApprovalStrings.approvalsErrNotPending,
);

const Failure _pinNotHere = ValidationFailure(
  field: 'approval',
  messageKey: ApprovalStrings.approvalsErrPinNotHere,
);

const Failure _wrongMode = ValidationFailure(
  field: 'approval',
  messageKey: ApprovalStrings.approvalsErrMode,
);

/// Whether a request has run out (clinic-local), as [ApprovalRules.isExpired] decides.
typedef ExpiryCheck = bool Function(Approval a);

bool _never(Approval _) => false;

/// Pending requests this member may decide: not their own, and in a branch they cover.
class WatchPendingApprovalsUsecase extends StreamUsecase<List<Approval>, NoParams> {
  const WatchPendingApprovalsUsecase({required this.repo, this.member});

  final ApprovalsRepo repo;

  /// The unlocked member; null (tests) lists every pending request.
  final MemberReader? member;

  @override
  Stream<Either<Failure, List<Approval>>> call({required NoParams params}) =>
      repo.watchPending().map(
        (Either<Failure, List<Approval>> r) => r.map((List<Approval> all) {
          final CurrentMember? m = member?.call();
          if (m == null) {
            return all;
          }
          return all
              .where(
                (Approval a) => a.requestedBy != m.memberId && m.limits.branches.covers(a.branchId),
              )
              .toList();
        }),
      );
}

class WatchApprovalsForEntityUsecase
    extends StreamUsecase<List<Approval>, WatchApprovalsForEntityParams> {
  const WatchApprovalsForEntityUsecase({required this.repo});

  final ApprovalsRepo repo;

  @override
  Stream<Either<Failure, List<Approval>>> call({required WatchApprovalsForEntityParams params}) =>
      repo.watchForEntity(params.entity, params.entityId);
}

class ListApproversUsecase extends MainUsecase<List<Approver>, NoParams> {
  const ListApproversUsecase({required this.repo});

  final ApprovalsRepo repo;

  @override
  Future<Either<Failure, List<Approver>>> call({required NoParams params}) => repo.approvers();
}

class RequestApprovalUsecase extends MainUsecase<String, RequestApprovalParams> {
  const RequestApprovalUsecase({
    required this.repo,
    required this.now,
    required this.timezone,
    required this.dayChangeHour,
  });

  final ApprovalsRepo repo;
  final DateTime Function() now;
  final String Function() timezone;
  final int Function() dayChangeHour;

  @override
  Future<Either<Failure, String>> call({required RequestApprovalParams params}) {
    final int len = params.reason.trim().length;
    if (len == 0) {
      return Future<Either<Failure, String>>.value(
        const Left<Failure, String>(ReasonRequiredFailure()),
      );
    }
    if (len < 3 || len > 200) {
      return Future<Either<Failure, String>>.value(
        const Left<Failure, String>(
          ValidationFailure(field: 'reason', messageKey: ApprovalStrings.approvalsErrReason),
        ),
      );
    }
    return repo.request(
      kind: params.kind,
      entity: params.entity,
      entityId: params.entityId,
      branchId: params.branchId,
      reason: params.reason.trim(),
      expiresOn: workingDateOf(now(), timezone(), dayChangeHour()),
      amountMinor: params.amountMinor,
      pct: params.pct,
    );
  }
}

/// Approves on this PC with the approver's own PIN. Offline-safe; the row is flagged
/// `decided_device_id = 'pin'`.
class ApproveWithPinUsecase extends MainUsecase<void, ApproveWithPinParams> {
  const ApproveWithPinUsecase({
    required this.repo,
    required this.lock,
    required this.hasher,
    required this.policy,
    this.expired = _never,
  });

  final ApprovalsRepo repo;
  final PinLock lock;
  final PinHasher hasher;
  final PolicyReader policy;
  final ExpiryCheck expired;

  @override
  Future<Either<Failure, void>> call({required ApproveWithPinParams params}) async {
    if (await lock.lockedUntil(params.approverId) != null) {
      return const Left<Failure, void>(PinBlockedFailure());
    }
    final ApprovalPolicy p = policy();
    if (p.mode == ApprovalMode.remoteOnly) {
      return const Left<Failure, void>(_wrongMode);
    }
    final Either<Failure, Approval?> found = await repo.get(params.approvalId);
    final Approval? a = found.fold((_) => null, (Approval? v) => v);
    if (a == null) {
      return found.isLeft()
          ? Left<Failure, void>(found.swap().getOrElse(() => const NotFoundFailure()))
          : const Left<Failure, void>(NotFoundFailure());
    }
    if (!a.isPending || expired(a)) {
      return const Left<Failure, void>(_notPending);
    }
    final Either<Failure, Approver?> who = await repo.approver(params.approverId);
    final Approver? ap = who.fold((_) => null, (Approver? v) => v);
    if (ap == null) {
      return const Left<Failure, void>(NotAllowedFailure());
    }
    // The PIN first: without it, nothing about the approver's limits is revealed.
    final String? hash = ap.pinHash;
    if (hash == null || hash.isEmpty) {
      // PIN hashes never sync (review D item 9): this PC has the approver's only if they signed in here.
      return const Left<Failure, void>(_pinNotHere);
    }
    if (!await hasher.verify(params.pin, hash)) {
      final int left = await lock.recordFailure(ap.id);
      return Left<Failure, void>(
        left <= 0 ? const PinBlockedFailure() : WrongPinFailure(triesLeft: left),
      );
    }
    await lock.recordSuccess(ap.id);
    final String? why = ApprovalRules.canDecide(
      approverId: ap.id,
      permissions: ap.permissions,
      limits: ap.limits,
      a: a,
      policy: p,
      approverLimitMinor: ap.limits.maxDiscountMinor,
    );
    if (why != null) {
      return Left<Failure, void>(_reasonFailure(why));
    }
    return repo.decide(id: a.id, approve: true, approverId: ap.id, deviceId: 'pin');
  }
}

/// Approves or rejects as the signed-in member (the remote path). The policy may forbid it.
class DecideApprovalUsecase extends MainUsecase<void, DecideApprovalParams> {
  const DecideApprovalUsecase({
    required this.repo,
    required this.member,
    required this.policy,
    required this.deviceId,
    required this.approve,
    this.expired = _never,
  });

  final ApprovalsRepo repo;
  final MemberReader member;
  final PolicyReader policy;
  final String Function() deviceId;
  final bool approve;
  final ExpiryCheck expired;

  @override
  Future<Either<Failure, void>> call({required DecideApprovalParams params}) async {
    final CurrentMember? m = member();
    final ApprovalPolicy p = policy();
    if (m == null) {
      return const Left<Failure, void>(NotAllowedFailure());
    }
    if (p.mode == ApprovalMode.pinOnly) {
      return const Left<Failure, void>(_wrongMode);
    }
    if (!approve && (params.rejectReason ?? '').trim().isEmpty) {
      return const Left<Failure, void>(ReasonRequiredFailure());
    }
    final Approval? a = (await repo.get(params.approvalId)).fold((_) => null, (Approval? v) => v);
    if (a == null) {
      return const Left<Failure, void>(NotFoundFailure());
    }
    if (!a.isPending || expired(a)) {
      return const Left<Failure, void>(_notPending);
    }
    final Approver? ap = (await repo.approver(m.memberId)).fold((_) => null, (Approver? v) => v);
    if (ap == null) {
      return const Left<Failure, void>(NotAllowedFailure());
    }
    final String? why = ApprovalRules.canDecide(
      approverId: ap.id,
      permissions: ap.permissions,
      limits: ap.limits,
      a: a,
      policy: p,
      approverLimitMinor: ap.limits.maxDiscountMinor,
    );
    if (why != null) {
      return Left<Failure, void>(_reasonFailure(why));
    }
    return repo.decide(
      id: a.id,
      approve: approve,
      approverId: ap.id,
      deviceId: deviceId(),
      rejectReason: approve ? null : params.rejectReason!.trim(),
    );
  }
}

/// The requester withdraws a request that is no longer needed.
class CancelApprovalUsecase extends MainUsecase<void, CancelApprovalParams> {
  const CancelApprovalUsecase({required this.repo, required this.member});

  final ApprovalsRepo repo;
  final MemberReader member;

  @override
  Future<Either<Failure, void>> call({required CancelApprovalParams params}) async {
    final CurrentMember? m = member();
    final Approval? a = (await repo.get(params.approvalId)).fold((_) => null, (Approval? v) => v);
    if (m == null || a == null || !a.isPending || a.requestedBy != m.memberId) {
      return const Left<Failure, void>(NotAllowedFailure());
    }
    return repo.close(a.id, ApprovalStatus.noLongerNeeded);
  }
}
