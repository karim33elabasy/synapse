import 'dart:async';
import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/settings/data/device_settings_datasource.dart';
import 'package:synapse/core/utils/language_switcher.dart';

/// Starts the app in the Arabic of the clinic's country (Egyptian, Saudi, or standard elsewhere) until a
/// person on this PC picks a language from the list; from then on their choice is kept.
class RegionLanguage {
  RegionLanguage({required this.db, required this.settings});

  static const String chosenKey = 'language_chosen';

  final AppDatabase db;
  final LocalDeviceSettingsDatasource settings;
  StreamSubscription<List<DbRow>>? _sub;

  void start() {
    LanguageSwitcher.onUserChoice = () => settings.writeValue(chosenKey, '1');
    _sub ??= db.watch('SELECT settings FROM ${Tables.organizations} LIMIT 1').listen((
      List<DbRow> rows,
    ) async {
      final String? country = _country(rows.isEmpty ? null : rows.first['settings']);
      final bool chose = await settings.readValue(chosenKey) == '1';
      await LanguageSwitcher.applyCountry(country, userChose: chose);
    }, onError: (Object _) {});
  }

  static String? _country(Object? raw) {
    try {
      final Object? d = jsonDecode((raw as String?) ?? '{}');
      final Object? c = d is Map<String, dynamic> ? d['country'] : null;
      return c is String ? c : null;
    } on Object {
      return null;
    }
  }

  Future<void> dispose() async => _sub?.cancel();
}
