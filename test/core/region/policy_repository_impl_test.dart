import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/policy_repository.dart';
import 'package:synapse/core/region/policy_repository_impl.dart';
import 'package:synapse/core/strings/desk_strings.dart';

import '../../helpers/test_database.dart';

class _Identity implements CurrentIdentity {
  @override
  String get orgId => 'org1';
  @override
  String get branchId => 'b1';
  @override
  String get branchCode => 'AA';
  @override
  String get memberId => 'sara';
  @override
  String get deviceId => 'd1';
  @override
  String get deviceCode => 'A';
}

class _Remote implements PolicyRemote {
  Object? error;
  int changed = 1;
  final List<Map<String, Object?>> sent = <Map<String, Object?>>[];

  @override
  Future<int> setPolicy({required String memberId, required Map<String, Object?> params}) async {
    sent.add(params);
    if (error != null) {
      throw error!;
    }
    return changed;
  }

  @override
  Future<int> setPolicyBranches({
    required String memberId,
    required Map<String, Object?> params,
  }) async {
    sent.add(params);
    if (error != null) {
      throw error!;
    }
    return changed;
  }
}

void main() {
  late TestDatabase t;
  late _Remote remote;
  late PolicyRepositoryImpl repo;

  setUp(() async {
    t = await TestDatabase.open();
    remote = _Remote();
    repo = PolicyRepositoryImpl(db: t.db, remote: remote, identity: _Identity());
  });
  tearDown(() => t.dispose());

  Future<void> insertRow(String id, String level, String key, String value, {String? doctor}) =>
      t.db.writeTransaction<void>((tx) async {
        await tx.insert('booking_policy_settings', <String, Object?>{
          'id': id,
          'level': level,
          'doctor_id': doctor,
          'key': key,
          'value': value,
        });
      });

  test('set sends the RPC parameters and returns the changed count', () async {
    remote.changed = 3;
    final Either<Failure, int> r = await repo.set(
      level: PolicyLevel.branch,
      branchId: 'b1',
      key: PolicyKey.slotMinutes,
      value: 20,
      applyDown: ApplyDown.all,
    );
    expect(r, const Right<Failure, int>(3));
    expect(remote.sent.single, <String, Object?>{
      'p_org': 'org1',
      'p_level': 'branch',
      'p_branch': 'b1',
      'p_department': null,
      'p_doctor': null,
      'p_key': 'slot_minutes',
      'p_value': 20,
      'p_apply_down': 'all',
      'p_apply_ids': null,
    });
  });

  test('setForBranches sends one call with every branch', () async {
    remote.changed = 2;
    final Either<Failure, int> r = await repo.setForBranches(
      branchIds: <String>['b1', 'b2'],
      key: PolicyKey.lateAfterMin,
      value: 15,
    );
    expect(r, const Right<Failure, int>(2));
    expect(remote.sent.single, <String, Object?>{
      'p_org': 'org1',
      'p_branches': <String>['b1', 'b2'],
      'p_key': 'late_after_min',
      'p_value': 15,
      'p_apply_down': 'none',
    });
  });

  test('offline becomes the offline-policy failure', () async {
    remote.error = TimeoutException('x');
    final Either<Failure, int> r = await repo.set(
      level: PolicyLevel.institution,
      key: PolicyKey.allowOver,
      value: true,
    );
    expect(r.fold((Failure f) => f.messageKey, (_) => ''), DeskStrings.deskOfflinePolicy);
  });

  test('watchRows reads live rows and unwraps the value', () async {
    await insertRow('p1', 'institution', 'slot_minutes', '{"v": 25}');
    final List<dynamic> rows = await repo.watchRows().first;
    expect(rows.single.value, 25);
  });

  test('watchFor resolves the doctor row over the institution row', () async {
    await insertRow('p1', 'institution', 'slot_minutes', '{"v": 25}');
    await insertRow('p2', 'doctor', 'slot_minutes', '{"v": 10}', doctor: 'd9');
    final BookingSettings s = await repo.watchFor(branchId: 'b1', doctorId: 'd9').first;
    expect(s.slotMinutes, 10);
    final BookingSettings other = await repo.watchFor(branchId: 'b1', doctorId: 'd8').first;
    expect(other.slotMinutes, 25);
  });
}
