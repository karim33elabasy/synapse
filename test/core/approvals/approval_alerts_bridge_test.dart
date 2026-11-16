import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/alerts/domain/alert_entity.dart';
import 'package:synapse/core/approvals/domain/entities/approval.dart';
import 'package:synapse/core/approvals/domain/entities/approval_policy.dart';
import 'package:synapse/core/approvals/domain/repo/approvals_repo.dart';
import 'package:synapse/core/approvals/manager/approval_alerts_bridge.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';

class _Repo implements ApprovalsRepo {
  final StreamController<Either<Failure, List<Approval>>> pending =
      StreamController<Either<Failure, List<Approval>>>.broadcast();
  Approval? lookup;
  final List<String> closed = <String>[];

  @override
  Future<Either<Failure, void>> close(String id, ApprovalStatus status) async {
    closed.add('$id:${status.value}');
    return const Right<Failure, void>(null);
  }

  @override
  Stream<Either<Failure, List<Approval>>> watchPending() => pending.stream;

  @override
  Future<Either<Failure, Approval?>> get(String id) async => Right<Failure, Approval?>(lookup);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Approval _a(String id, String by, {ApprovalStatus status = ApprovalStatus.pending}) => Approval(
  id: id,
  branchId: 'b',
  kind: ApprovalKind.discount,
  entity: 'invoice',
  entityId: 'i',
  requestedBy: by,
  reason: 'r',
  status: status,
  expiresOn: DateTime.utc(2026, 11, 16),
  createdAt: DateTime.utc(2026, 11, 16),
);

void main() {
  late _Repo repo;
  late List<AlertEntity> raised;
  late ApprovalAlertsBridge bridge;

  setUp(() {
    repo = _Repo();
    raised = <AlertEntity>[];
    bridge = ApprovalAlertsBridge(
      repo: repo,
      raise: (AlertEntity a) async => raised.add(a),
      policy: () => const ApprovalPolicy(),
    );
  });

  CurrentMember member(String id, {bool approver = false}) => CurrentMember(
    memberId: id,
    displayName: id,
    roleKey: RoleKey.owner,
    permissions: approver ? <Permission>{Permission.adminApproveRequests} : <Permission>{},
  );

  Future<void> emit(List<Approval> l) async {
    repo.pending.add(Right<Failure, List<Approval>>(l));
    await Future<void>.delayed(Duration.zero);
  }

  test('approver hears about new requests once, not the ones already waiting', () async {
    bridge.setMember(member('m', approver: true));
    await emit(<Approval>[_a('a1', 'x')]);
    expect(raised, isEmpty);
    await emit(<Approval>[_a('a1', 'x'), _a('a2', 'x')]);
    await emit(<Approval>[_a('a1', 'x'), _a('a2', 'x')]);
    expect(raised.map((AlertEntity a) => a.id), <String>['approval_new_a2']);
  });

  test('a member who cannot approve is not alerted', () async {
    bridge.setMember(member('m'));
    await emit(<Approval>[]);
    await emit(<Approval>[_a('a2', 'x')]);
    expect(raised, isEmpty);
  });

  test('requester hears when their request is decided', () async {
    bridge.setMember(member('m'));
    await emit(<Approval>[_a('a3', 'm')]);
    repo.lookup = _a('a3', 'm', status: ApprovalStatus.approved);
    await emit(<Approval>[]);
    await Future<void>.delayed(Duration.zero);
    expect(raised.single.id, 'approval_out_a3');
  });

  test('own request from an earlier day is expired', () async {
    bridge = ApprovalAlertsBridge(
      repo: repo,
      raise: (AlertEntity a) async => raised.add(a),
      policy: () => const ApprovalPolicy(),
      now: () => DateTime(2026, 11, 18, 10),
    );
    bridge.setMember(member('m'));
    await emit(<Approval>[_a('old', 'm'), _a('other', 'x')]);
    expect(repo.closed, <String>['old:expired']);
  });
}
