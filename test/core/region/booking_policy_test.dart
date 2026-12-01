import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/region/booking_policy.dart';

void main() {
  group('allowedAt', () {
    for (final PolicyKey k in PolicyKey.values) {
      for (final PolicyLevel l in PolicyLevel.values) {
        final bool expected = switch (k) {
          PolicyKey.workMode => l != PolicyLevel.department,
          PolicyKey.waitLimitMin => l == PolicyLevel.institution || l == PolicyLevel.branch,
          _ => true,
        };
        test('${k.wire} at ${l.wire} is $expected', () => expect(k.allowedAt(l), expected));
      }
    }
  });

  group('validate', () {
    void check(PolicyKey k, List<Object?> ok, List<Object?> bad) {
      for (final Object? v in ok) {
        test('${k.wire} accepts $v', () => expect(k.validate(v), isTrue));
      }
      for (final Object? v in bad) {
        test('${k.wire} rejects $v', () => expect(k.validate(v), isFalse));
      }
    }

    check(
      PolicyKey.policy,
      <Object?>['fixed_time', 'mixed', 'period', 'booking_order', 'walk_in'],
      <Object?>['x', 1, null],
    );
    check(PolicyKey.slotMinutes, <Object?>[5, 30, 480], <Object?>[0, 4, 7, 485, 481, '30', 30.5]);
    check(PolicyKey.periodMax, <Object?>[null, 1, 500], <Object?>[0, 501, '5', true]);
    check(PolicyKey.allowOver, <Object?>[true, false], <Object?>[1, 'true', null]);
    check(PolicyKey.overMax, <Object?>[1, 50], <Object?>[0, 51, '3']);
    check(PolicyKey.lateAfterMin, <Object?>[0, 240], <Object?>[-1, 241, '5']);
    check(PolicyKey.followUpDays, <Object?>[0, 365], <Object?>[-1, 366, null]);
    check(
      PolicyKey.queueRule,
      <Object?>['first_due', 'booked_when_due', 'booked_always'],
      <Object?>['other', 0],
    );
    check(PolicyKey.walkInsBetween, <Object?>[true, false], <Object?>['yes', 0]);
    check(PolicyKey.workMode, <Object?>['reception_all', 'doctor_records'], <Object?>['x', true]);
    check(PolicyKey.waitLimitMin, <Object?>[5, 180], <Object?>[4, 181, '30']);
  });

  test('the urgent visit keys validate as the server does', () {
    const String id = '0a1b2c3d-0000-4000-8000-000000000001';
    void check(PolicyKey k, List<Object?> good, List<Object?> bad) {
      for (final Object? v in good) {
        expect(k.validate(v), isTrue, reason: '${k.wire} $v');
      }
      for (final Object? v in bad) {
        expect(k.validate(v), isFalse, reason: '${k.wire} $v');
      }
    }

    check(PolicyKey.onlineUrgent, <Object?>[true, false], <Object?>[1, 'true', null]);
    check(PolicyKey.onlineUrgentItem, <Object?>[null, id], <Object?>['x', 5, id.toUpperCase()]);
    check(PolicyKey.onlineUrgentCap, <Object?>[1, 50], <Object?>[0, 51, '3', null]);
    check(
      PolicyKey.onlineUrgentHours,
      <Object?>[
        null,
        <String, String>{'from': '09:00', 'to': '17:30'},
      ],
      <Object?>[
        <String, String>{'from': '17:00', 'to': '09:00'},
        <String, String>{'from': '9:00', 'to': '17:00'},
        <String, String>{'from': '09:00'},
        'all day',
      ],
    );
    expect(
      PolicyKey.online,
      containsAll(<PolicyKey>[PolicyKey.onlineUrgent, PolicyKey.onlineUrgentHours]),
    );
  });

  test('every default is valid', () {
    for (final PolicyKey k in PolicyKey.values) {
      expect(k.validate(k.defaultValue), isTrue, reason: k.wire);
    }
  });

  test('wrap and unwrap round trip', () {
    expect(unwrap(wrap(30)), 30);
    expect(wrap(null), <String, dynamic>{'v': null});
  });
}
