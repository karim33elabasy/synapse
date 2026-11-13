import 'package:synapse/core/db/app_database.dart';

/// Work other features do inside the arrival transaction of the queue, so it is saved together with
/// the ticket or not at all (specs/005 research R11: the invoice made at check-in). The queue only
/// knows this port; the billing data source implements it.
abstract class ArrivalHooks {
  /// A booked patient arrived: [appointmentId] is now `arrived`.
  Future<void> arrived(DbTransaction tx, String appointmentId);

  /// The arrival was undone (a mistake): the appointment is `booked` again.
  Future<void> undone(DbTransaction tx, String appointmentId);
}
