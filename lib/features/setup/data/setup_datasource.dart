import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/device_settings_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/setup/domain/clinic_kind.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';

/// Reads the setup guide's progress from the local database, live.
///
/// Progress is the clinic's (`organizations.settings.setup`, written by `set_clinic_rules`, online).
/// A change made offline waits in this PC's `setup_pending` and is shown at once (merged over the
/// synced value) until it reaches the server.
class LocalSetupDatasource {
  const LocalSetupDatasource({required this.db});

  final AppDatabase db;

  static const String dismissedKey = 'setup_dismissed';
  static const String pageKey = 'setup_page';

  /// The earlier guide kept accepted steps on the PC; read once and moved to the clinic.
  static const String legacyConfirmedKey = 'setup_confirmed';

  /// A `settings.setup` patch made offline, waiting for the server (JSON object).
  static const String pendingKey = 'setup_pending';

  static String _setting(String key) =>
      '(SELECT ${DeviceSettingsCols.value} FROM ${Tables.deviceSettings} WHERE ${CommonCols.id} = \'$key\')';

  /// Active roles that can work the desk (book or run the queue), the owner excluded.
  static const String _deskRole = '''
r.key <> 'owner' AND (
  COALESCE(json_extract(r.permissions, '\$."appointments.manage"'), 0) IN (1, 'true')
  OR COALESCE(json_extract(r.permissions, '\$."queue.manage"'), 0) IN (1, 'true'))''';

  static final String _sql =
      '''
SELECT
  (SELECT settings FROM ${Tables.organizations} LIMIT 1) AS settings,
  (SELECT name FROM ${Tables.organizations} LIMIT 1) AS clinic_name,
  (SELECT brand FROM ${Tables.organizations} LIMIT 1) AS brand,
  (SELECT COUNT(*) FROM ${Tables.branches} WHERE is_active = 1) AS branches,
  (SELECT COUNT(*) FROM ${Tables.branches} WHERE is_active = 1 AND (code IS NULL OR code = '')) AS branches_no_code,
  (SELECT COUNT(*) FROM ${Tables.departments} d WHERE d.is_active = 1 AND d.deleted_at IS NULL
     AND EXISTS (SELECT 1 FROM ${Tables.catalogItems} s WHERE s.department_id = d.id AND s.kind = 'service'
                 AND s.is_active = 1 AND s.deleted_at IS NULL)) AS departments,
  (SELECT COUNT(*) FROM ${Tables.catalogItems}
     WHERE kind = 'service' AND is_active = 1 AND deleted_at IS NULL) AS services,
  (SELECT COUNT(*) FROM ${Tables.catalogItems}
     WHERE kind = 'service' AND is_active = 1 AND deleted_at IS NULL
       AND default_price_minor IS NULL) AS unpriced,
  (SELECT COUNT(*) FROM ${Tables.doctors} WHERE is_active = 1 AND deleted_at IS NULL) AS doctors,
  (SELECT COUNT(*) FROM ${Tables.doctors} d WHERE d.is_active = 1 AND d.deleted_at IS NULL
     AND NOT EXISTS (SELECT 1 FROM ${Tables.doctorPeriods} p
                     WHERE p.doctor_id = d.id AND p.deleted_at IS NULL)) AS without_hours,
  (SELECT COUNT(DISTINCT d.department_id) FROM ${Tables.doctors} d
     WHERE d.is_active = 1 AND d.deleted_at IS NULL AND d.department_id IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM ${Tables.bookingPolicySettings} b
                       WHERE b.deleted_at IS NULL AND b.key = 'policy'
                         AND ((b.level = 'department' AND b.department_id = d.department_id)
                              OR (b.level = 'doctor' AND b.doctor_id = d.id)))) AS dept_no_style,
  (SELECT COUNT(*) FROM ${Tables.paymentMethods}
     WHERE is_active = 1 AND deleted_at IS NULL AND kind <> 'cash'
       AND dest_account_id IS NULL) AS methods_no_dest,
  (SELECT COUNT(*) FROM ${Tables.members} m JOIN ${Tables.roles} r ON r.id = m.role_id
     WHERE m.is_active = 1 AND COALESCE(m.is_system, 0) = 0 AND $_deskRole) AS desk_members,
  (SELECT COUNT(*) FROM ${Tables.members} WHERE is_active = 1 AND COALESCE(is_system, 0) = 0) AS staff,
  (SELECT COUNT(*) FROM ${Tables.appointments} WHERE deleted_at IS NULL) AS bookings,
  ${_setting(dismissedKey)} AS dismissed,
  ${_setting(pageKey)} AS page,
  ${_setting(pendingKey)} AS pending
''';

  static int _int(Object? v) => v is int ? v : 0;

  /// The address in either language (the brand keeps one per language).
  static String _address(Object? raw) {
    if (raw is Map) {
      for (final Object? v in <Object?>[raw['ar'], raw['en'], ...raw.values]) {
        if (v is String && v.trim().isNotEmpty) {
          return v;
        }
      }
    }
    return raw is String ? raw : '';
  }

  static Map<String, dynamic> _json(Object? raw) {
    if (raw is String && raw.isNotEmpty) {
      try {
        final Object? v = jsonDecode(raw);
        if (v is Map<String, dynamic>) {
          return v;
        }
      } on FormatException {
        // treated as empty
      }
    }
    return const <String, dynamic>{};
  }

  /// The clinic's `settings.setup` with this PC's waiting patch applied, the way the server
  /// merges it (`_setup_merge`).
  static Map<String, dynamic> mergeSetup(
    Map<String, dynamic> synced,
    Map<String, dynamic> pending,
  ) {
    final Set<String> accepted = <String>{
      ...(synced['accepted'] as List<dynamic>? ?? const <dynamic>[]).whereType<String>(),
      ...(pending['accepted'] as List<dynamic>? ?? const <dynamic>[]).whereType<String>(),
    };
    return <String, dynamic>{
      'kind': pending['kind'] ?? synced['kind'],
      'accepted': accepted.toList()..sort(),
      'finished_at':
          synced['finished_at'] ??
          (pending['finished'] == true
              ? (pending['finished_local_at'] ?? DateTime.now().toIso8601String())
              : null),
    };
  }

  Stream<SetupStatus> watch() => db.watch(_sql).map((List<DbRow> rows) {
    final DbRow r = rows.isEmpty ? const <String, Object?>{} : rows.first;
    final Map<String, dynamic> settings = _json(r['settings']);
    final Map<String, dynamic> brand = _json(r['brand']);
    final Map<String, dynamic> setup = mergeSetup(
      settings['setup'] is Map<String, dynamic>
          ? settings['setup'] as Map<String, dynamic>
          : const <String, dynamic>{},
      _json(r['pending']),
    );
    final Object? finished = setup['finished_at'];
    return SetupStatus(
      kind: ClinicKind.fromWire(setup['kind']),
      accepted: <SetupPage>{
        for (final Object? a in setup['accepted'] as List<dynamic>)
          if (SetupPage.byName(a as String?) case final SetupPage p) p,
      },
      finishedAt: finished is String ? DateTime.tryParse(finished) : null,
      clinicName: (r['clinic_name'] as String?) ?? '',
      clinicPhone: (brand['phone'] as String?) ?? '',
      clinicNameEn: (brand['name_en'] as String?) ?? '',
      clinicAddress: _address(brand['address']),
      hasLogo: (brand['logo_path'] as String?)?.isNotEmpty ?? false,
      regionSaved: settings.containsKey('clock'),
      activeBranches: _int(r['branches']),
      branchesWithoutCode: _int(r['branches_no_code']),
      departments: _int(r['departments']),
      services: _int(r['services']),
      unpriced: _int(r['unpriced']),
      doctors: _int(r['doctors']),
      doctorsWithoutHours: _int(r['without_hours']),
      departmentsNeedingStyle: _int(r['dept_no_style']),
      moneySaved: settings.containsKey('money'),
      methodsWithoutDestination: _int(r['methods_no_dest']),
      deskMembers: _int(r['desk_members']),
      staff: _int(r['staff']),
      bookings: _int(r['bookings']),
      dismissed: r['dismissed'] == '1',
      page: SetupPage.byName(r['page'] as String?),
    );
  });

  /// What exists now, for the practice run's hints.
  Stream<PracticeCounts> watchPracticeCounts() => db
      .watch('''
SELECT
  (SELECT COUNT(*) FROM ${Tables.contacts} WHERE deleted_at IS NULL) AS patients,
  (SELECT COUNT(*) FROM ${Tables.appointments} WHERE deleted_at IS NULL) AS bookings,
  (SELECT COUNT(*) FROM ${Tables.queueTickets}) AS tickets,
  (SELECT COUNT(*) FROM ${Tables.queueTickets} WHERE called_at IS NOT NULL) AS called,
  (SELECT COUNT(*) FROM ${Tables.visits}) AS visits,
  (SELECT COUNT(*) FROM ${Tables.payments}) AS payments
''')
      .map((List<DbRow> rows) {
        final DbRow r = rows.isEmpty ? const <String, Object?>{} : rows.first;
        return PracticeCounts(
          patients: _int(r['patients']),
          bookings: _int(r['bookings']),
          tickets: _int(r['tickets']),
          called: _int(r['called']),
          visits: _int(r['visits']),
          payments: _int(r['payments']),
        );
      });

  Future<void> setDismissed(bool dismissed) =>
      db.writeTransaction((DbTransaction tx) => _put(tx, dismissedKey, dismissed ? '1' : '0'));

  Future<void> setPage(SetupPage page) =>
      db.writeTransaction((DbTransaction tx) => _put(tx, pageKey, page.wire));

  /// The waiting offline patch, or an empty map.
  Future<Map<String, dynamic>> pending() async {
    final DbRow? row = await db.getOptional(
      'SELECT ${DeviceSettingsCols.value} AS v FROM ${Tables.deviceSettings} WHERE ${CommonCols.id} = ?',
      <Object?>[pendingKey],
    );
    return _json(row?['v']);
  }

  /// Adds [patch] to the waiting offline patch (lists are merged as sets, `finished` stays true).
  Future<void> addPending(Map<String, dynamic> patch) => db.writeTransaction((
    DbTransaction tx,
  ) async {
    final DbRow? row = await tx.getOptional(
      'SELECT ${DeviceSettingsCols.value} AS v FROM ${Tables.deviceSettings} WHERE ${CommonCols.id} = ?',
      <Object?>[pendingKey],
    );
    final Map<String, dynamic> now = Map<String, dynamic>.of(_json(row?['v']));
    if (patch['kind'] != null) {
      now['kind'] = patch['kind'];
    }
    if (patch['accepted'] is List) {
      now['accepted'] = <String>{
        ...(now['accepted'] as List<dynamic>? ?? const <dynamic>[]).whereType<String>(),
        ...(patch['accepted'] as List<dynamic>).whereType<String>(),
      }.toList();
    }
    if (patch['finished'] == true && now['finished'] != true) {
      now['finished'] = true;
      now['finished_local_at'] = DateTime.now().toUtc().toIso8601String();
    }
    await _put(tx, pendingKey, jsonEncode(now));
  });

  Future<void> clearPending() => db.writeTransaction(
    (DbTransaction tx) => tx.executeLocal(
      'DELETE FROM ${Tables.deviceSettings} WHERE ${CommonCols.id} = ?',
      <Object?>[pendingKey],
    ),
  );

  /// The accepted steps the earlier guide kept on this PC, as page names, then forgets them.
  Future<List<String>> takeLegacyConfirmed() => db.writeTransaction((DbTransaction tx) async {
    final DbRow? row = await tx.getOptional(
      'SELECT ${DeviceSettingsCols.value} AS v FROM ${Tables.deviceSettings} WHERE ${CommonCols.id} = ?',
      <Object?>[legacyConfirmedKey],
    );
    final Object? raw = row?['v'];
    if (raw is! String || raw.isEmpty) {
      return const <String>[];
    }
    await tx.executeLocal(
      'DELETE FROM ${Tables.deviceSettings} WHERE ${CommonCols.id} = ?',
      <Object?>[legacyConfirmedKey],
    );
    const Map<String, String> toPage = <String, String>{
      'region': 'identity',
      'workStyle': 'booking_style',
      'money': 'money',
    };
    return <String>{
      for (final String step in raw.split(','))
        if (toPage[step] case final String p) p,
    }.toList();
  });

  static Future<void> _put(DbTransaction tx, String key, String value) async {
    await tx.executeLocal(
      'DELETE FROM ${Tables.deviceSettings} WHERE ${CommonCols.id} = ?',
      <Object?>[key],
    );
    await tx.executeLocal(
      'INSERT INTO ${Tables.deviceSettings} (${CommonCols.id}, ${DeviceSettingsCols.value}) VALUES (?, ?)',
      <Object?>[key, value],
    );
  }
}
