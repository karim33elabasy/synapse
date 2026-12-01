import 'dart:convert';

import 'package:powersync/powersync.dart' show CrudEntry, UpdateType;
import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/sync_issues_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/sync/data/upload_classifier.dart';

/// Parks changes the server refused, as rows of the local-only `sync_issues` table
/// ("Needs attention", specs/002 research R6, R7). The row holds the whole change, so
/// "Try again" can send it again exactly as it was.
class SyncIssuesStore {
  const SyncIssuesStore({required this.db});

  final AppDatabase db;

  static const String statusOpen = 'open';

  /// Stores one parked transaction. The id is derived from the first entry, so parking the same
  /// transaction twice (a crash between parking and completing it) leaves one item.
  Future<void> park({
    required List<CrudEntry> entries,
    required String reasonCode,
    required String? serverCode,
    required String? memberId,
    required int attempts,
  }) {
    final CrudEntry first = entries.first;
    final String id = 'issue-${first.clientId}';
    final String kind = _kind(first);
    final String madeAt = _madeAt(first) ?? DateTime.now().toUtc().toIso8601String();
    final String print = _fingerprint(entries, reasonCode, serverCode, memberId);
    return db.writeTransaction((DbTransaction tx) async {
      // The same refused change parked again (the app made the same write again and the clinic
      // refused it again) stays ONE item, counted: otherwise the page fills with copies.
      final DbRow? same = await tx.getOptional(
        'SELECT id, ${SyncIssuesCols.entries} AS entries, ${SyncIssuesCols.summary} AS summary '
        'FROM ${Tables.syncIssues} WHERE ${SyncIssuesCols.status} = ? AND id <> ? '
        "AND json_extract(${SyncIssuesCols.summary}, '\$.print') = ?",
        <Object?>[statusOpen, id, print],
      );
      if (same != null) {
        final Map<String, Object?> summary = _decode(same['summary']);
        summary['repeats'] = ((summary['repeats'] as int?) ?? 1) + 1;
        summary['last_at'] = madeAt;
        await tx.executeLocal(
          'UPDATE ${Tables.syncIssues} SET ${SyncIssuesCols.entries} = ?, ${SyncIssuesCols.summary} = ?, '
          '${SyncIssuesCols.attempts} = ? WHERE id = ?',
          <Object?>[
            jsonEncode(_mergeEntries(same['entries'], entries)),
            jsonEncode(summary),
            attempts,
            same['id'],
          ],
        );
        return;
      }
      await tx.executeLocal('DELETE FROM ${Tables.syncIssues} WHERE id = ?', <Object?>[id]);
      await tx.executeLocal(
        'INSERT INTO ${Tables.syncIssues} (id, ${SyncIssuesCols.kind}, ${SyncIssuesCols.reasonCode}, '
        '${SyncIssuesCols.serverCode}, ${SyncIssuesCols.entries}, ${SyncIssuesCols.memberId}, '
        '${SyncIssuesCols.madeAt}, ${SyncIssuesCols.summary}, ${SyncIssuesCols.status}, '
        '${SyncIssuesCols.attempts}) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        <Object?>[
          id,
          kind,
          reasonCode,
          serverCode,
          jsonEncode(entries.map(_entryJson).toList()),
          memberId,
          madeAt,
          jsonEncode(<String, Object?>{..._summary(first), 'print': print}),
          statusOpen,
          attempts,
        ],
      );
    });
  }

  /// What makes two parked changes "the same": the records they write, who wrote them and why they
  /// were refused. The values may differ (a newer write to the same record).
  static String _fingerprint(
    List<CrudEntry> entries,
    String reasonCode,
    String? serverCode,
    String? memberId,
  ) => jsonEncode(<Object?>[
    for (final CrudEntry e in entries) <Object?>[e.table, e.op.toJson(), e.id],
    reasonCode,
    serverCode,
    memberId,
  ]);

  static Map<String, Object?> _decode(Object? raw) {
    try {
      final Object? v = jsonDecode((raw as String?) ?? '{}');
      return v is Map<String, dynamic> ? v.cast<String, Object?>() : <String, Object?>{};
    } on Object {
      return <String, Object?>{};
    }
  }

  /// The newer write on top of the older one, record by record (a patch only holds what changed, so
  /// the older columns stay unless the newer write sets them again).
  static List<Object?> _mergeEntries(Object? oldRaw, List<CrudEntry> latest) {
    List<dynamic> old = const <dynamic>[];
    try {
      old = jsonDecode((oldRaw as String?) ?? '[]') as List<dynamic>;
    } on Object {
      old = const <dynamic>[];
    }
    final List<Map<String, Object?>> now = latest.map(_entryJson).toList();
    if (old.length != now.length) {
      return now;
    }
    return <Object?>[
      for (int i = 0; i < now.length; i++)
        <String, Object?>{
          ...now[i],
          'data': <String, Object?>{
            if ((old[i] as Map<String, dynamic>)['data'] is Map)
              ...((old[i] as Map<String, dynamic>)['data'] as Map<String, dynamic>),
            ...?(now[i]['data'] as Map<String, Object?>?),
          },
        },
    ];
  }

  static Map<String, Object?> _entryJson(CrudEntry e) => <String, Object?>{
    'table': e.table,
    'op': e.op.toJson(),
    'id': e.id,
    'data': e.opData,
    'metadata': e.metadata,
  };

  static String _kind(CrudEntry e) {
    switch (e.table) {
      case Tables.contacts:
        return e.op.toJson() == 'PUT' ? 'contact_new' : 'contact_change';
      case Tables.events:
        return 'event';
      case Tables.auditLog:
        return 'audit';
      default:
        return 'other';
    }
  }

  /// What the item says it is about: the patient number and name (kept on this PC only).
  static Map<String, Object?> _summary(CrudEntry e) => <String, Object?>{
    'table': e.table,
    'code': e.opData?['code'],
    'name': e.opData?['full_name'],
  };

  static String? _madeAt(CrudEntry e) {
    final String? raw = e.metadata;
    if (raw == null) {
      return null;
    }
    try {
      return (jsonDecode(raw) as Map<String, dynamic>)['t'] as String?;
    } on Object {
      return null;
    }
  }

  static const String statusResolved = 'resolved';
  static const String resolutionSent = 'sent';
  static const String resolutionDiscarded = 'discarded';

  /// The patient a change points at (an appointment's, a payment's), when it names one: the row
  /// itself for a patient change, else its `contact_id` / `patient_id`.
  static const String _subject =
      "(CASE WHEN json_extract(i.entries, '\$[0].table') = '${Tables.contacts}' "
      "THEN json_extract(i.entries, '\$[0].id') "
      "ELSE COALESCE(json_extract(i.entries, '\$[0].data.contact_id'), "
      "json_extract(i.entries, '\$[0].data.patient_id')) END)";

  static const String _select =
      'SELECT i.id AS id, i.kind AS kind, i.reason_code AS reason_code, '
      'i.server_code AS server_code, i.entries AS entries, i.member_id AS member_id, '
      'i.made_at AS made_at, i.summary AS summary, i.status AS status, '
      "i.attempts AS attempts, COALESCE((CASE WHEN COALESCE(m.is_system, 0) = 1 THEN '${SystemMember.nameMarker}' ELSE m.display_name END), s.display_name) AS member_name, "
      'ct.full_name AS contact_name, ct.code AS contact_code '
      'FROM ${Tables.syncIssues} i '
      'LEFT JOIN ${Tables.members} m ON m.id = i.member_id '
      'LEFT JOIN ${Tables.memberSessions} s ON s.id = i.member_id '
      'LEFT JOIN ${Tables.contacts} ct ON ct.id = $_subject ';

  /// The items, oldest first, joined with the display name of the member who made the change.
  Stream<List<DbRow>> watch({required bool openOnly}) {
    return db.watch(
      '$_select${openOnly ? "WHERE i.status = '$statusOpen' " : ''}ORDER BY i.made_at, i.id',
    );
  }

  /// Open items of [memberId] that were set aside only because they had no working sign-in.
  Future<List<DbRow>> openForMemberSession(String memberId) => db.getAll(
    "$_select WHERE i.status = '$statusOpen' AND i.member_id = ? "
    'AND i.reason_code IN (?, ?) ORDER BY i.made_at, i.id',
    <Object?>[memberId, SyncReasons.memberSessionMissing, SyncReasons.memberSessionEnded],
  );

  Future<DbRow?> read(String id) => db.getOptional('$_select WHERE i.id = ?', <Object?>[id]);

  /// The parked change as the connector first saw it.
  static List<CrudEntry> entriesOf(DbRow row) {
    final List<dynamic> list = jsonDecode(row['entries']! as String) as List<dynamic>;
    return <CrudEntry>[
      for (final dynamic e in list)
        CrudEntry(
          0,
          UpdateType.fromJsonChecked((e as Map<String, dynamic>)['op'] as String)!,
          e['table'] as String,
          e['id'] as String,
          0,
          (e['data'] as Map<String, dynamic>?)?.cast<String, Object?>(),
          metadata: e['metadata'] as String?,
        ),
    ];
  }

  /// A retry that was refused again: the reason may now be a different one.
  Future<void> recordRefusedAgain(
    String id, {
    required String reasonCode,
    required String? serverCode,
    required int attempts,
  }) {
    return db.writeTransaction(
      (DbTransaction tx) => tx.executeLocal(
        'UPDATE ${Tables.syncIssues} SET ${SyncIssuesCols.reasonCode} = ?, '
        '${SyncIssuesCols.serverCode} = ?, ${SyncIssuesCols.attempts} = ? WHERE id = ?',
        <Object?>[reasonCode, serverCode, attempts, id],
      ),
    );
  }

  static const String resolutionDismissed = 'dismissed';

  /// Clears the notices [ids] from the list; the changes themselves were already refused. Only the
  /// local notice goes: the row stays on this PC as `resolved` / `dismissed`.
  Future<void> dismiss(List<String> ids, {required String memberId, required String at}) {
    return db.writeTransaction((DbTransaction tx) async {
      for (final String id in ids) {
        await tx.executeLocal(
          'UPDATE ${Tables.syncIssues} SET ${SyncIssuesCols.status} = ?, '
          '${SyncIssuesCols.resolution} = ?, ${SyncIssuesCols.resolvedBy} = ?, '
          '${SyncIssuesCols.resolvedAt} = ? WHERE id = ? AND ${SyncIssuesCols.status} = ?',
          <Object?>[statusResolved, resolutionDismissed, memberId, at, id, statusOpen],
        );
      }
    });
  }

  Future<void> markSent(String id, {required String at}) {
    return db.writeTransaction(
      (DbTransaction tx) => tx.executeLocal(
        'UPDATE ${Tables.syncIssues} SET ${SyncIssuesCols.status} = ?, '
        '${SyncIssuesCols.resolution} = ?, ${SyncIssuesCols.resolvedAt} = ? WHERE id = ?',
        <Object?>[statusResolved, resolutionSent, at, id],
      ),
    );
  }
}
