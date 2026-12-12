import 'package:synapse/core/db/app_database.dart';

/// What billing needs to know about the cash day (slice 006): the id of the day this PC has open, so a
/// payment can carry it. Implemented by the cash feature; billing never imports cash.
abstract class OpenCashDay {
  /// The open day's id on this PC, inside the caller's transaction. When the clinic does not require an
  /// open day, a day is opened automatically (opening 0, flagged). Null when there is none.
  Future<String?> openDayId(DbTransaction tx);

  /// What the drawer of this PC's open day should hold now (expected cash); null when no day is open. Never opens one.
  Future<int?> expectedMinor(DbTransaction tx);

  /// True when cash may not be taken without an open day (the clinic's setting).
  Future<bool> requireOpenDay(DbTransaction tx);
}
