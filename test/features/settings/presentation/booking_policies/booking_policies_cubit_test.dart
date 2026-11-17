import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/policy_repository.dart';
import 'package:synapse/core/region/policy_resolver.dart';
import 'package:synapse/features/settings/presentation/booking_policies/manager/booking_policies_cubit.dart';

import '../../../../helpers/test_database.dart';

class _FakeRepo implements PolicyRepository {
  final StreamController<List<PolicyRow>> rows = StreamController<List<PolicyRow>>.broadcast();
  final List<Map<String, Object?>> calls = <Map<String, Object?>>[];
  Failure? fail;

  @override
  Stream<List<PolicyRow>> watchRows() => rows.stream;

  @override
  Stream<BookingSettings> watchFor({required String? branchId, required String doctorId}) =>
      const Stream<BookingSettings>.empty();

  @override
  Future<Either<Failure, int>> set({
    required PolicyLevel level,
    String? branchId,
    String? departmentId,
    String? doctorId,
    required PolicyKey key,
    required Object? value,
    ApplyDown applyDown = ApplyDown.none,
    List<String>? applyIds,
  }) async {
    calls.add(<String, Object?>{
      'level': level,
      'branch': branchId,
      'key': key,
      'value': value,
      'apply': applyDown,
    });
    return fail == null ? const Right<Failure, int>(1) : Left<Failure, int>(fail!);
  }

  @override
  Future<Either<Failure, int>> setForBranches({
    required List<String> branchIds,
    required PolicyKey key,
    required Object? value,
    ApplyDown applyDown = ApplyDown.none,
  }) async {
    calls.add(<String, Object?>{'branches': branchIds, 'key': key, 'value': value});
    return fail == null ? Right<Failure, int>(branchIds.length) : Left<Failure, int>(fail!);
  }
}

void main() {
  late TestDatabase t;
  late _FakeRepo repo;
  late BookingPoliciesCubit cubit;

  setUp(() async {
    t = await TestDatabase.open();
    await t.db.writeTransaction((tx) async {
      await tx.executeLocal(
        "INSERT INTO ${Tables.branches} (id, org_id, name, is_active) VALUES ('b1','o','Main',1),('b2','o','East',1)",
      );
    });
    repo = _FakeRepo();
    cubit = BookingPoliciesCubit(repo: repo, db: t.db);
    await cubit.stream.firstWhere((BookingPoliciesState s) => !s.loading);
  });

  tearDown(() async {
    await cubit.close();
    await repo.rows.close();
    await t.dispose();
  });

  test('builds the tree and selects the institution', () {
    expect(cubit.state.nodes.map((PolicyNode n) => n.level).toList(), <PolicyLevel>[
      PolicyLevel.institution,
      PolicyLevel.branch,
      PolicyLevel.branch,
    ]);
    expect(cubit.state.selected?.level, PolicyLevel.institution);
  });

  test('select changes the selected node', () {
    cubit.select(cubit.state.nodes[1]);
    expect(cubit.state.selected?.id, 'b2' == cubit.state.nodes[1].id ? 'b2' : 'b1');
  });

  test('setValue saves at the selected level', () async {
    final PolicyNode branch = cubit.state.nodes[1];
    cubit.select(branch);
    await cubit.setValue(PolicyKey.slotMinutes, 20, applyDown: ApplyDown.all);
    expect(repo.calls.single['level'], PolicyLevel.branch);
    expect(repo.calls.single['branch'], branch.id);
    expect(repo.calls.single['value'], 20);
    expect(repo.calls.single['apply'], ApplyDown.all);
    expect(cubit.state.saved, 1);
    expect(cubit.state.busy, isFalse);
  });

  test('follow sends a null value', () async {
    await cubit.follow(PolicyKey.allowOver);
    expect(repo.calls.single['value'], isNull);
    expect(repo.calls.single['key'], PolicyKey.allowOver);
  });

  test('an offline failure is kept and nothing is marked saved', () async {
    repo.fail = const NeedsInternetFailure();
    await cubit.setValue(PolicyKey.slotMinutes, 15);
    expect(cubit.state.failure, isA<NeedsInternetFailure>());
    expect(cubit.state.saved, 0);
  });

  test('a branch manager only sees their branches', () async {
    final BookingPoliciesCubit scoped = BookingPoliciesCubit(
      repo: repo,
      db: t.db,
      branchScope: <String>['b1'],
    );
    await scoped.stream.firstWhere((BookingPoliciesState s) => !s.loading);
    expect(scoped.state.nodes.where((PolicyNode n) => n.level == PolicyLevel.branch).length, 1);
    await scoped.close();
  });

  Future<void> addDoctors() => t.db.writeTransaction((tx) async {
    await tx.executeLocal(
      "INSERT INTO ${Tables.doctors} (id, org_id, name, department_id, branch_ids, is_active) VALUES "
      "('d1','o','Dr One',NULL,'[\"b1\"]',1),('d2','o','Dr Two',NULL,'[\"b2\"]',1),"
      "('d3','o','Dr Three',NULL,NULL,1)",
    );
  });

  test('a scoped manager sees only their branches and doctors wholly inside them', () async {
    await addDoctors();
    final BookingPoliciesCubit scoped = BookingPoliciesCubit(
      repo: repo,
      db: t.db,
      branchScope: <String>['b1'],
    );
    await scoped.stream.firstWhere(
      (BookingPoliciesState s) => !s.loading && s.nodes.any((PolicyNode n) => n.id == 'd1'),
    );
    expect(scoped.state.scoped, isTrue);
    expect(scoped.state.nodes.map((PolicyNode n) => n.id).toList(), <String?>['b1', 'd1']);
    expect(scoped.state.selected?.id, 'b1');
    await scoped.close();
  });

  test('a branch reaches its own doctors and all-branch doctors only', () async {
    await addDoctors();
    await cubit.stream.firstWhere(
      (BookingPoliciesState s) => s.nodes.any((PolicyNode n) => n.id == 'd3'),
    );
    repo.rows.add(const <PolicyRow>[
      PolicyRow(level: PolicyLevel.doctor, doctorId: 'd1', key: PolicyKey.slotMinutes, value: 10),
      PolicyRow(level: PolicyLevel.doctor, doctorId: 'd2', key: PolicyKey.slotMinutes, value: 10),
      PolicyRow(level: PolicyLevel.doctor, doctorId: 'd3', key: PolicyKey.slotMinutes, value: 10),
    ]);
    await cubit.stream.firstWhere((BookingPoliciesState s) => s.rows.length == 3);
    final PolicyNode b1 = cubit.state.nodes.firstWhere((PolicyNode n) => n.id == 'b1');
    expect(
      cubit.state.overridingBelow(b1, PolicyKey.slotMinutes).map((PolicyNode n) => n.id).toSet(),
      <String>{'d1', 'd3'},
    );
  });

  test('setForBranches sets each chosen branch once and reports the count', () async {
    await cubit.setForBranches(<String>['b1', 'b2', 'b1'], PolicyKey.lateAfterMin, 15);
    expect(repo.calls.single['branches'], <String>['b1', 'b2']);
    expect(cubit.state.saved, 1);
    expect(cubit.state.lastSpread, 2);
    await cubit.setValue(PolicyKey.slotMinutes, 20);
    expect(cubit.state.lastSpread, 0);
  });

  test('setForBranches with no branches does nothing', () async {
    await cubit.setForBranches(const <String>[], PolicyKey.lateAfterMin, 15);
    expect(repo.calls, isEmpty);
  });
}
