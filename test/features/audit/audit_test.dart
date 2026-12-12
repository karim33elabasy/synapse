import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/strings/audit_strings.dart';
import 'package:synapse/features/audit/data/audit_local.dart';
import 'package:synapse/features/audit/domain/audit_entry.dart';
import 'package:synapse/features/audit/domain/usecases/audit_usecases.dart';
import 'package:synapse/features/audit/presentation/audit_screen.dart';
import 'package:synapse/features/audit/presentation/cubit/audit_cubit.dart';

import '../../helpers/pump_app.dart';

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
  testWidgets('Security is a filter group and its actions have plain words (F42)', (
    WidgetTester tester,
  ) async {
    await pumpTranslatedComponent(tester, const SizedBox());
    expect(AuditActions.of(AuditGroup.security), contains('security_pin_wrong'));
    for (final String a in AuditActions.of(AuditGroup.security)!) {
      expect(AuditStrings.actionLabelKey(a), isNotNull, reason: a);
    }
    final String text = auditActionText(
      AuditEntry(id: 'x', action: 'security_pin_wrong', at: DateTime(2026, 12, 10)),
    );
    expect(text, 'Wrong PIN entered');
  });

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

  test('parse is total: object status, nulls, arrays and numbers never throw', () {
    final List<Map<String, Object?>> odd = <Map<String, Object?>>[
      <String, Object?>{
        'id': 'o1',
        'action': 'appointment_cancelled',
        'at': '2026-11-27T10:00:00Z',
        'diff': '{"status":{"from":"booked","to":"cancelled"}}',
      },
      <String, Object?>{'id': 'o2', 'action': 'x', 'at': null, 'diff': null, 'reason': null},
      <String, Object?>{'id': 'o3', 'action': 'x', 'at': '2026-11-27T10:00:00Z', 'diff': '[1,2]'},
      <String, Object?>{
        'id': 'o4',
        'action': 'x',
        'at': '2026-11-27T10:00:00Z',
        'diff': <String, Object?>{
          'name': <String, Object?>{'new': 5},
          'code': <Object?>['a'],
          'decision': 3,
          'added': 'not a list',
          'limits_after': 'nope',
        },
      },
      <String, Object?>{'id': 7, 'action': 12, 'at': 5, 'diff': 'null', 'member_name': 1},
      <String, Object?>{},
    ];
    for (final Map<String, Object?> r in odd) {
      expect(() => AuditLocal.parse(r), returnsNormally, reason: '$r');
    }
    final AuditEntry first = AuditLocal.parse(odd.first);
    expect(first.decision, isNull);
    expect(first.hasDetails, isTrue);
    expect(first.rawDiff, contains('cancelled')); // Unknown shape: shown as raw JSON.
    expect(AuditLocal.parse(odd[1]).hasDetails, isFalse);
    expect(AuditLocal.parse(odd[2]).rawDiff, '[1,2]');
    expect(AuditLocal.parse(odd[3]).decision, '3');
  });

  test('range presets are whole local days and the last day is included', () {
    final DateTime now = DateTime(2026, 12, 10, 15, 30);
    final AuditRange week = AuditRange.of(AuditRangePreset.days7, now);
    expect(week.from, DateTime(2026, 12, 4));
    expect(week.to, DateTime(2026, 12, 11));
    expect(week.lastDay, DateTime(2026, 12, 10));
    expect(AuditRange.of(AuditRangePreset.thisMonth, now).from, DateTime(2026, 12));
    expect(AuditLocal.dayText(week.from), '2026-12-04');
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
      now: () => DateTime(2026, 12, 10, 9),
    );
    await c.start();
    expect(c.state.status, AuditStatus.loading);
    // Opens on the last 7 days, not on everything.
    expect(l.seen.first.from, DateTime(2026, 12, 4));
    expect(l.seen.first.to, DateTime(2026, 12, 11));
    expect(c.state.preset, AuditRangePreset.days7);
    l.ctrl.add(<AuditEntry>[_e('1')]);
    await Future<void>.delayed(Duration.zero);
    expect(c.state.status, AuditStatus.ready);
    expect(c.state.entries.length, 1);
    expect(c.state.members.length, 1);
    c.setGroup(AuditGroup.roles);
    expect(l.seen.last.group, AuditGroup.roles);
    c.loadMore();
    expect(l.seen.last.limit, 200);
    c.setPreset(AuditRangePreset.today);
    expect(l.seen.last.from, DateTime(2026, 12, 10));
    expect(l.seen.last.limit, 100);
    c.setRange(DateTime(2026, 11), DateTime(2026, 12));
    expect(c.state.preset, AuditRangePreset.custom);
    await c.close();
  });
}
