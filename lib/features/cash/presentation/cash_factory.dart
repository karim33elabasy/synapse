import 'package:dartz/dartz.dart' show Either;
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/presentation/manager/cash_day_cubit.dart';

/// What the cash screens need from the route: who may do what, and how to build their logic.
class CashFactory {
  const CashFactory({
    required this.createCubit,
    required this.loadCurrency,
    required this.printClosing,
    required this.watchDays,
    required this.loadDay,
    this.loadAccountTotals,
    this.watchUnassigned,
    this.canManage = false,
    this.canOversee = false,
    this.canCashIn = false,
    this.cashIn,
    this.watchCashInsToConfirm,
    this.confirmCashIn,
  });

  final CashDayCubit Function() createCubit;
  final Future<String> Function() loadCurrency;

  /// Builds the closing report of a day and sends it to the print dialog. False when it could not.
  final Future<bool> Function(String dayId) printClosing;

  /// The recent cash days (every PC for the owner, this PC's otherwise).
  final Stream<List<CashDayView>> Function(bool allPcs) watchDays;
  final Future<CashDayView?> Function(String dayId) loadDay;

  /// Online: today's non-cash money per account (specs/012 R9); null hides the section.
  final Future<Either<Failure, List<AccountMoney>>> Function()? loadAccountTotals;

  /// Non-cash money of the last 30 days that went to no account (its method has no destination); null hides it.
  final Stream<({int count, int totalMinor})> Function()? watchUnassigned;

  /// `cash.manage`: open, close, transfer.
  final bool canManage;

  /// `cash.oversee`: reverse a transfer, close another PC's day.
  final bool canOversee;

  /// `cash.cash_in`: put money into this PC's drawer with a reason (review C item 20).
  final bool canCashIn;

  /// Records money put into the drawer; a failure's message key, or null.
  final Future<String?> Function(int amountMinor, String source, String reason)? cashIn;

  /// Money put into drawers that the owner has not answered (`cash.oversee`).
  final Stream<List<CashInRow>> Function()? watchCashInsToConfirm;
  final Future<void> Function(String id, {required bool ok})? confirmCashIn;
}

/// The factory the route provides, or null when it does not (tests of one screen).
CashFactory? readCashFactory(BuildContext context) {
  try {
    return RepositoryProvider.of<CashFactory>(context);
  } on FlutterError {
    return null;
  }
}
