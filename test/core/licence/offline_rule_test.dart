import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/licence/domain/offline_rule.dart';

void main() {
  final DateTime d15 = DateTime.utc(2026, 11, 15);
  final DateTime d16 = DateTime.utc(2026, 11, 16);

  test('warn from day 10 to 14 only', () {
    expect(OfflineRule.warn(9), isFalse);
    expect(OfflineRule.warn(10), isTrue);
    expect(OfflineRule.warn(14), isTrue);
    expect(OfflineRule.warn(15), isFalse);
  });

  test('day 14 is still writable', () {
    expect(OfflineRule.readOnly(14, d15, d16), isFalse);
  });

  test('crossing 14 mid-day locks only from the next clinic day', () {
    expect(OfflineRule.readOnly(15, d15, d15), isFalse);
    expect(OfflineRule.readOnly(15, d15, d16), isTrue);
  });

  test('no first-over day recorded yet means not read-only', () {
    expect(OfflineRule.readOnly(30, null, d16), isFalse);
  });

  test('days left to connect', () {
    expect(OfflineRule.daysLeft(10), 4);
    expect(OfflineRule.daysLeft(20), 0);
  });
}
