import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/approvals/domain/approval_rules.dart';
import 'package:synapse/core/approvals/domain/entities/approval.dart';
import 'package:synapse/core/approvals/domain/entities/approval_policy.dart';
import 'package:synapse/core/auth/domain/entities/role_limits.dart';

Approval _a({double pct = 15, String by = 'req', String branch = 'b1'}) => Approval(
  id: 'a1',
  branchId: branch,
  kind: ApprovalKind.discount,
  entity: 'invoices',
  entityId: 'i1',
  requestedBy: by,
  reason: 'family',
  status: ApprovalStatus.pending,
  expiresOn: DateTime(2026, 11, 16),
  createdAt: DateTime(2026, 11, 16, 10),
  pct: pct,
);

void main() {
  const ApprovalPolicy policy = ApprovalPolicy();
  const Set<String> perms = <String>{'admin.approve_requests', 'billing.collect'};
  const RoleLimits limits = RoleLimits(maxDiscountPct: 20, canApproveUpToPct: 20);

  String? decide(Approval a, {String who = 'mgr', RoleLimits l = limits, Set<String> p = perms}) =>
      ApprovalRules.canDecide(approverId: who, permissions: p, limits: l, a: a, policy: policy);

  test('a valid approver can decide', () => expect(decide(_a()), isNull));
  test('self approval is refused', () => expect(decide(_a(by: 'mgr')), 'self_approval'));
  test('over the approver limit is refused', () => expect(decide(_a(pct: 25)), 'over_limit'));
  test('wrong branch is refused', () {
    expect(
      decide(
        _a(),
        l: const RoleLimits(canApproveUpToPct: 20, branches: BranchScope.only(<String>['b2'])),
      ),
      'wrong_branch',
    );
  });
  test('no permission is refused', () => expect(decide(_a(), p: <String>{}), 'no_permission'));

  test('expires at the day change hour', () {
    final Approval a = _a();
    expect(ApprovalRules.isExpired(a, DateTime(2026, 11, 17, 3, 59), 4, policy), isFalse);
    expect(ApprovalRules.isExpired(a, DateTime(2026, 11, 17, 4), 4, policy), isTrue);
  });

  test('expires after N hours', () {
    const ApprovalPolicy p = ApprovalPolicy(expiry: ExpiryMode.afterHours, expiryHours: 2);
    final Approval a = _a();
    expect(ApprovalRules.isExpired(a, DateTime(2026, 11, 16, 11, 59), 4, p), isFalse);
    expect(ApprovalRules.isExpired(a, DateTime(2026, 11, 16, 12), 4, p), isTrue);
  });

  test('working days skip Friday (Egypt) or Friday and Saturday (Gulf)', () {
    // Sun 2026-11-15 to Sun 2026-11-22: Mon..Sun after, 7 calendar days.
    final DateTime from = DateTime(2026, 11, 15);
    final DateTime to = DateTime(2026, 11, 22);
    expect(ApprovalRules.workingDatesBack(from, to, policy), 6);
    expect(
      ApprovalRules.workingDatesBack(from, to, const ApprovalPolicy(weeklyOffDays: <int>[5, 6])),
      5,
    );
    expect(
      ApprovalRules.workingDatesBack(
        from,
        to,
        const ApprovalPolicy(daysBackMode: DaysBackMode.calendar),
      ),
      7,
    );
  });
}
