import 'dart:convert';

import 'package:synapse/core/settings/data/device_settings_datasource.dart';
import 'package:synapse/core/tts/domain/tts_settings.dart';

/// The announcer's settings and the staff's name corrections, in this PC's own settings table
/// (never synced: each waiting room has its own speaker and its own way of saying a name).
class TtsLocalDatasource {
  const TtsLocalDatasource({required this.settings});

  final LocalDeviceSettingsDatasource settings;

  static const String settingsKey = 'tts_settings';
  static const String correctionsKey = 'tts_name_corrections';

  Stream<TtsSettings> watchSettings() => settings.watchValue(settingsKey).map(TtsSettings.fromJson);

  Future<TtsSettings> readSettings() async =>
      TtsSettings.fromJson(await settings.readValue(settingsKey));

  Future<void> saveSettings(TtsSettings s) => settings.writeValue(settingsKey, s.toJson());

  Stream<Map<String, String>> watchCorrections() =>
      settings.watchValue(correctionsKey).map(_decode);

  Future<Map<String, String>> readCorrections() async =>
      _decode(await settings.readValue(correctionsKey));

  Future<void> saveCorrections(Map<String, String> m) =>
      settings.writeValue(correctionsKey, jsonEncode(m));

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
