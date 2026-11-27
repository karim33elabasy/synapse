import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/licence/domain/trusted_clock.dart';

/// Waits and locks counted in the app's running time (review D item 9), kept on this PC. Moving the PC clock
/// forward does not end them: they end after the app has run for their length. A lock also ends by the
/// trusted wall clock once the server has confirmed the PC's clock since it started (so a PC switched off
/// overnight is not still locked in the morning).
class RunWaits {
  const RunWaits({required this.db, required this.clock});

  final AppDatabase db;
  final TrustedClock clock;

  static String _id(String key) => 'wait.$key';

  /// How long [key] still waits; zero when it may go on.
  Future<Duration> left(String key) async {
    final DbRow? row = await db.getOptional(
      'SELECT value FROM ${Tables.deviceSettings} WHERE id = ?',
      <Object?>[_id(key)],
    );
    final Object? raw = row?['value'];
    if (raw is! String) {
      return Duration.zero;
    }
    final Map<String, dynamic> w;
    try {
      w = jsonDecode(raw) as Map<String, dynamic>;
    } on FormatException {
      return Duration.zero;
    }
    final int runLeft = ((w['run_until'] as num?)?.toInt() ?? 0) - clock.totalRunMs;
    if (runLeft <= 0) {
      return Duration.zero;
    }
    final DateTime? started = DateTime.tryParse((w['started_at'] as String?) ?? '');
    final DateTime? wallUntil = DateTime.tryParse((w['wall_until'] as String?) ?? '');
    final DateTime? seen = clock.serverSeenAt;
    if (started != null &&
        wallUntil != null &&
        seen != null &&
        seen.isAfter(started) &&
        !clock.check.isWrong &&
        !clock.now().isBefore(wallUntil)) {
      return Duration.zero;
    }
    return Duration(milliseconds: runLeft);
  }

  /// [key] waits [d] from now.
  Future<void> start(String key, Duration d) async {
    final DateTime now = clock.now();
    final String value = jsonEncode(<String, Object?>{
      'run_until': clock.totalRunMs + d.inMilliseconds,
      'started_at': now.toUtc().toIso8601String(),
      'wall_until': now.add(d).toUtc().toIso8601String(),
    });
    await db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal('DELETE FROM ${Tables.deviceSettings} WHERE id = ?', <Object?>[
        _id(key),
      ]);
      await tx.executeLocal(
        'INSERT INTO ${Tables.deviceSettings} (id, value) VALUES (?, ?)',
        <Object?>[_id(key), value],
      );
    });
    // The running time is saved now, so a restart right after cannot shorten the wait.
    await clock.persist();
  }

  Future<void> clear(String key) => db.writeTransaction(
    (DbTransaction tx) =>
        tx.executeLocal('DELETE FROM ${Tables.deviceSettings} WHERE id = ?', <Object?>[_id(key)]),
  );
}
