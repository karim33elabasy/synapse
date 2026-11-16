import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';

/// The latest server time this PC has seen (FR-019, research R10). It is raised, never lowered:
/// a later slice refuses to open a cash day on a clock that is earlier than this, so a PC whose
/// clock was set back cannot hide a day.
class ServerTimeService {
  const ServerTimeService({required this.db, this.onContact});

  static const String _key = 'last_server_time';

  final AppDatabase db;

  /// Told about every server time seen, before it is stored (the licence clock re-anchors on it).
  final void Function(DateTime seen)? onContact;

  Future<DateTime?> read() async {
    final DbRow? row = await db.getOptional(
      'SELECT value FROM ${Tables.deviceSettings} WHERE id = ?',
      <Object?>[_key],
    );
    final String? text = row?['value'] as String?;
    return text == null ? null : DateTime.tryParse(text);
  }

  /// Keeps the later of the stored value and [seen]. Returns the value now stored.
  Future<DateTime> raise(DateTime seen) async {
    onContact?.call(seen.toUtc());
    final DateTime current = (await read()) ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    final DateTime utc = seen.toUtc();
    if (!utc.isAfter(current)) {
      return current;
    }
    await db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal('DELETE FROM ${Tables.deviceSettings} WHERE id = ?', <Object?>[_key]);
      await tx.executeLocal(
        'INSERT INTO ${Tables.deviceSettings} (id, value) VALUES (?, ?)',
        <Object?>[_key, utc.toIso8601String()],
      );
    });
    return utc;
  }
}
