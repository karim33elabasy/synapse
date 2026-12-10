import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/desk/domain/do_now.dart';
import 'package:synapse/features/desk/presentation/manager/desk_cubit.dart';

/// QA fix B (F31): "To review" entries nag the people who can decide them, and get urgent after three days.
void main() {
  final DateTime now = DateTime.utc(2026, 12, 10, 12);
  const CurrentMember decider = CurrentMember(
    memberId: 'm1',
    displayName: 'Accountant',
    roleKey: RoleKey.accountant,
    permissions: <Permission>{Permission.billingReview},
  );
  const CurrentMember cashier = CurrentMember(
    memberId: 'm2',
    displayName: 'Cashier',
    roleKey: RoleKey.cashier,
    permissions: <Permission>{Permission.cashManage},
  );

  test('a member who decides gets one line with the count', () {
    final DeskSnapshot s = DeskSnapshot(
      now: now,
      clinicMinute: 600,
      reviewOpen: 4,
      reviewOldest: now.subtract(const Duration(days: 1)),
    );
    final List<DoNowItem> items = DeskCubit.reviewItems(s, decider, now);
    expect(items, hasLength(1));
    expect(items.first.kind, DoNowKind.reviewWaiting);
    expect(items.first.count, 4);
    expect(items.first.urgent, isFalse);
  });

  test('the oldest entry waiting three days or more makes it urgent', () {
    final DeskSnapshot s = DeskSnapshot(
      now: now,
      clinicMinute: 600,
      reviewOpen: 2,
      reviewOldest: now.subtract(const Duration(days: 5)),
    );
    expect(DeskCubit.reviewItems(s, decider, now).single.urgent, isTrue);
  });

  test('nobody else is nagged, and nothing open means no line', () {
    final DeskSnapshot s = DeskSnapshot(now: now, clinicMinute: 600, reviewOpen: 3);
    expect(DeskCubit.reviewItems(s, cashier, now), isEmpty);
    expect(DeskCubit.reviewItems(s, null, now), isEmpty);
    expect(DeskCubit.reviewItems(DeskSnapshot(now: now, clinicMinute: 600), decider, now), isEmpty);
  });
}
