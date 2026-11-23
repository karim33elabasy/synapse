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
    return db.writeTransaction((DbTransaction tx) async {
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
          jsonEncode(_summary(first)),
          statusOpen,
          attempts,
        ],
      );
    });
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

  static const String _select =
      'SELECT i.id AS id, i.kind AS kind, i.reason_code AS reason_code, '
      'i.server_code AS server_code, i.entries AS entries, i.member_id AS member_id, '
      'i.made_at AS made_at, i.summary AS summary, i.status AS status, '
      "i.attempts AS attempts, COALESCE((CASE WHEN COALESCE(m.is_system, 0) = 1 THEN '${SystemMember.nameMarker}' ELSE m.display_name END), s.display_name) AS member_name "
      'FROM ${Tables.syncIssues} i '
      'LEFT JOIN ${Tables.members} m ON m.id = i.member_id '
      'LEFT JOIN ${Tables.memberSessions} s ON s.id = i.member_id ';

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
