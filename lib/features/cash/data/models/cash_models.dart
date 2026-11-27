import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';

/// Rows of the cash tables to entities (specs/006 data-model).
abstract class CashModels {
  static int _i(Object? v) => (v as num?)?.toInt() ?? 0;
  static bool _b(Object? v) => v == 1 || v == true || v == '1';
  static DateTime _t(Object? v) =>
      DateTime.tryParse((v as String?) ?? '') ??
      DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

  static Map<String, dynamic> _json(Object? v) {
    try {
      final Object? d = jsonDecode((v as String?) ?? '{}');
      return d is Map<String, dynamic> ? d : <String, dynamic>{};
    } on Object {
      return <String, dynamic>{};
    }
  }

  static List<MethodTotal> methodTotals(Object? v) {
    try {
      final Object? d = jsonDecode((v as String?) ?? '[]');
      if (d is List<dynamic>) {
        return <MethodTotal>[
          for (final Object? e in d)
            if (e is Map<String, dynamic>) MethodTotal.fromJson(e),
        ];
      }
    } on Object {
      // an unreadable list is shown as empty
    }
    return const <MethodTotal>[];
  }

  static CashAccount account(DbRow r) {
    final Map<String, dynamic> names = _json(r['name_i18n']);
    return CashAccount(
      id: r['id'] as String,
      kind: CashAccountKind.fromValue(r['kind']),
      nameAr: (names['ar'] as String?) ?? '',
      nameEn: (names['en'] as String?) ?? '',
      deviceId: r['device_id'] as String?,
      isActive: _b(r['is_active']),
    );
  }

  /// A day row of `CashSql.dayColumns` (with the closing's columns when it has one).
  static CashDay day(DbRow r) {
    final CashClosing? closing = r['closing_id'] == null
        ? null
        : CashClosing(
            id: r['closing_id'] as String,
            cashDayId: r['id'] as String,
            countedMinor: _i(r['counted_minor']),
            expectedMinor: _i(r['closing_expected']),
            differenceMinor: _i(r['difference_minor']),
            differenceReason: r['difference_reason'] as String?,
            methodTotals: methodTotals(r['method_totals']),
            closedBy: (r['closed_by'] as String?) ?? '',
            closedAt: _t(r['closed_at']),
            closedElsewhere: _b(r['closed_elsewhere']),
          );
    return CashDay(
      id: r['id'] as String,
      branchId: (r['branch_id'] as String?) ?? '',
      cashAccountId: (r['cash_account_id'] as String?) ?? '',
      deviceId: (r['device_id'] as String?) ?? '',
      businessDate: (r['business_date'] as String?) ?? '',
      openingMinor: _i(r['opening_minor']),
      previousClosingMinor: r['previous_closing_minor'] == null
          ? null
          : _i(r['previous_closing_minor']),
      openingDifferenceReason: r['opening_difference_reason'] as String?,
      openedBy: (r['opened_by'] as String?) ?? '',
      openedAt: _t(r['opened_at']),
      autoOpened: _b(r['auto_opened']),
      closing: closing,
    );
  }

  static CashTransfer transfer(DbRow r) => CashTransfer(
    id: r['id'] as String,
    cashDayId: r['cash_day_id'] as String,
    fromAccountId: r['from_account_id'] as String,
    toAccountId: r['to_account_id'] as String,
    amountMinor: _i(r['amount_minor']),
    note: r['note'] as String?,
    reversesTransferId: r['reverses_transfer_id'] as String?,
    reason: r['reason'] as String?,
    movedBy: (r['moved_by'] as String?) ?? '',
    movedAt: _t(r['moved_at']),
  );

  static CashDayView view(
    DbRow r, {
    List<MethodTotal> methods = const <MethodTotal>[],
    List<CashTransfer> transfers = const <CashTransfer>[],
    List<DayExpense> expenses = const <DayExpense>[],
  }) => CashDayView(
    day: day(r),
    deviceName: (r['device_name'] as String?) ?? (r['device_code'] as String?) ?? '',
    openedByName: (r['opened_by_name'] as String?) ?? '',
    cashInMinor: _i(r['cash_in']),
    cashOutMinor: _i(r['cash_out']),
    transfersMinor: _i(r['transfers']),
    expensesMinor: _i(r['expenses']),
    doctorPayoutsMinor: _i(r['doctor_payouts']),
    addedMinor: _i(r['cash_added']),
    expenses: expenses,
    methods: methods,
    transfers: transfers,
    lateCount: _i(r['late_count']),
  );

  /// One row of `CashSql.expensesOfDay`.
  static DayExpense dayExpense(DbRow r) {
    Map<String, dynamic> names = const <String, dynamic>{};
    final Object? raw = r['name_i18n'];
    if (raw is String && raw.isNotEmpty) {
      try {
        final Object? j = jsonDecode(raw);
        if (j is Map<String, dynamic>) {
          names = j;
        }
      } on FormatException {
        // shown with an empty name
      }
    }
    return DayExpense(
      id: r['id']! as String,
      amountMinor: _i(r['amount_minor']),
      categoryAr: (names['ar'] as String?) ?? '',
      categoryEn: (names['en'] as String?) ?? '',
      recordedBy: (r['display_name'] as String?) ?? '',
      at:
          DateTime.tryParse((r['created_at'] as String?) ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      paidTo: r['paid_to'] as String?,
      isReversal: r['reverses_expense_id'] != null,
    );
  }
}
