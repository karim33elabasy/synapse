import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/tables.dart';

/// `contacts.ads_share` on this PC (specs/023 US1). A row that has not synced the column yet reads as on (the
/// server's default). Throws; the repository maps errors.
class LocalAdsShareDatasource {
  const LocalAdsShareDatasource({required this.db});

  final AppDatabase db;

  static const String _row =
      'SELECT ${ContactsCols.adsShare} FROM ${Tables.contacts} WHERE ${CommonCols.id} = ? LIMIT 1';

  static bool _on(Object? v) => v == null || !(v == 0 || v == false || v == '0' || v == 'false');

  Stream<bool> watch(String contactId) => db
      .watch(_row, parameters: <Object?>[contactId])
      .map((List<DbRow> rows) => rows.isEmpty || _on(rows.first[ContactsCols.adsShare]));

  /// Only the switch is written (and the stamps the database adds), so the upload is the one PATCH that
  /// `merge_contact` hands to its "Share with Meta" route.
  Future<void> set(String contactId, {required bool on}) =>
      db.writeTransaction((DbTransaction tx) async {
        await tx.update(Tables.contacts, contactId, <String, Object?>{
          ContactsCols.adsShare: on ? 1 : 0,
        });
      });
}
