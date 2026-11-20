import 'package:synapse/features/expenses/domain/expense_entities.dart';

/// When a monthly template is due (specs/014 FR-017): from its day in the month until an expense is
/// recorded from it in that month. Nothing is ever recorded by itself.
abstract class TemplateDue {
  /// The template's day in [month] (0 = the last day).
  static DateTime dueDay(ExpenseTemplate t, DateTime month) {
    final DateTime last = DateTime(month.year, month.month + 1, 0);
    final int day = t.dayOfMonth == 0 ? last.day : t.dayOfMonth.clamp(1, last.day);
    return DateTime(month.year, month.month, day);
  }

  static bool isDue(ExpenseTemplate t, {required DateTime today, required bool recordedThisMonth}) {
    if (!t.isActive || recordedThisMonth) {
      return false;
    }
    final DateTime d = dueDay(t, today);
    return !DateTime(today.year, today.month, today.day).isBefore(d);
  }

  /// How many days late it is today (0 on its day).
  static int daysLate(ExpenseTemplate t, DateTime today) {
    final DateTime d = dueDay(t, today);
    return DateTime(today.year, today.month, today.day).difference(d).inDays.clamp(0, 31);
  }

  /// The next day it will be due after [today] (for the settings list).
  static DateTime nextDue(ExpenseTemplate t, DateTime today, {required bool recordedThisMonth}) {
    final DateTime thisMonth = dueDay(t, today);
    if (!recordedThisMonth) {
      return thisMonth;
    }
    return dueDay(t, DateTime(today.year, today.month + 1));
  }

  /// The templates due on [today], most late first; [recorded] holds the ids recorded this month.
  static List<ExpenseTemplate> dueOf(
    List<ExpenseTemplate> all,
    Set<String> recorded,
    DateTime today,
  ) =>
      <ExpenseTemplate>[
        for (final ExpenseTemplate t in all)
          if (isDue(t, today: today, recordedThisMonth: recorded.contains(t.id))) t,
      ]..sort(
        (ExpenseTemplate a, ExpenseTemplate b) => daysLate(b, today).compareTo(daysLate(a, today)),
      );

  /// `yyyy-MM` of [d], the month key the recorded-templates query takes.
  static String monthKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';
}
