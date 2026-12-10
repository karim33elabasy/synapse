import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/rules/review_rules.dart';

ReviewFlagEntity _flag({
  String status = 'open',
  String? by,
  String? decidedBy,
  required DateTime at,
}) => ReviewFlagEntity(
  id: 'f1',
  entity: 'payments',
  entityId: 'p1',
  rule: ReviewRule.cashDifference,
  details: <String, dynamic>{'member_id': ?by},
  status: status,
  createdAt: at,
  decidedBy: decidedBy,
);

void main() {
  final DateTime now = DateTime.utc(2026, 12, 10, 12);

  test('an entry open for three days or more is aged', () {
    expect(_flag(at: now.subtract(const Duration(days: 4))).ageDays(now), 4);
    expect(
      _flag(at: now.subtract(const Duration(days: 2))).ageDays(now) >= ReviewRules.agedAfterDays,
      isFalse,
    );
    expect(
      _flag(at: now.subtract(const Duration(days: 3))).ageDays(now) >= ReviewRules.agedAfterDays,
      isTrue,
    );
  });

  test('the log says when the person who made the entry also decided it', () {
    expect(
      _flag(at: now, status: 'accepted', by: 'm1', decidedBy: 'm1').decidedBySamePerson,
      isTrue,
    );
    expect(
      _flag(at: now, status: 'accepted', by: 'm1', decidedBy: 'm2').decidedBySamePerson,
      isFalse,
    );
    expect(
      _flag(at: now, by: 'm1').decidedBySamePerson,
      isFalse,
      reason: 'still open',
    );
  });
}
