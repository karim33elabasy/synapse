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
