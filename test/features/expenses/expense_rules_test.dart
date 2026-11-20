import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/domain/entities/role_limits.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/domain/rules/expense_rules.dart';
import 'package:synapse/features/expenses/domain/rules/template_due.dart';

/// The rules the PC applies before an expense is saved (specs/014 T010).
void main() {
  const CurrentMember nour = CurrentMember(
    memberId: 'nour',
    displayName: 'Nour',
    roleKey: RoleKey.receptionist,
    permissions: <Permission>{Permission.expensesRecord, Permission.cashManage},
    limits: RoleLimits(maxExpenseMinor: 50000),
  );
  const CurrentMember hala = CurrentMember(
    memberId: 'hala',
    displayName: 'Hala',
    roleKey: RoleKey.receptionist,
    permissions: <Permission>{
      Permission.expensesRecord,
      Permission.expensesManage,
      Permission.cashOversee,
    },
    limits: RoleLimits(editDaysBack: 30),
  );
  const List<ExpenseAccount> accounts = <ExpenseAccount>[
    ExpenseAccount(id: 'drawer1', kind: 'drawer', name: 'PC A', deviceId: 'pcA'),
    ExpenseAccount(id: 'bank', kind: 'bank', name: 'Bank'),
    ExpenseAccount(id: 'owner', kind: 'owner', name: 'Owner'),
  ];

  test('the limit: reception asks for approval above it, managers and owners never', () {
    expect(ExpenseRules.needsApproval(nour, 50000), isFalse);
    expect(ExpenseRules.needsApproval(nour, 50001), isTrue);
    expect(ExpenseRules.needsApproval(hala, 10000000), isFalse);
  });

  test('reception pays only from its own drawer; managers from any account', () {
    expect(
      ExpenseRules.accountsFor(
        nour,
        accounts,
        thisPcDrawerId: 'drawer1',
      ).map((ExpenseAccount a) => a.id),
      <String>['drawer1'],
    );
    expect(ExpenseRules.accountsFor(hala, accounts, thisPcDrawerId: 'drawer1'), hasLength(3));
  });

  test('reversal: the author the same day with the day open; a manager any time; never twice', () {
    final Expense e = Expense(
      id: 'e1',
      branchId: 'b',
      categoryId: 'c',
      amountMinor: 15000,
      accountId: 'drawer1',
      cashDayId: 'd1',
      spentAt: '2026-11-20',
      recordedBy: 'nour',
      createdAt: DateTime(2026, 11, 20),
    );
    expect(ExpenseRules.canReverse(nour, e, today: '2026-11-20', dayOpen: true), isTrue);
    expect(ExpenseRules.canReverse(nour, e, today: '2026-11-20', dayOpen: false), isFalse);
    expect(ExpenseRules.canReverse(nour, e, today: '2026-11-21', dayOpen: true), isFalse);
    expect(ExpenseRules.canReverse(hala, e, today: '2026-12-01', dayOpen: false), isTrue);
    final Expense reversed = Expense(
      id: 'e1',
      branchId: 'b',
      categoryId: 'c',
      amountMinor: 15000,
      accountId: 'bank',
      spentAt: '2026-11-20',
      recordedBy: 'hala',
      createdAt: DateTime(2026, 11, 20),
      reversedBy: 'e2',
    );
    expect(ExpenseRules.canReverse(hala, reversed, today: '2026-11-20', dayOpen: true), isFalse);
  });

  test('the first missing thing is named', () {
    final DateTime today = DateTime(2026, 11, 20);
    ExpenseProblem? p(ExpenseDraft d, {bool drawer = true, bool dayOpen = true, int back = 0}) =>
        ExpenseRules.problem(
          d,
          today: today,
          daysBack: back,
          drawer: drawer,
          dayOpen: dayOpen,
          recordVat: true,
        );
    const ExpenseDraft empty = ExpenseDraft();
    expect(p(empty), ExpenseProblem.noCategory);
    expect(p(empty.copyWith(categoryId: 'c')), ExpenseProblem.noAmount);
    expect(p(empty.copyWith(categoryId: 'c', amountMinor: 100)), ExpenseProblem.noAccount);
    final ExpenseDraft ok = empty.copyWith(categoryId: 'c', amountMinor: 100, accountId: 'drawer1');
    expect(p(ok), isNull);
    expect(p(ok, dayOpen: false), ExpenseProblem.noOpenDay);
    expect(p(ok.copyWith(paidTo: 'x' * 81)), ExpenseProblem.tooLongPaidTo);
    expect(p(ok.copyWith(spentAt: DateTime(2026, 11, 18))), ExpenseProblem.badDate);
    expect(p(ok.copyWith(spentAt: DateTime(2026, 11, 18)), back: 7), isNull);
    expect(p(ok.copyWith(vatMinor: 101)), ExpenseProblem.badVat);
  });

  test('expected cash takes expenses off and reversals back', () {
    expect(
      ExpenseRules.expectedCash(
        openingMinor: 100000,
        cashInMinor: 60000,
        cashOutMinor: 0,
        transfersMinor: 0,
        expensesMinor: 15000,
      ),
      145000,
    );
    expect(
      ExpenseRules.expectedCash(
        openingMinor: 100000,
        cashInMinor: 60000,
        cashOutMinor: -5000,
        transfersMinor: 20000,
        expensesMinor: 15000 - 15000,
      ),
      135000,
    );
  });

  test('template due days: day 1, the last day, paused, already recorded', () {
    const ExpenseTemplate rent = ExpenseTemplate(
      id: 't',
      branchId: 'b',
      categoryId: 'c',
      amountMinor: 2000000,
      accountId: 'bank',
      dayOfMonth: 1,
    );
    expect(TemplateDue.isDue(rent, today: DateTime(2026, 11, 1), recordedThisMonth: false), isTrue);
    expect(TemplateDue.daysLate(rent, DateTime(2026, 11, 4)), 3);
    expect(TemplateDue.isDue(rent, today: DateTime(2026, 11, 4), recordedThisMonth: true), isFalse);
    expect(
      TemplateDue.isDue(
        rent.copyWith(isActive: false),
        today: DateTime(2026, 11, 4),
        recordedThisMonth: false,
      ),
      isFalse,
    );
    final ExpenseTemplate last = rent.copyWith(dayOfMonth: 0);
    expect(TemplateDue.dueDay(last, DateTime(2027, 2, 10)), DateTime(2027, 2, 28));
    expect(
      TemplateDue.isDue(last, today: DateTime(2027, 2, 27), recordedThisMonth: false),
      isFalse,
    );
    expect(
      TemplateDue.nextDue(rent, DateTime(2026, 11, 4), recordedThisMonth: true),
      DateTime(2026, 12, 1),
    );
  });
}
