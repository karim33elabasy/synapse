import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/platform_settings_cols.dart';
import 'package:synapse/core/db/cols/subscriptions_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/licence/domain/entities/licence_contact.dart';
import 'package:synapse/core/licence/domain/entities/licence_period.dart';
import 'package:synapse/core/licence/domain/trusted_clock.dart';
import 'package:synapse/core/support/domain/support_info.dart';

/// Local reads and device-only notes for the licence. Rows come from sync; the notes live in
/// `device_settings` and never leave this PC.
class LicenceLocalDatasource implements LicenceClockStore {
  const LicenceLocalDatasource({required this.db, required this.orgId});

  final AppDatabase db;

  /// The signed-in clinic. A person who belongs to two clinics receives both clinics' rows, so
  /// every read is scoped to the one in use.
  final String Function() orgId;

  static const String contactKey = 'licence_contact';

  /// The Synapse team's support details; their phone, WhatsApp and hours win when set.
  static const String supportKey = 'support_contact';
  static const String keyServerSeenAt = 'licence.server_seen_at';
  static const String keyOffsetMs = 'licence.offset_ms';
  static const String keyLatestSeenAt = 'licence.latest_seen_at';
  static const String keyRunMs = 'licence.run_ms_since_contact';
  static const String keyOfflineOverDay = 'licence.offline_over_day';

  /// The app's running time ever (review D item 9): never reset, so waits and locks counted in it cannot be
  /// shortened by moving the PC clock.
  static const String keyTotalRunMs = 'clock.total_run_ms';
  static const String keyRemindedPrefix = 'licence.reminded.';

  Stream<List<LicencePeriod>> watchPeriods() {
    return db
        .watch(
          'SELECT id, ${SubscriptionsCols.plan}, ${SubscriptionsCols.period}, '
          '${SubscriptionsCols.status}, ${SubscriptionsCols.startsOn}, '
          '${SubscriptionsCols.endsOn}, ${SubscriptionsCols.amountMinor}, '
          '${SubscriptionsCols.currency}, ${SubscriptionsCols.createdAt} '
          'FROM ${Tables.subscriptions} WHERE ${CommonCols.orgId} = ?',
          parameters: <Object?>[orgId()],
        )
        .map(_periods);
  }

  Stream<LicenceContact> watchContact() {
    return db
        .watch(
          'SELECT id, ${PlatformSettingsCols.value} FROM ${Tables.platformSettings} '
          'WHERE id IN (?, ?)',
          parameters: <Object?>[contactKey, supportKey],
        )
        .map(contactFromRows);
  }

  /// The renewal contact from the synced rows: `licence_contact` (or the built-in one), then the
  /// support details on top.
  static LicenceContact contactFromRows(List<DbRow> rows) {
    final List<DbRow> licence = rows.where((DbRow r) => r['id'] != supportKey).toList();
    final LicenceContact base = _contact(licence);
    for (final DbRow r in rows) {
      if (r['id'] == supportKey) {
        return base.withSupport(_support(r[PlatformSettingsCols.value]));
      }
    }
    return base;
  }

  static SupportInfo _support(Object? raw) {
    try {
      return SupportInfo.fromJson(raw is String ? jsonDecode(raw) : raw);
    } on FormatException {
      return SupportInfo.empty;
    }
  }

  static List<LicencePeriod> _periods(List<DbRow> rows) {
    final List<LicencePeriod> out = <LicencePeriod>[];
    for (final DbRow r in rows) {
      final LicencePeriod? p = _period(r);
      if (p != null) {
        out.add(p);
      }
    }
    return out;
  }

  /// A row that cannot be read is skipped, never guessed.
  static LicencePeriod? _period(DbRow r) {
    final Object? id = r['id'];
    final DateTime? starts = _day(r[SubscriptionsCols.startsOn]);
    final DateTime? ends = _day(r[SubscriptionsCols.endsOn]);
    final DateTime? created = DateTime.tryParse('${r[SubscriptionsCols.createdAt] ?? ''}');
    if (id is! String || starts == null || ends == null || created == null) {
      return null;
    }
    final Object? amount = r[SubscriptionsCols.amountMinor];
    return LicencePeriod(
      id: id,
      plan: '${r[SubscriptionsCols.plan] ?? ''}',
      period: '${r[SubscriptionsCols.period] ?? ''}',
      status: '${r[SubscriptionsCols.status] ?? ''}',
      startsOn: starts,
      endsOn: ends,
      amountMinor: amount is num ? amount.toInt() : null,
      currency: '${r[SubscriptionsCols.currency] ?? ''}',
      createdAt: created.toUtc(),
    );
  }

  /// `YYYY-MM-DD` (or a longer ISO text) to a date-only UTC value.
  static DateTime? _day(Object? v) {
    final DateTime? d = DateTime.tryParse('${v ?? ''}');
    return d == null ? null : DateTime.utc(d.year, d.month, d.day);
  }

  static LicenceContact _contact(List<DbRow> rows) {
    if (rows.isEmpty) {
      return LicenceContact.builtIn;
    }
    final Object? raw = rows.first[PlatformSettingsCols.value];
    try {
      return LicenceContact.fromJson(raw is String ? jsonDecode(raw) : raw);
    } on FormatException {
      return LicenceContact.builtIn;
    }
  }

  Future<String?> _read(String key) async {
    final DbRow? row = await db.getOptional(
      'SELECT value FROM ${Tables.deviceSettings} WHERE id = ?',
      <Object?>[key],
    );
    return row?['value'] as String?;
  }

  Future<void> _writeAll(Map<String, String?> values) {
    return db.writeTransaction((DbTransaction tx) async {
      for (final MapEntry<String, String?> e in values.entries) {
        await tx.executeLocal('DELETE FROM ${Tables.deviceSettings} WHERE id = ?', <Object?>[
          e.key,
        ]);
        final String? v = e.value;
        if (v != null) {
          await tx.executeLocal(
            'INSERT INTO ${Tables.deviceSettings} (id, value) VALUES (?, ?)',
            <Object?>[e.key, v],
          );
        }
      }
    });
  }

  @override
  Future<ClockSnapshot> load() async {
    final String? seen = await _read(keyServerSeenAt);
    final String? latest = await _read(keyLatestSeenAt);
    return ClockSnapshot(
      serverSeenAt: seen == null ? null : DateTime.tryParse(seen)?.toUtc(),
      offsetMs: int.tryParse(await _read(keyOffsetMs) ?? '') ?? 0,
      latestSeenAt: latest == null ? null : DateTime.tryParse(latest)?.toUtc(),
      runMs: int.tryParse(await _read(keyRunMs) ?? '') ?? 0,
      totalRunMs: int.tryParse(await _read(keyTotalRunMs) ?? '') ?? 0,
    );
  }

  @override
  Future<void> save(ClockSnapshot s) {
    return _writeAll(<String, String?>{
      keyServerSeenAt: s.serverSeenAt?.toUtc().toIso8601String(),
      keyOffsetMs: '${s.offsetMs}',
      keyLatestSeenAt: s.latestSeenAt?.toUtc().toIso8601String(),
      keyRunMs: '${s.runMs}',
      keyTotalRunMs: '${s.totalRunMs}',
    });
  }

  Future<DateTime?> readDay(String key) async {
    final String? text = await _read(key);
    return text == null ? null : _day(text);
  }

  Future<void> writeDay(String key, DateTime? day) {
    return _writeAll(<String, String?>{
      key: day == null ? null : DateTime.utc(day.year, day.month, day.day).toIso8601String(),
    });
  }
}
