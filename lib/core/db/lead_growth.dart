import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/cols/growth_cols.dart';
import 'package:synapse/core/db/tables.dart';

/// A lead who books or arrives is a patient (specs/016 US2, T033). Called inside the booking and
/// arrival transactions, so the screens follow at once, offline too. The server's insert trigger on
/// appointments and queue tickets (`_grow_lead_to_patient`) does the same when the change arrives;
/// the connector therefore does not send these two local writes. Lives in core, like the queue's
/// step log, because booking and the queue both call it.
abstract final class LeadGrowth {
  /// An appointment was booked for [contactId] at [now].
  static Future<void> booked(DbTransaction tx, String contactId, DateTime now) =>
      _grow(tx, contactId, now, stage: 'booked');

  /// [contactId] arrived (a queue ticket was made) at [now].
  static Future<void> arrived(DbTransaction tx, String contactId, DateTime now) =>
      _grow(tx, contactId, now, stage: 'attended');

  static Future<void> _grow(
    DbTransaction tx,
    String contactId,
    DateTime now, {
    required String stage,
  }) async {
    final DbRow? c = await tx.getOptional(
      'SELECT ${ContactsCols.lifecycle} AS l FROM ${Tables.contacts} WHERE ${CommonCols.id} = ?',
      <Object?>[contactId],
    );
    if (c?['l'] == 'lead') {
      await tx.update(Tables.contacts, contactId, <String, Object?>{
        ContactsCols.lifecycle: 'active',
      });
    }
    // The open journeys still at "lead" move on, as on the server.
    final List<DbRow> open = await tx.getAll(
      'SELECT ${CommonCols.id} FROM ${Tables.opportunities} '
      "WHERE ${OpportunitiesCols.contactId} = ? AND ${OpportunitiesCols.stage} = 'lead' "
      'AND ${CommonCols.deletedAt} IS NULL',
      <Object?>[contactId],
    );
    if (open.isEmpty) {
      return;
    }
    final String at = now.toUtc().toIso8601String();
    for (final DbRow o in open) {
      await tx.update(Tables.opportunities, o[CommonCols.id]! as String, <String, Object?>{
        OpportunitiesCols.stage: stage,
        OpportunitiesCols.stageAt: at,
      });
    }
  }
}
