import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';

/// Why an expense draft cannot be saved yet; each value names the first missing thing (FR-027).
enum ExpenseProblem {
  noCategory,
  noAmount,
  noAccount,
  noOpenDay,
  tooLongPaidTo,
  tooLongNote,
  tooLongReference,
  tooLongTaxNo,
  badDate,
  badVat,
}

/// The rules the PC applies before saving (the server checks them again and flags what breaks
/// them, specs/014 R1). Pure: no clock, no database.
abstract class ExpenseRules {
  static const int maxPaidTo = 80;
  static const int maxNote = 300;
  static const int maxReference = 40;
  static const int maxTaxNo = 30;
  static const int maxDaysBack = 7;

  static bool isOwner(CurrentMember m) => m.roleKey == RoleKey.owner;

  static bool canRecord(CurrentMember? m) => m != null && m.can(Permission.expensesRecord);

  static bool canManage(CurrentMember? m) => m != null && m.can(Permission.expensesManage);

  /// The expense categories (review D item 21).
  /// A category name made comparable (review C item 18): أ/إ/آ→ا, ة→ه, ى→ي, no tatweel or
  /// diacritics, single spaces, lower case. Two PCs that both add «قهوة» get the same id.
  static String normalizeName(String name) => name
      .trim()
      .toLowerCase()
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll(RegExp('[\u0640\u064B-\u0652]'), '')
      .replaceAll(RegExp(r'\s+'), ' ');

  static bool canManageCategories(CurrentMember? m) =>
      m != null && m.can(Permission.expensesCategories);

  /// Pays from any account (not only this PC's drawer).
  static bool anyAccount(CurrentMember? m) =>
      m != null && (canManage(m) || m.can(Permission.cashOversee));

  /// The accounts [m] may pay from: everything for managers, else only this PC's drawer.
  static List<ExpenseAccount> accountsFor(
    CurrentMember? m,
    List<ExpenseAccount> all, {
    String? thisPcDrawerId,
  }) {
    if (anyAccount(m)) {
      return all;
    }
    return all.where((ExpenseAccount a) => a.id == thisPcDrawerId).toList();
  }

  /// An amount above the role's limit needs an approval (slice 007 flow, kind `expense`).
  static bool needsApproval(CurrentMember? m, int amountMinor) {
    if (m == null || isOwner(m)) {
      return false;
    }
    return m.limits.expenseNeedsApproval(amountMinor);
  }

  /// How far back the date may go for [m]: the role's `edit_days_back`, never more than 7 days.
  static int daysBack(CurrentMember? m) {
    if (m == null) {
      return 0;
    }
    final int? d = isOwner(m) ? null : m.limits.editDaysBack;
    return d == null ? maxDaysBack : d.clamp(0, maxDaysBack);
  }

  /// Reversal: a manager any time; the author only the same day while its cash day is open. Never a
  /// reversal, never twice (FR-012).
  static bool canReverse(
    CurrentMember? m,
    Expense e, {
    required String today,
    required bool dayOpen,
  }) {
    if (m == null || e.isReversal || e.isReversed) {
      return false;
    }
    if (canManage(m)) {
      return true;
    }
    return e.recordedBy == m.memberId && e.spentAt == today && (e.cashDayId == null || dayOpen);
  }

  /// The first thing that stops [d] from being saved, or null.
  static ExpenseProblem? problem(
    ExpenseDraft d, {
    required DateTime today,
    required int daysBack,
    required bool drawer,
    required bool dayOpen,
    bool recordVat = false,
  }) {
    if (d.categoryId == null) {
      return ExpenseProblem.noCategory;
    }
    if (d.amountMinor <= 0) {
      return ExpenseProblem.noAmount;
    }
    if (d.accountId == null) {
      return ExpenseProblem.noAccount;
    }
    if (drawer && !dayOpen) {
      return ExpenseProblem.noOpenDay;
    }
    if (d.paidTo.trim().length > maxPaidTo) {
      return ExpenseProblem.tooLongPaidTo;
    }
    if (d.note.trim().length > maxNote) {
      return ExpenseProblem.tooLongNote;
    }
    if (d.reference.trim().length > maxReference) {
      return ExpenseProblem.tooLongReference;
    }
    if (d.supplierTaxNo.trim().length > maxTaxNo) {
      return ExpenseProblem.tooLongTaxNo;
    }
    final DateTime? at = d.spentAt;
    if (at != null) {
      final DateTime day = DateTime(at.year, at.month, at.day);
      final DateTime t = DateTime(today.year, today.month, today.day);
      final int back = t.difference(day).inDays;
      if (back < 0 || back > daysBack) {
        return ExpenseProblem.badDate;
      }
    }
    final int? vat = d.vatMinor;
    if (recordVat && vat != null && (vat < 0 || vat > d.amountMinor)) {
      return ExpenseProblem.badVat;
    }
    return null;
  }

  /// The drawer's expected cash: opening + cash in + cash out (refunds, negative) − transfers −
  /// expenses (reversals are negative, so they add back). Kept here so the formula is tested.
  static int expectedCash({
    required int openingMinor,
    required int cashInMinor,
    required int cashOutMinor,
    required int transfersMinor,
    required int expensesMinor,
  }) => openingMinor + cashInMinor + cashOutMinor - transfersMinor - expensesMinor;
}
