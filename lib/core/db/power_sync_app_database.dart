import 'dart:convert';

import 'package:powersync/powersync.dart';
import 'package:sqlite3/common.dart' show ResultSet;
import 'package:sqlite_async/sqlite_async.dart' show SqliteWriteContext;
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/data/licence_write_guard.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/dev_tools.dart';

/// [AppDatabase] on PowerSync. Opened but never connected to a server in slice 001.
class PowerSyncAppDatabase implements AppDatabase {
  PowerSyncAppDatabase._(this._db, this._stamper, this._guard);

  final LicenceWriteGuard? _guard;

  final PowerSyncDatabase _db;

  /// The underlying PowerSync database: sync (connect, upload queue, status) is built on it in
  /// `core/sync`. Features never use it.
  PowerSyncDatabase get powerSync => _db;
  final RowStamper _stamper;

  /// Opens (or creates) the database file at [path].
  ///
  /// With [encryptionKey] the file is encrypted. A wrong key makes opening fail,
  /// which is reported as [StorageLockedException]; the file is never recreated.
  static Future<PowerSyncAppDatabase> open({
    required String path,
    required Schema schema,
    required CurrentIdentity identity,
    required ClockService clock,
    String? encryptionKey,
    LicenceWriteGuard? writeGuard,
  }) async {
    final PowerSyncDatabase db = PowerSyncDatabase(
      schema: schema,
      path: path,
      encryption: encryptionKey == null ? null : EncryptionOptions(key: encryptionKey),
    );
    try {
      await db.initialize();
      // A wrong key only shows up on the first read.
      await db.getAll('SELECT count(*) FROM sqlite_master');
    } catch (e) {
      try {
        await db.close();
      } catch (_) {}
      if (encryptionKey != null) {
        throw const StorageLockedException();
      }
      rethrowAsStorage(e);
    }
    return PowerSyncAppDatabase._(db, RowStamper(identity: identity, clock: clock), writeGuard);
  }

  @override
  Stream<List<DbRow>> watch(
    String sql, {
    List<Object?> parameters = const <Object?>[],
    Duration? throttle,
  }) {
    return _db
        .watch(sql, parameters: parameters, throttle: throttle ?? const Duration(milliseconds: 30))
        .map(
          (ResultSet r) => r.map((Map<String, Object?> e) => Map<String, Object?>.of(e)).toList(),
        )
        .handleError((Object e) => rethrowAsStorage(e));
  }

  @override
  Future<List<DbRow>> getAll(String sql, [List<Object?> parameters = const <Object?>[]]) async {
    try {
      final ResultSet r = await _db.getAll(sql, parameters);
      return r.map((Map<String, Object?> e) => Map<String, Object?>.of(e)).toList();
    } catch (e) {
      rethrowAsStorage(e);
    }
  }

  @override
  Future<DbRow?> getOptional(String sql, [List<Object?> parameters = const <Object?>[]]) async {
    try {
      final Map<String, Object?>? r = await _db.getOptional(sql, parameters);
      return r == null ? null : Map<String, Object?>.of(r);
    } catch (e) {
      rethrowAsStorage(e);
    }
  }

  @override
  Future<T> writeTransaction<T>(Future<T> Function(DbTransaction tx) action) async {
    try {
      return await _db.writeTransaction((SqliteWriteContext ctx) {
        return action(_PowerSyncTransaction(ctx, _stamper, _guard));
      });
    } catch (e) {
      rethrowAsStorage(e);
    }
  }

  static ConnectionStatus _status(SyncStatus s) => ConnectionStatus(
    connected: s.connected,
    downloading: s.downloading,
    uploading: s.uploading,
    hasSynced: s.hasSynced ?? false,
    lastSyncedAt: s.lastSyncedAt,
  );

  @override
  Stream<ConnectionStatus> watchConnection() async* {
    yield _status(_db.currentStatus);
    yield* _db.statusStream.map(_status);
  }

  @override
  Stream<int> watchPendingUploads() {
    return _db
        .watch('SELECT COUNT(*) AS n FROM ps_crud', triggerOnTables: const <String>{'ps_crud'})
        .map((ResultSet r) => (r.first['n'] as int?) ?? 0)
        .distinct();
  }

  @override
  Future<void> clearSyncedData() async {
    try {
      await _db.disconnectAndClear(clearLocal: false);
    } catch (e) {
      rethrowAsStorage(e);
    }
  }

  @override
  Future<void> close() => _db.close();
}

class _PowerSyncTransaction implements DbTransaction {
  _PowerSyncTransaction(this._ctx, this._stamper, this._guard);

  final LicenceWriteGuard? _guard;

  final SqliteWriteContext _ctx;
  final RowStamper _stamper;

  @override
  Future<List<DbRow>> getAll(String sql, [List<Object?> parameters = const <Object?>[]]) async {
    final ResultSet r = await _ctx.getAll(sql, parameters);
    return r.map((Map<String, Object?> e) => Map<String, Object?>.of(e)).toList();
  }

  @override
  Future<DbRow?> getOptional(String sql, [List<Object?> parameters = const <Object?>[]]) async {
    final Map<String, Object?>? r = await _ctx.getOptional(sql, parameters);
    return r == null ? null : Map<String, Object?>.of(r);
  }

  @override
  Future<String> insert(String table, DbRow row) async {
    _guard?.check(table);
    return _insert(table, row);
  }

  Future<String> _insert(String table, DbRow row) async {
    final DbRow full = _stamper.forInsertInto(table, row);
    final List<String> cols = full.keys.toList();
    final String sql =
        'INSERT INTO $table (${cols.join(', ')}) '
        'VALUES (${List<String>.filled(cols.length, '?').join(', ')})';
    await _ctx.execute(sql, cols.map((String c) => full[c]).toList());
    return full[CommonCols.id]! as String;
  }

  @override
  Future<void> update(String table, String id, DbRow changes) async {
    _guard?.check(table);
    final DbRow full = _stamper.forUpdateOf(table, changes);
    final List<String> cols = full.keys.toList();
    final String sql =
        'UPDATE $table SET ${cols.map((String c) => '$c = ?').join(', ')} '
        'WHERE ${CommonCols.id} = ?';
    await _ctx.execute(sql, <Object?>[...cols.map((String c) => full[c]), id]);
  }

  @override
  Future<void> insertMany(String table, List<DbRow> rows) async {
    if (rows.isEmpty) {
      return;
    }
    _guard?.check(table);
    final List<DbRow> full = rows.map((DbRow r) => _stamper.forInsertInto(table, r)).toList();
    final List<String> cols = full.first.keys.toList();
    final String sql =
        'INSERT INTO $table (${cols.join(', ')}) '
        'VALUES (${List<String>.filled(cols.length, '?').join(', ')})';
    await _ctx.executeBatch(
      sql,
      full.map((DbRow r) => cols.map((String c) => r[c]).toList()).toList(),
    );
  }

  @override
  Future<void> updateMany(String table, Map<String, DbRow> changes) async {
    if (changes.isEmpty) {
      return;
    }
    _guard?.check(table);
    List<String>? cols;
    final List<List<Object?>> params = <List<Object?>>[];
    for (final MapEntry<String, DbRow> e in changes.entries) {
      final DbRow full = _stamper.forUpdateOf(table, e.value);
      cols ??= full.keys.toList();
      params.add(<Object?>[...cols.map((String c) => full[c]), e.key]);
    }
    final String sql =
        'UPDATE $table SET ${cols!.map((String c) => '$c = ?').join(', ')} '
        'WHERE ${CommonCols.id} = ?';
    await _ctx.executeBatch(sql, params);
  }

  @override
  Future<void> insertEvent({
    required String contactId,
    required String typeKey,
    Map<String, Object?> data = const <String, Object?>{},
    String source = 'manual',
  }) async {
    final String now = _stamper.nowText();
    await _insert(Tables.events, <String, Object?>{
      'contact_id': contactId,
      'event_type_key': typeKey,
      'occurred_at': now,
      'branch_id': _stamper.identity.branchId,
      'actor_member_id': _stamper.identity.memberId,
      'data': jsonEncode(data),
      'source': source,
    });
  }

  @override
  Future<void> deleteEnded(String table, String id) async {
    if (!Tables.hardDeletable.contains(table)) {
      throw StateError('Rows of $table are never deleted');
    }
    _guard?.check(table);
    // An update that sets `_deleted` is how PowerSync records a delete with its `_metadata`, so the
    // upload knows which member removed the row.
    await _ctx.execute(
      'UPDATE $table SET _deleted = TRUE, ${RowStamper.metadataColumn} = ? '
      'WHERE ${CommonCols.id} = ?',
      <Object?>[_stamper.metadata(), id],
    );
  }

  @override
  Future<int> deleteDevOnly(String table, String where, List<Object?> parameters) async {
    if (!DevTools.enabled) {
      throw StateError('Deleting rows is only allowed in development tools');
    }
    final int before =
        (await _ctx.get('SELECT count(*) AS n FROM $table WHERE $where', parameters))['n']! as int;
    await _ctx.execute('DELETE FROM $table WHERE $where', parameters);
    return before;
  }

  @override
  Future<void> executeLocal(String sql, [List<Object?> parameters = const <Object?>[]]) async {
    await _ctx.execute(sql, parameters);
  }
}
