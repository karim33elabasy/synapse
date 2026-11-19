import 'package:equatable/equatable.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';

/// One money row the month page counts (a payment, a refund or an expense), already reduced to what
/// the sums need. Built by the datasource from synced rows.
class MonthMoneyRow extends Equatable {
  const MonthMoneyRow({
    required this.day,
    required this.branchId,
    required this.amountMinor,
    this.categoryId,
    this.vatMinor = 0,
    this.refund = false,
  });

  /// The clinic day, `yyyy-MM-dd`.
  final String day;
  final String branchId;

  /// Payments positive; a refund's amount as stored (negative); an expense's amount (negative
  /// for a reversal).
  final int amountMinor;

  /// Set for expenses only.
  final String? categoryId;
  final int vatMinor;
  final bool refund;

  bool get isExpense => categoryId != null;

  @override
  List<Object?> get props => <Object?>[day, branchId, amountMinor, categoryId, vatMinor, refund];
}

/// Builds the month page's figures (specs/014 FR-022, FR-024): worked out from rows, never stored.
abstract class MonthSummaryBuilder {
  static MonthSummary build({
    required DateTime month,
    required List<MonthMoneyRow> rows,
    String? branchId,
    bool withPrevious = true,
  }) {
    MonthSummary of(DateTime m) {
      final String prefix = '${m.year.toString().padLeft(4, '0')}-${m.month.toString().padLeft(2, '0')}';
      int payments = 0;
      int refunds = 0;
      int vat = 0;
      final Map<String, int> byCategory = <String, int>{};
      for (final MonthMoneyRow r in rows) {
        if (!r.day.startsWith(prefix) || (branchId != null && r.branchId != branchId)) {
          continue;
        }
        if (r.isExpense) {
          byCategory[r.categoryId!] = (byCategory[r.categoryId!] ?? 0) + r.amountMinor;
          vat += r.amountMinor < 0 ? -r.vatMinor : r.vatMinor;
        } else if (r.refund) {
          refunds += r.amountMinor.abs();
        } else {
          payments += r.amountMinor;
        }
      }
      byCategory.removeWhere((String _, int v) => v == 0);
      return MonthSummary(
        month: DateTime(m.year, m.month),
        paymentsMinor: payments,
        refundsMinor: refunds,
        byCategory: byCategory,
        vatMinor: vat,
      );
    }

    final MonthSummary current = of(month);
    if (!withPrevious) {
      return current;
    }
    final MonthSummary prev = of(DateTime(month.year, month.month - 1));
    return MonthSummary(
      month: current.month,
      paymentsMinor: current.paymentsMinor,
      refundsMinor: current.refundsMinor,
      byCategory: current.byCategory,
      vatMinor: current.vatMinor,
      previous: prev,
    );
  }
}
