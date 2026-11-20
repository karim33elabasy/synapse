/// Which branches a role works in: every branch (now and later) or a fixed, non-empty list.
class BranchScope {
  const BranchScope.all() : ids = null;

  const BranchScope.only(List<String> this.ids);

  /// Null means all branches.
  final List<String>? ids;

  bool get isAll => ids == null;

  bool covers(String branchId) => isAll || ids!.contains(branchId);

  Object toJson() => isAll ? 'all' : ids!;

  @override
  bool operator ==(Object other) =>
      other is BranchScope && isAll == other.isAll && (isAll || _sameList(ids!, other.ids!));

  @override
  int get hashCode => isAll ? 0 : Object.hashAll(ids!);

  static bool _sameList(List<String> a, List<String> b) {
    if (a.length != b.length) {
      return false;
    }
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }
}

/// The limits stored in `roles.limits` (specs/007 data-model §3). Missing keys read as the strictest value.
class RoleLimits {
  const RoleLimits({
    this.maxDiscountPct = 0,
    this.editDaysBack = 0,
    this.branches = const BranchScope.all(),
    this.canApproveUpToPct = 0,
    this.maxDiscountMinor,
    this.maxExpenseMinor,
    this.maxDoctorPayoutMinor,
  });

  final int maxDiscountPct;

  /// Null means no limit (Owner).
  final int? editDaysBack;
  final BranchScope branches;
  final int canApproveUpToPct;

  /// Used only when the clinic limits discounts by amount.
  final int? maxDiscountMinor;

  /// The most one expense may be without an approval (specs/014); null or 0 means no limit.
  final int? maxExpenseMinor;

  /// The most one doctor payout may be (specs/015); null or 0 means no limit. Above it the server
  /// keeps the payout and flags it `over_payout_limit`.
  final int? maxDoctorPayoutMinor;

  /// Whether a payout of [amountMinor] is above this role's limit.
  bool payoutOverLimit(int amountMinor) {
    final int? max = maxDoctorPayoutMinor;
    return max != null && max > 0 && amountMinor > max;
  }

  /// Whether [amountMinor] needs an approval for this role.
  bool expenseNeedsApproval(int amountMinor) {
    final int? max = maxExpenseMinor;
    return max != null && max > 0 && amountMinor > max;
  }

  factory RoleLimits.fromJson(Map<String, dynamic>? json) {
    final Map<String, dynamic> j = json ?? const <String, dynamic>{};
    final Object? days = j['edit_days_back'];
    final Object? branches = j['branch_ids'];
    return RoleLimits(
      maxDiscountPct: _int(j['max_discount_pct']) ?? 0,
      editDaysBack: j.containsKey('edit_days_back') && days == null ? null : (_int(days) ?? 0),
      branches: branches is List
          ? BranchScope.only(branches.whereType<String>().toList())
          : const BranchScope.all(),
      canApproveUpToPct: _int(j['can_approve_up_to_pct']) ?? 0,
      maxDiscountMinor: _int(j['max_discount_minor']),
      maxExpenseMinor: _int(j['max_expense_minor']),
      maxDoctorPayoutMinor: _int(j['max_doctor_payout_minor']),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'max_discount_pct': maxDiscountPct,
    'edit_days_back': editDaysBack,
    'branch_ids': branches.toJson(),
    'can_approve_up_to_pct': canApproveUpToPct,
    if (maxDiscountMinor != null) 'max_discount_minor': maxDiscountMinor,
    if (maxExpenseMinor != null) 'max_expense_minor': maxExpenseMinor,
    if (maxDoctorPayoutMinor != null) 'max_doctor_payout_minor': maxDoctorPayoutMinor,
  };

  /// A reason key, or null when the limits can be saved.
  String? validate() {
    if (maxDiscountPct < 0 || maxDiscountPct > 100) {
      return 'max_discount_pct';
    }
    final int? d = editDaysBack;
    if (d != null && (d < 0 || d > 365)) {
      return 'edit_days_back';
    }
    if (!branches.isAll && branches.ids!.isEmpty) {
      return 'branch_ids';
    }
    if (canApproveUpToPct < 0 || canApproveUpToPct > maxDiscountPct) {
      return 'can_approve_up_to_pct';
    }
    if ((maxExpenseMinor ?? 0) < 0) {
      return 'max_expense_minor';
    }
    if ((maxDoctorPayoutMinor ?? 0) < 0) {
      return 'max_doctor_payout_minor';
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is RoleLimits &&
      maxDiscountPct == other.maxDiscountPct &&
      editDaysBack == other.editDaysBack &&
      branches == other.branches &&
      canApproveUpToPct == other.canApproveUpToPct &&
      maxDiscountMinor == other.maxDiscountMinor &&
      maxExpenseMinor == other.maxExpenseMinor &&
      maxDoctorPayoutMinor == other.maxDoctorPayoutMinor;

  @override
  int get hashCode => Object.hash(
    maxDiscountPct,
    editDaysBack,
    branches,
    canApproveUpToPct,
    maxDiscountMinor,
    maxExpenseMinor,
    maxDoctorPayoutMinor,
  );

  static int? _int(Object? v) => v is num ? v.toInt() : null;
}
