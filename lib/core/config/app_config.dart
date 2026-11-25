import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/growth_cols.dart';
import 'package:synapse/core/db/tables.dart';

/// Remote switches and the lowest app version (specs/016 T011). Rows come from `app_config`: one global
/// row (no clinic) set by Synapse, and optionally one for this clinic, which wins.
@immutable
class AppConfig {
  const AppConfig({
    this.switches = const <String, bool>{},
    this.minVersion,
    this.messageEn,
    this.messageAr,
  });

  /// Feature key → on. A feature missing here is on.
  final Map<String, bool> switches;
  final String? minVersion;
  final String? messageEn;
  final String? messageAr;

  /// Feature keys used in switches.
  static const String inbox = 'inbox';
  static const String whatsappSend = 'whatsapp_send';
  static const String tags = 'tags';

  /// Rules, flows and messages (specs/017).
  static const String engine = 'engine';

  /// Conversation rating by the AI (specs/017 US8), under the platform's ai_settings and the clinic's own switch.
  static const String ai = 'ai';

  bool isOn(String feature) => switches[feature] ?? true;

  /// The note written by Synapse in the reader's language, or the other one, or null.
  String? message({required bool arabic}) =>
      arabic ? (messageAr ?? messageEn) : (messageEn ?? messageAr);

  /// True when [appVersion] (x.y.z) is lower than [minVersion].
  bool needsUpdate(String appVersion) =>
      minVersion != null && compareVersions(appVersion, minVersion!) < 0;

  /// Merges the global row and the clinic row; the clinic's values win where it sets them.
  static AppConfig fromRows(List<DbRow> rows) {
    DbRow? global;
    DbRow? clinic;
    for (final DbRow r in rows) {
      if (r[CommonCols.orgId] == null) {
        global = r;
      } else {
        clinic = r;
      }
    }
    final Map<String, bool> switches = <String, bool>{
      ..._switches(global?[AppConfigCols.switches]),
      ..._switches(clinic?[AppConfigCols.switches]),
    };
    String? pick(String col) => (clinic?[col] as String?) ?? (global?[col] as String?);
    return AppConfig(
      switches: switches,
      minVersion: pick(AppConfigCols.minVersion),
      messageEn: pick(AppConfigCols.messageEn),
      messageAr: pick(AppConfigCols.messageAr),
    );
  }

  static Map<String, bool> _switches(Object? raw) {
    if (raw is! String || raw.isEmpty) return const <String, bool>{};
    try {
      final Object? d = jsonDecode(raw);
      if (d is Map<String, dynamic>) {
        return <String, bool>{
          for (final MapEntry<String, dynamic> e in d.entries)
            if (e.value is bool) e.key: e.value as bool,
        };
      }
    } on FormatException {
      // a broken row switches nothing off
    }
    return const <String, bool>{};
  }

  /// Compares x.y.z versions; anything after a '+' or '-' is ignored, missing parts count as 0.
  static int compareVersions(String a, String b) {
    List<int> parts(String v) =>
        v.split(RegExp('[+-]')).first.split('.').map((String p) => int.tryParse(p) ?? 0).toList();
    final List<int> x = parts(a);
    final List<int> y = parts(b);
    for (int i = 0; i < 3; i++) {
      final int d = (i < x.length ? x[i] : 0).compareTo(i < y.length ? y[i] : 0);
      if (d != 0) return d;
    }
    return 0;
  }
}

/// Keeps the current [AppConfig] from the synced `app_config` rows. Started once at app start.
class AppConfigWatcher extends ValueNotifier<AppConfig> {
  AppConfigWatcher({required this.database}) : super(const AppConfig());

  final AppDatabase database;
  StreamSubscription<List<DbRow>>? _sub;

  void start() {
    _sub ??= database
        .watch(
          'SELECT ${CommonCols.orgId}, ${AppConfigCols.switches}, ${AppConfigCols.minVersion}, '
          '${AppConfigCols.messageEn}, ${AppConfigCols.messageAr} FROM ${Tables.appConfig}',
        )
        .listen((List<DbRow> rows) => value = AppConfig.fromRows(rows), onError: (Object _) {});
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
  }
}
