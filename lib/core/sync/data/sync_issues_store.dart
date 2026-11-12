import 'dart:convert';

import 'package:powersync/powersync.dart' show CrudEntry;
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/sync_issues_cols.dart';
import 'package:synapse/core/db/tables.dart';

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
}
