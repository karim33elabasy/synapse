import 'dart:async';
import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/settings/data/device_settings_datasource.dart';
import 'package:synapse/core/utils/app_logger.dart';
import 'package:synapse/features/setup/data/readiness_remote.dart';
import 'package:synapse/features/setup/domain/staff_readiness.dart';

/// Asks the server who is ready and keeps the last answer on this PC (`device_settings`
/// `staff_readiness_cache`: `{org_id, checked_at, members}`), so the list still shows offline with
/// its time.
class StaffReadinessRepoImpl implements StaffReadinessRepo {
  StaffReadinessRepoImpl({
    required this.remote,
    required this.settings,
    required this.identity,
    this.refreshEvery = const Duration(minutes: 1),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  static const String cacheKey = 'staff_readiness_cache';

  final ReadinessRemote remote;
  final LocalDeviceSettingsDatasource settings;
  final CurrentIdentity identity;
  final Duration refreshEvery;
  final DateTime Function() _now;

  @override
  Stream<Either<Failure, StaffReadiness>> watch() async* {
    StaffReadiness last = await _readCache() ?? StaffReadiness.unknown;
    if (last.known) {
      yield Right<Failure, StaffReadiness>(last);
    }
    while (true) {
      final StaffReadiness? fresh = await _fetch();
      last = fresh ?? last.kept();
      yield Right<Failure, StaffReadiness>(last);
      await Future<void>.delayed(refreshEvery);
    }
  }

  /// The server's answer, kept on this PC; null when it could not be asked (offline, timed out, no
  /// session). Never throws: the kept copy is shown instead.
  Future<StaffReadiness?> _fetch() async {
    try {
      final List<ReadinessRow> rows = await remote.staffReadiness(memberId: identity.memberId);
      final DateTime at = _now().toUtc();
      await _writeCache(rows, at).catchError(
        (Object e) => AppLogger.warn('staff readiness: cache not written (${e.runtimeType})'),
      );
      return StaffReadiness(members: _byMember(rows), checkedAt: at.toLocal(), live: true);
    } on Object catch (e) {
      AppLogger.warn('staff readiness: kept copy (${e.runtimeType})');
      return null;
    }
  }

  Future<StaffReadiness?> _readCache() async {
    try {
      final String? raw = await settings.readValue(cacheKey);
      if (raw == null || raw.isEmpty) {
        return null;
      }
      final Object? json = jsonDecode(raw);
      if (json is! Map || json['org_id'] != identity.orgId) {
        return null;
      }
      final DateTime? at = DateTime.tryParse('${json['checked_at']}');
      final Object? list = json['members'];
      if (at == null || list is! List) {
        return null;
      }
      final List<ReadinessRow> rows = <ReadinessRow>[
        for (final Object? r in list) ?ReadinessRow.fromJson(r),
      ];
      return StaffReadiness(members: _byMember(rows), checkedAt: at.toLocal());
    } on Object catch (e) {
      AppLogger.warn('staff readiness: unreadable cache (${e.runtimeType})');
      return null;
    }
  }

  Future<void> _writeCache(List<ReadinessRow> rows, DateTime at) => settings.writeValue(
    cacheKey,
    jsonEncode(<String, Object?>{
      'org_id': identity.orgId,
      'checked_at': at.toIso8601String(),
      'members': <Map<String, Object?>>[for (final ReadinessRow r in rows) r.toJson()],
    }),
  );

  static Map<String, MemberReadiness> _byMember(List<ReadinessRow> rows) =>
      <String, MemberReadiness>{
        for (final ReadinessRow r in rows)
          r.memberId: MemberReadiness(
            memberId: r.memberId,
            ready: r.ready,
            firstDeviceAt: r.firstDeviceAt,
          ),
      };
}
