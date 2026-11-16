import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/features/audit/data/audit_local.dart';
import 'package:synapse/features/audit/domain/audit_entry.dart';
import 'package:synapse/features/audit/domain/usecases/audit_usecases.dart';
import 'package:synapse/features/audit/presentation/cubit/audit_cubit.dart';

class _Local implements AuditLocal {
  final StreamController<List<AuditEntry>> ctrl = StreamController<List<AuditEntry>>.broadcast();
  final List<AuditFilter> seen = <AuditFilter>[];

  @override
  Stream<List<AuditEntry>> watch(AuditFilter f) {
    seen.add(f);
    return ctrl.stream;
  }

  @override
  Future<List<({String id, String name})>> members() async => <({String id, String name})>[
    (id: 'm1', name: 'Dr A'),
  ];

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

AuditEntry _e(String id) => AuditEntry(id: id, action: 'role_saved', at: DateTime(2026, 11, 16));

CurrentMember _member(bool allowed) => CurrentMember(
  memberId: 'm',
  displayName: 'o',
  roleKey: RoleKey.owner,
  permissions: allowed ? <Permission>{Permission.adminViewAuditLog} : <Permission>{},
);

void main() {
  test('parse reads diff json, lists and limits', () {
    final AuditEntry e = AuditLocal.parse(<String, Object?>{
      'id': 'a1',
      'action': 'role_saved',
      'at': '2026-11-16T10:00:00Z',
      'member_name': 'Dr A',
      'diff':
          '{"added":["x"],"removed":["y"],"limits_before":{"a":1},"limits_after":{"a":2},"name":"R"}',
    });
    expect(e.added, <String>['x']);
    expect(e.removed, <String>['y']);
    expect(e.limitsAfter['a'], 2);
    expect(e.name, 'R');
    expect(e.memberName, 'Dr A');
  });

  test('parse survives a broken diff', () {
    final AuditEntry e = AuditLocal.parse(<String, Object?>{
      'id': 'a2',
      'action': 'x',
      'at': 'nope',
      'diff': '{bad',
    });
    expect(e.added, isEmpty);
    expect(e.limitsBefore, isEmpty);
  });

  test('use case refuses without the permission', () async {
    final _Local l = _Local();
    final r = await WatchAuditUsecase(local: l, member: () => _member(false))(
      params: const AuditFilter(),
    ).first;
    expect(r.isLeft(), isTrue);
    expect(l.seen, isEmpty);
  });

  test('cubit loads entries, changes filter and loads more', () async {
    final _Local l = _Local();
    final AuditCubit c = AuditCubit(
      watch: WatchAuditUsecase(local: l, member: () => _member(true)),
      members: ListAuditMembersUsecase(local: l),
    );
    await c.start();
    expect(c.state.status, AuditStatus.loading);
    l.ctrl.add(<AuditEntry>[_e('1')]);
    await Future<void>.delayed(Duration.zero);
    expect(c.state.status, AuditStatus.ready);
    expect(c.state.entries.length, 1);
    expect(c.state.members.length, 1);
    c.setGroup(AuditGroup.roles);
    expect(l.seen.last.group, AuditGroup.roles);
    c.loadMore();
    expect(l.seen.last.limit, 200);
    await c.close();
  });
}
