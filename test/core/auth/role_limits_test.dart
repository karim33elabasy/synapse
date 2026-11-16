import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/role_limits.dart';

void main() {
  test('missing keys read as the strictest value', () {
    final RoleLimits l = RoleLimits.fromJson(const <String, dynamic>{});
    expect(l.maxDiscountPct, 0);
    expect(l.editDaysBack, 0);
    expect(l.branches.isAll, isTrue);
    expect(l.canApproveUpToPct, 0);
    expect(RoleLimits.fromJson(null).validate(), isNull);
  });

  test('a null edit_days_back means no limit', () {
    expect(
      RoleLimits.fromJson(const <String, dynamic>{'edit_days_back': null}).editDaysBack,
      isNull,
    );
  });

  test('each invalid case names its reason', () {
    expect(const RoleLimits(maxDiscountPct: 101).validate(), 'max_discount_pct');
    expect(const RoleLimits(maxDiscountPct: -1).validate(), 'max_discount_pct');
    expect(const RoleLimits(editDaysBack: 366).validate(), 'edit_days_back');
    expect(const RoleLimits(branches: BranchScope.only(<String>[])).validate(), 'branch_ids');
    expect(
      const RoleLimits(maxDiscountPct: 10, canApproveUpToPct: 11).validate(),
      'can_approve_up_to_pct',
    );
  });

  test('round trip keeps every value', () {
    const RoleLimits l = RoleLimits(
      maxDiscountPct: 20,
      editDaysBack: 7,
      branches: BranchScope.only(<String>['a', 'b']),
      canApproveUpToPct: 15,
    );
    expect(RoleLimits.fromJson(l.toJson()).toJson(), l.toJson());
    expect(RoleLimits.fromJson(l.toJson()).branches, l.branches);
    expect(l.branches.covers('a'), isTrue);
    expect(l.branches.covers('z'), isFalse);
  });
}
