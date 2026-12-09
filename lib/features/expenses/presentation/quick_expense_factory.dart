import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/approvals/presentation/ask_approval.dart';
import 'package:synapse/core/files/upload_queue.dart';
import 'package:synapse/features/expenses/presentation/manager/quick_expense_cubit.dart';

/// What the receptionist's quick expense sheet needs from the route (specs/014 US1, US6).
class QuickExpenseFactory {
  const QuickExpenseFactory({
    required this.canRecord,
    required this.createCubit,
    required this.loadCurrency,
    required this.undo,
    this.openCashDay,
    this.approvals,
    this.uploads,
  });

  /// `expenses.record` (or the owner).
  final bool canRecord;
  final QuickExpenseCubit Function() createCubit;
  final Future<String> Function() loadCurrency;

  /// The toast's Undo: a reversal with the reason, while the day is open. False when it could not.
  final Future<bool> Function(QuickExpenseSaved saved, String reason) undo;

  /// Opens this PC's cash day; null when the member may not.
  final Future<void> Function(BuildContext context)? openCashDay;

  /// Turns an amount above the limit into a manager's approval (slice 007); null offers none.
  final ApprovalAsker? approvals;

  /// Keeps and sends bill photos; null hides the photo button.
  final UploadQueue? uploads;

  /// Keeps shrunk photo bytes on this PC and returns the file's path.
  Future<String> Function(Uint8List bytes, {String extension})? get keepPhoto => uploads?.keep;
}

/// The factory the route provides, or null when it does not (tests of one screen).
QuickExpenseFactory? readQuickExpenseFactory(BuildContext context) {
  try {
    return RepositoryProvider.of<QuickExpenseFactory>(context);
  } on FlutterError {
    return null;
  }
}
