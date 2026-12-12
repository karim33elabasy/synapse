import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:uuid/uuid.dart';

typedef DbRow = Map<String, Object?>;

/// How this PC stands with the clinic's server (the sync connection), without exposing the
/// sync library to features.
class ConnectionStatus {
  const ConnectionStatus({
    this.connected = false,
    this.downloading = false,
    this.uploading = false,
    this.hasSynced = false,
    this.lastSyncedAt,
  });

  final bool connected;
  final bool downloading;
  final bool uploading;

  /// The first full download of the clinic's data has completed on this PC.
  final bool hasSynced;
  final DateTime? lastSyncedAt;
}

/// What a feature may do with the local database.
///
/// There is deliberately no delete: rows are soft-deleted with `deleted_at`,
/// and money tables are insert-only (constitution, Principle III).
abstract class AppDatabase {
  /// Live query: emits now and again whenever one of the tables it reads changes.
  /// Re-runs [sql] when a table it reads changes. Changes within [throttle] of the last run are coalesced into one
  /// run at the end of it (the first run is immediate); `null` keeps the engine's default (30 ms).
  Stream<List<DbRow>> watch(
    String sql, {
    List<Object?> parameters = const <Object?>[],
    Duration? throttle,
  });

  Future<List<DbRow>> getAll(String sql, [List<Object?> parameters = const <Object?>[]]);

  Future<DbRow?> getOptional(String sql, [List<Object?> parameters = const <Object?>[]]);

  /// The sync connection, live: connected or not, downloading, uploading, last synced.
  Stream<ConnectionStatus> watchConnection();

  /// How many local changes have not been sent to the server yet, live.
  Stream<int> watchPendingUploads();

  /// Everything the action writes is saved together or not at all.
  Future<T> writeTransaction<T>(Future<T> Function(DbTransaction tx) action);

  /// Removes every synced row and every waiting upload, keeping the device-only tables.
  /// Used once, when a PC is registered, to drop practice data (research R15). Never use it
  /// for real data.
  Future<void> clearSyncedData();

  Future<void> close();
}

/// Writes inside one transaction. Stamps are added here so no feature can forget them.
abstract class DbTransaction {
  Future<List<DbRow>> getAll(String sql, [List<Object?> parameters = const <Object?>[]]);

  Future<DbRow?> getOptional(String sql, [List<Object?> parameters = const <Object?>[]]);

  /// Inserts [row] with `id` (made here when missing), `org_id`, `created_*`, `updated_*`
  /// and `device_id`. Returns the id.
  Future<String> insert(String table, DbRow row);

  /// Changes columns of one row and refreshes `updated_at`, `updated_by`, `device_id`.
  /// Cannot change `id`, `org_id`, `created_at` or `created_by`.
  Future<void> update(String table, String id, DbRow changes);

  /// Inserts many rows of one table with one prepared statement run per row inside a single call
  /// (no round trip per row). Every row is stamped like [insert]; all rows must have the same columns.
  Future<void> insertMany(String table, List<DbRow> rows);

  /// Applies [changes] to many rows (`id` -> changed columns) like [update], prepared once.
  /// Every entry must change the same columns.
  Future<void> updateMany(String table, Map<String, DbRow> changes);

  /// Appends one history row for a patient (or other contact).
  Future<void> insertEvent({
    required String contactId,
    required String typeKey,
    Map<String, Object?> data = const <String, Object?>{},
    String source = 'manual',
  });

  /// Removes one active row of a table whose rows are deleted when they end ([Tables.hardDeletable],
  /// today only `contact_tags`, data-model.md). The change uploads as a delete carrying who made it.
  /// Throws for any other table.
  Future<void> deleteEnded(String table, String id);

  /// Removes rows. Development tools only (sample data): throws when dev tools are off.
  /// Real data is never deleted; use `deleted_at`.
  Future<int> deleteDevOnly(String table, String where, List<Object?> parameters);

  /// Raw statement for device-only tables (counters, settings). Never for synced tables.
  Future<void> executeLocal(String sql, [List<Object?> parameters = const <Object?>[]]);
}

/// Shared stamping rules, used by the real database and by test doubles.
class RowStamper {
  RowStamper({required this.identity, required this.clock});

  final CurrentIdentity identity;
  final ClockService clock;

  static const Uuid _uuid = Uuid();

  static const Set<String> _protected = <String>{
    CommonCols.id,
    CommonCols.orgId,
    CommonCols.createdAt,
    CommonCols.createdBy,
  };

  String newId() => _uuid.v4();

  String nowText() => clock.now().toUtc().toIso8601String();

  /// The hidden `_metadata` column PowerSync reports with each upload entry (research R4):
  /// who made the change and when, so the connector sends it with that member's session.
  static const String metadataColumn = '_metadata';

  String metadata() => jsonEncode(<String, String>{'m': identity.memberId, 't': nowText()});

  DbRow _withMetadata(String table, DbRow row) => Tables.withMetadata.contains(table)
      ? <String, Object?>{...row, metadataColumn: metadata()}
      : row;

  /// [forInsert] for [table]: adds `_metadata` on synced tables that track it.
  DbRow forInsertInto(String table, DbRow row) => _withMetadata(table, forInsert(row));

  /// [forUpdate] for [table]: adds `_metadata` on synced tables that track it.
  DbRow forUpdateOf(String table, DbRow changes) => _withMetadata(table, forUpdate(changes));

  DbRow forInsert(DbRow row) {
    final String now = nowText();
    return <String, Object?>{
      ...row,
      CommonCols.id: row[CommonCols.id] ?? newId(),
      CommonCols.orgId: identity.orgId,
      CommonCols.createdAt: now,
      CommonCols.updatedAt: now,
      CommonCols.createdBy: identity.memberId,
      CommonCols.updatedBy: identity.memberId,
      CommonCols.deviceId: identity.deviceId,
    };
  }

  DbRow forUpdate(DbRow changes) {
    for (final String key in changes.keys) {
      if (_protected.contains(key)) {
        throw StateError('Column $key cannot be changed');
      }
    }
    return <String, Object?>{
      ...changes,
      CommonCols.updatedAt: nowText(),
      CommonCols.updatedBy: identity.memberId,
      CommonCols.deviceId: identity.deviceId,
    };
  }
}

/// Wraps unexpected errors so only the type reaches logs and failures.
Never rethrowAsStorage(Object error) {
  // A rule refusal thrown inside a transaction (a Failure) keeps its own identity and message.
  if (error is Failure) {
    throw error;
  }
  if (error is AppException) {
    throw error;
  }
  throw StorageException(error.runtimeType.toString());
}
