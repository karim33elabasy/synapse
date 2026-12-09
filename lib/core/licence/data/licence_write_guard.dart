import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/domain/entities/licence_view.dart';

/// Refuses local writes while the licence is read-only (slice 008, FR-020), and sensitive ones while the
/// PC's clock is wrong (review D item 23).
///
/// It holds the latest [LicenceView]; `LicenceCubit` feeds it. Before the first view arrives the
/// guard is open, because a clinic with no licence information works as Active.
/// Events, the upload path and local bookkeeping are not guarded: they are not user saves.
class LicenceWriteGuard {
  /// Tables a read-only clinic may still write.
  static const Set<String> exempt = <String>{
    Tables.events,
    Tables.auditLog,
    Tables.localCounters,
    Tables.deviceSettings,
    Tables.memberSessions,
    Tables.deviceRegistration,
    Tables.syncIssues,
    Tables.guidedSteps,
  };

  /// What a PC with a wrong clock may not save (review D item 23): money, the cash day, expenses and
  /// doctor payouts, approvals, and the queue (check-in, calls, check-out). Booking and patients go on.
  static const Set<String> clockSensitive = <String>{
    Tables.invoices,
    Tables.invoiceLines,
    Tables.invoiceVoids,
    Tables.payments,
    Tables.cashDays,
    Tables.cashDayClosings,
    Tables.cashTransfers,
    Tables.expenses,
    Tables.vendorBills,
    Tables.doctorMoney,
    Tables.cashIns,
    Tables.approvals,
    Tables.queueTickets,
    Tables.queueMoves,
  };

  LicenceView _view = const LicenceView.open();

  /// Set by `ClockHealth` while this PC's date and time are wrong.
  bool clockWrong = false;

  LicenceView get view => _view;

  // ignore: use_setters_to_change_properties
  void update(LicenceView view) => _view = view;

  /// Throws [LicenceReadOnlyException] when a save is not allowed.
  /// The history trail ([Tables.events], [Tables.auditLog]) and the tables that never leave
  /// this PC are always allowed: the server accepts the first two in every state, and the rest
  /// are bookkeeping (sync issues, counters, sessions), not clinic saves.
  void check(String table) {
    if (!_view.canWrite && !exempt.contains(table)) {
      throw const LicenceReadOnlyException();
    }
    if (clockWrong && clockSensitive.contains(table)) {
      throw const ClockWrongException();
    }
  }
}
