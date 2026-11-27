import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/doctors_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/settings/data/device_settings_datasource.dart';
import 'package:synapse/core/tts/domain/tts_settings.dart';
import 'package:synapse/core/utils/deterministic_id.dart';

/// The announcer's settings (this PC's own: each waiting room has its own speaker) and the word corrections.
///
/// Phase 3 (review A item 10): corrections are the clinic's, in the synced `spoken_words` table, so teaching one PC
/// teaches every PC. Corrections saved on this PC before that still count (the clinic's win on the same word) and move
/// to the clinic's list the next time they are saved or removed.
class TtsLocalDatasource {
  const TtsLocalDatasource({required this.settings, this.db, this.identity});

  final LocalDeviceSettingsDatasource settings;

  /// The synced database; null in tests that only use this PC's settings.
  final AppDatabase? db;
  final CurrentIdentity? identity;

  static const String _wordsSql =
      'SELECT ${SpokenWordsCols.written} AS w, ${SpokenWordsCols.spoken} AS s FROM ${Tables.spokenWords} '
      "WHERE ${CommonCols.deletedAt} IS NULL AND ${SpokenWordsCols.lang} = 'ar' ORDER BY updated_at";

  static const String settingsKey = 'tts_settings';
  static const String correctionsKey = 'tts_name_corrections';

  Stream<TtsSettings> watchSettings() => settings.watchValue(settingsKey).map(TtsSettings.fromJson);

  Future<TtsSettings> readSettings() async =>
      TtsSettings.fromJson(await settings.readValue(settingsKey));

  Future<void> saveSettings(TtsSettings s) => settings.writeValue(settingsKey, s.toJson());

  Stream<Map<String, String>> watchCorrections() {
    final AppDatabase? d = db;
    if (d == null) {
      return settings.watchValue(correctionsKey).map(_decode);
    }
    return d.watch(_wordsSql).asyncMap(_merged);
  }

  Future<Map<String, String>> readCorrections() async {
    final AppDatabase? d = db;
    if (d == null) {
      return _decode(await settings.readValue(correctionsKey));
    }
    return _merged(await d.getAll(_wordsSql));
  }

  Future<Map<String, String>> _merged(List<DbRow> rows) async => <String, String>{
    ..._decode(await settings.readValue(correctionsKey)),
    for (final DbRow r in rows) r['w']! as String: r['s']! as String,
  };

  Future<void> saveCorrections(Map<String, String> m) =>
      settings.writeValue(correctionsKey, jsonEncode(m));

  /// The clinic's id of a word: the same on every PC, so two PCs teaching one word write one row.
  static String wordId(String orgId, String written) =>
      DeterministicId.of(orgId, 'spoken|ar|$written');

  /// Teaches the clinic how [written] is said ([spoken] null: forget it). Also drops this PC's old copy.
  Future<void> saveWord(String written, String? spoken) async {
    final AppDatabase? d = db;
    final CurrentIdentity? who = identity;
    final Map<String, String> pc = Map<String, String>.of(
      _decode(await settings.readValue(correctionsKey)),
    );
    if (d == null || who == null) {
      spoken == null ? pc.remove(written) : pc[written] = spoken;
      return saveCorrections(pc);
    }
    final String id = wordId(who.orgId, written);
    await d.writeTransaction((DbTransaction tx) async {
      final DbRow? had = await tx.getOptional(
        'SELECT id FROM ${Tables.spokenWords} WHERE id = ?',
        <Object?>[id],
      );
      final Map<String, Object?> values = <String, Object?>{
        SpokenWordsCols.written: written,
        SpokenWordsCols.spoken: spoken ?? written,
        SpokenWordsCols.lang: 'ar',
        CommonCols.deletedAt: spoken == null ? DateTime.now().toUtc().toIso8601String() : null,
      };
      if (had == null) {
        if (spoken != null) {
          await tx.insert(Tables.spokenWords, <String, Object?>{'id': id, ...values});
        }
      } else {
        await tx.update(Tables.spokenWords, id, values);
      }
    });
    if (pc.remove(written) != null) {
      await saveCorrections(pc);
    }
  }

  static Map<String, String> _decode(String? json) {
    if (json == null || json.isEmpty) {
      return const <String, String>{};
    }
    try {
      final Object? m = jsonDecode(json);
      if (m is! Map) {
        return const <String, String>{};
      }
      return <String, String>{
        for (final MapEntry<dynamic, dynamic> e in m.entries)
          if (e.key is String && e.value is String) e.key as String: e.value as String,
      };
    } on FormatException {
      return const <String, String>{};
    }
  }
}
