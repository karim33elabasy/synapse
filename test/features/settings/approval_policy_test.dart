import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/approvals/domain/entities/approval_policy.dart';

void main() {
  test('null and unknown values fall back to the defaults', () {
    final ApprovalPolicy d = ApprovalPolicy.fromJson(null);
    expect(d.expiry, ExpiryMode.dayChange);
    expect(d.mode, ApprovalMode.both);
    expect(d.weeklyOffDays, <int>[5]);
    final ApprovalPolicy u = ApprovalPolicy.fromJson(<String, dynamic>{
      'mode': 'nonsense',
      'weekly_off_days': <Object>[0, 5, 9, 'x'],
      'expiry_hours': -3,
    });
    expect(u.mode, ApprovalMode.both);
    expect(u.weeklyOffDays, <int>[5]);
    expect(u.expiryHours, isNull);
  });

  test('a Gulf policy survives toJson then fromJson', () {
    const ApprovalPolicy gulf = ApprovalPolicy(
      expiry: ExpiryMode.afterHours,
      expiryHours: 6,
      mode: ApprovalMode.pinOnly,
      auditVisibility: AuditVisibility.ownerOnly,
      daysBackMode: DaysBackMode.calendar,
      weeklyOffDays: <int>[5, 6],
      discountLimitMode: DiscountLimitMode.both,
    );
    final ApprovalPolicy back = ApprovalPolicy.fromJson(gulf.toJson());
    expect(back.toJson(), gulf.toJson());
    expect(back.weeklyOffDays, <int>[5, 6]);
    expect(back.discountLimitMode, DiscountLimitMode.both);
    expect(back.expiryHours, 6);
  });

  test('copyWith changes only what it is given', () {
    final ApprovalPolicy p = const ApprovalPolicy().copyWith(mode: ApprovalMode.remoteOnly);
    expect(p.mode, ApprovalMode.remoteOnly);
    expect(p.weeklyOffDays, <int>[5]);
  });
}
