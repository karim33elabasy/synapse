import 'package:synapse/core/approvals/domain/entities/approval.dart';
import 'package:synapse/core/approvals/domain/entities/approval_policy.dart';
import 'package:synapse/core/auth/domain/entities/role_limits.dart';

/// Pure approval rules (specs/007 research R5, R8). They mirror the checks the server repeats.
abstract final class ApprovalRules {
  /// Why [approverId] cannot decide [a], as a stable reason key, or null when they can.
  static String? canDecide({
    required String approverId,
    required Set<String> permissions,
    required RoleLimits limits,
    required Approval a,
    required ApprovalPolicy policy,
    int? approverLimitMinor, // null = no amount cap, as on the server
  }) {
    if (!permissions.contains('admin.approve_requests')) {
      return 'no_permission';
    }
    if (approverId == a.requestedBy) {
      return 'self_approval';
    }
    if (!limits.branches.covers(a.branchId)) {
      return 'wrong_branch';
    }
    if (a.kind == ApprovalKind.discount) {
      final DiscountLimitMode m = policy.discountLimitMode;
      if (m != DiscountLimitMode.amount && (a.pct ?? 0) > limits.canApproveUpToPct) {
        return 'over_limit';
      }
      if (m != DiscountLimitMode.percent &&
          approverLimitMinor != null &&
          (a.amountMinor ?? 0) > approverLimitMinor) {
        return 'over_limit';
      }
    }
    return null;
  }

  /// Whether a pending request has run out. [now] and [dayChangeHour] are clinic-local.
  static bool isExpired(Approval a, DateTime now, int dayChangeHour, ApprovalPolicy policy) {
    if (!a.isPending) {
      return false;
    }
    if (policy.expiry == ExpiryMode.afterHours && policy.expiryHours != null) {
      return !now.isBefore(a.createdAt.add(Duration(hours: policy.expiryHours!)));
    }
    final DateTime d = a.expiresOn;
    final DateTime next = DateTime(d.year, d.month, d.day + 1, dayChangeHour);
    return !now.isBefore(next);
  }

  /// Days counted back from [from] to [to] (the server's `working_dates_between`): the dates after
  /// [from] up to and including [to], skipping weekly off days in working mode.
  static int workingDatesBack(DateTime from, DateTime to, ApprovalPolicy policy) {
    final DateTime a = DateTime.utc(from.year, from.month, from.day);
    final DateTime b = DateTime.utc(to.year, to.month, to.day);
    final int span = b.difference(a).inDays;
    if (span <= 0) {
      return 0;
    }
    if (policy.daysBackMode == DaysBackMode.calendar) {
      return span;
    }
    int n = 0;
    for (int i = 1; i <= span; i++) {
      if (!policy.weeklyOffDays.contains(a.add(Duration(days: i)).weekday)) {
        n++;
      }
    }
    return n;
  }
}
