import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/expenses_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/files/clinic_storage.dart';
import 'package:synapse/core/files/leave_guard.dart';
import 'package:synapse/core/utils/app_logger.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:uuid/uuid.dart';

/// Files waiting to go up to the clinic's storage (specs/014 R7). A file is kept on this PC and a
/// row is written to the device-only `upload_queue`; nothing that records it ever waits for the
/// internet. While the PC is online the uploader sends what is due, retrying a failure after 1, 2,
/// 5, 10 and then every 30 minutes, and forgets the row and the local copy once the file is up.
class UploadQueue {
  UploadQueue({
    required this.db,
    required this.pool,
    required this.clock,
    required this.memberId,
    Future<Directory> Function()? directory,
    this.tick = const Duration(minutes: 1),
    bool? inMemory,
    ClinicStorage Function(SupabaseClient client)? storageFor,
  }) : _directory = directory ?? getApplicationSupportDirectory,
       _storageFor = storageFor ?? _r2,
       // The web build has no folder to keep a file in (specs/031 W-09): it is kept in memory until it goes up.
       inMemory = inMemory ?? kIsWeb;

  /// The clinic's storage for the member signed in on [client] (R2 through the Worker; owner rule).
  final ClinicStorage Function(SupabaseClient client) _storageFor;

  static final http.Client _http = http.Client();
  static ClinicStorage _r2(SupabaseClient c) => R2ClinicStorage(
    client: _http,
    token: () => c.auth.currentSession?.accessToken,
    timeout: uploadTimeout,
  );

  /// The legacy Supabase Storage bucket the clinic files were in before R2 (now read-only for members): a file
  /// saved there before the move is still read from it, and copied to R2 the first time it is opened.
  static const String clinicFiles = 'clinic-files';

  /// The wait after the 1st, 2nd, 3rd... failure; the last one repeats.
  static const List<Duration> backoff = <Duration>[
    Duration(minutes: 1),
    Duration(minutes: 2),
    Duration(minutes: 5),
    Duration(minutes: 10),
    Duration(minutes: 30),
  ];

  static const Duration uploadTimeout = Duration(seconds: 60);

  final AppDatabase db;
  final MemberSessionPool pool;
  final ClockService clock;

  /// The member who is unlocked now (whose sign-in sends the file), or null.
  final String? Function() memberId;

  /// How often due rows are looked at while online.
  final Duration tick;
  final Future<Directory> Function() _directory;

  /// Files are kept in memory (a path starting `mem:`), not in a folder: the web build.
  final bool inMemory;

  static const Uuid _uuid = Uuid();
  static const String memoryPrefix = 'mem:';
  static final Map<String, Uint8List> _memory = <String, Uint8List>{};

  /// The bytes of a kept file (in memory or on this PC), null when it is gone. Shows a file on every platform.
  static Future<Uint8List?> readKept(String path) async {
    if (path.startsWith(memoryPrefix)) {
      return _memory[path];
    }
    if (kIsWeb) {
      return null;
    }
    final File f = File(path);
    return f.existsSync() ? f.readAsBytes() : null;
  }

  /// Whether [path] is still there to read.
  static bool keptExists(String path) => path.startsWith(memoryPrefix)
      ? _memory.containsKey(path)
      : !kIsWeb && File(path).existsSync();

  StreamSubscription<ConnectionStatus>? _connection;
  StreamSubscription<bool>? _pending;
  Timer? _timer;
  bool _online = false;
  bool _running = false;

  /// Where a bill photo of an expense lives in the bucket. [localPath] is the kept file: a PDF keeps its
  /// ending, a picture is always a JPEG.
  static String expensePhotoPath(String orgId, String expenseId, {String? localPath}) =>
      '$orgId/expenses/$expenseId.${extensionOf(localPath)}';

  /// `pdf` or `png` for a kept file that ends so, else `jpg`.
  static String extensionOf(String? localPath) {
    final String p = (localPath ?? '').toLowerCase();
    return p.endsWith('.pdf') ? 'pdf' : (p.endsWith('.png') ? 'png' : 'jpg');
  }

  /// The wait before trying again after [attempts] failures.
  static Duration delayAfter(int attempts) => backoff[(attempts - 1).clamp(0, backoff.length - 1)];

  /// Keeps [bytes] in the app's folder on this PC and returns the file's path.
  Future<String> keep(Uint8List bytes, {String extension = 'jpg'}) async {
    if (inMemory) {
      final String key = '$memoryPrefix${_uuid.v4()}.$extension';
      _memory[key] = bytes;
      return key;
    }
    final Directory dir = Directory('${(await _directory()).path}${Platform.pathSeparator}uploads');
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    final File f = File('${dir.path}${Platform.pathSeparator}${_uuid.v4()}.$extension');
    await f.writeAsBytes(bytes, flush: true);
    return f.path;
  }

  /// Deletes a kept file that will not be sent after all (a photo removed before saving).
  Future<void> discard(String localPath) async {
    if (localPath.startsWith(memoryPrefix)) {
      _memory.remove(localPath);
      return;
    }
    try {
      final File f = File(localPath);
      if (f.existsSync()) {
        await f.delete();
      }
    } on Object {
      AppLogger.warn('upload queue: kept file not removed');
    }
  }

  /// Puts a kept file in line to go up as [path] in [bucket], for the row [entity]/[entityId].
  Future<void> enqueue({
    required String path,
    required String localPath,
    required String entity,
    required String entityId,
    String bucket = clinicFiles,
  }) async {
    final String now = clock.now().toUtc().toIso8601String();
    await db.writeTransaction(
      (DbTransaction tx) => enqueueIn(
        tx,
        path: path,
        localPath: localPath,
        entity: entity,
        entityId: entityId,
        bucket: bucket,
        now: now,
      ),
    );
    kick();
  }

  /// The queue row for a kept file, written inside the caller's transaction, so the row that names
  /// the file and its place in line are saved together or not at all (review C item 18: a crash
  /// between the two left `photo_path` pointing at nothing). Call [kick] after the commit.
  static Future<void> enqueueIn(
    DbTransaction tx, {
    required String path,
    required String localPath,
    required String entity,
    required String entityId,
    required String now,
    String bucket = clinicFiles,
  }) => tx.executeLocal(
    'INSERT INTO ${Tables.uploadQueue} (id, ${UploadQueueCols.bucket}, ${UploadQueueCols.path}, '
    '${UploadQueueCols.localPath}, ${UploadQueueCols.entity}, ${UploadQueueCols.entityId}, '
    '${UploadQueueCols.attempts}, ${UploadQueueCols.nextAt}, ${UploadQueueCols.createdAt}) '
    'VALUES (?, ?, ?, ?, ?, ?, 0, ?, ?)',
    <Object?>[_uuid.v4(), bucket, path, localPath, entity, entityId, now, now],
  );

  /// Sends what is due now when online (after a row was queued by [enqueueIn]).
  void kick() {
    if (_online) {
      unawaited(runDue());
    }
  }

  /// True while a file of [entityId] is still waiting to go up ("Photo waiting").
  Stream<bool> watchPending(String entityId) => db
      .watch(
        'SELECT COUNT(*) AS n FROM ${Tables.uploadQueue} WHERE ${UploadQueueCols.entityId} = ?',
        parameters: <Object?>[entityId],
      )
      .map((List<DbRow> rows) => rows.isNotEmpty && ((rows.first['n'] as num?) ?? 0) > 0);

  /// Where a file of [entityId] stands on this PC (review C item 18): tries so far and the last
  /// error, or null when nothing waits here (uploaded, or kept on another PC).
  Stream<({int attempts, String? error})?> watchState(String entityId) => db
      .watch(
        'SELECT ${UploadQueueCols.attempts} AS a, ${UploadQueueCols.lastError} AS e '
        'FROM ${Tables.uploadQueue} WHERE ${UploadQueueCols.entityId} = ? LIMIT 1',
        parameters: <Object?>[entityId],
      )
      .map(
        (List<DbRow> rows) => rows.isEmpty
            ? null
            : (
                attempts: (rows.first['a'] as num?)?.toInt() ?? 0,
                error: rows.first['e'] as String?,
              ),
      );

  /// The copy on this PC of a file of [entityId] that has not gone up yet, or null.
  Future<String?> localPathFor(String entityId) async {
    final DbRow? r = await db.getOptional(
      'SELECT ${UploadQueueCols.localPath} AS p FROM ${Tables.uploadQueue} '
      'WHERE ${UploadQueueCols.entityId} = ? LIMIT 1',
      <Object?>[entityId],
    );
    final String? p = r?['p'] as String?;
    return p != null && keptExists(p) ? p : null;
  }

  /// A link that opens the file for ten minutes; null when offline, signed out or not there yet.
  Future<String?> signedUrl(String path, {String bucket = clinicFiles}) async {
    final SupabaseClient? c = _client();
    if (c == null) {
      return null;
    }
    try {
      final String? url = await _storageFor(c).link(path);
      if (url != null) {
        return url;
      }
    } on ClinicStorageException catch (e) {
      if (e.isOffline) {
        return null;
      }
    }
    try {
      // Saved before the move to R2: the old bucket still opens it.
      return await c.storage
          .from(bucket)
          .createSignedUrl(path, 600)
          .timeout(const Duration(seconds: 10));
    } on Object {
      return null;
    }
  }

  /// The clinic's copy of a file (online): its bytes, or null when offline, signed out or not there.
  Future<Uint8List?> download(String path, {String bucket = clinicFiles}) async {
    final SupabaseClient? c = _client();
    if (c == null) {
      return null;
    }
    final ClinicStorage r2 = _storageFor(c);
    try {
      final Uint8List? b = await r2.get(path);
      if (b != null) {
        return b;
      }
    } on ClinicStorageException catch (e) {
      if (e.isOffline) {
        return null;
      }
    }
    try {
      // Saved before the move to R2: read from the old bucket and copied to R2 once (best effort).
      final Uint8List old = await c.storage
          .from(bucket)
          .download(path)
          .timeout(const Duration(seconds: 30));
      unawaited(r2.put(path, old).catchError((Object _) {}));
      return old;
    } on Object {
      return null;
    }
  }

  /// How much of the clinic's storage is used and its limit, in bytes (online); null when it cannot be read.
  Future<({int used, int limit})?> storageUsage(String orgId) async {
    final SupabaseClient? c = _client();
    if (c == null) {
      return null;
    }
    try {
      final Object? usage = await c
          .rpc<Object?>('org_storage_usage', params: <String, dynamic>{'p_org': orgId})
          .timeout(const Duration(seconds: 10));
      if (usage is Map && usage['total'] is num && usage['limit'] is num) {
        return (used: (usage['total'] as num).toInt(), limit: (usage['limit'] as num).toInt());
      }
    } on Object {
      AppLogger.warn('upload queue: storage count not read');
    }
    return null;
  }

  SupabaseClient? _client() {
    final String? me = memberId();
    final SupabaseClient? mine = me == null ? null : pool.clientFor(me);
    if (mine != null) {
      return mine;
    }
    for (final String id in pool.memberIds) {
      final SupabaseClient? c = pool.clientFor(id);
      if (c != null) {
        return c;
      }
    }
    return null;
  }

  /// Follows the sync connection: works while it is connected. Called once sync has started.
  void start() {
    if (_connection != null) {
      return;
    }
    // Web: the browser warns before the tab is closed while a file still waits to go up (kept in memory only).
    if (inMemory) {
      _pending = db
          .watch('SELECT COUNT(*) AS n FROM ${Tables.uploadQueue}')
          .map((List<DbRow> rows) => rows.isNotEmpty && ((rows.first['n'] as num?) ?? 0) > 0)
          .listen((bool p) => LeaveGuard.set(pending: p));
    }
    _connection = db.watchConnection().listen((ConnectionStatus s) {
      final bool was = _online;
      _online = s.connected;
      if (_online && !was) {
        unawaited(runDue());
      }
    });
    _timer = Timer.periodic(tick, (_) {
      if (_online) {
        unawaited(runDue());
      }
    });
  }

  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    await _connection?.cancel();
    _connection = null;
    await _pending?.cancel();
    _pending = null;
    LeaveGuard.set(pending: false);
    _online = false;
  }

  /// Sends every row whose time has come, one after the other. Returns how many went up.
  Future<int> runDue() async {
    if (_running) {
      return 0;
    }
    _running = true;
    int sent = 0;
    try {
      final DateTime now = clock.now().toUtc();
      final List<DbRow> rows = await db.getAll(
        'SELECT * FROM ${Tables.uploadQueue} ORDER BY ${UploadQueueCols.createdAt}',
      );
      for (final DbRow r in rows) {
        final DateTime? due = DateTime.tryParse((r[UploadQueueCols.nextAt] as String?) ?? '');
        if (due != null && due.isAfter(now)) {
          continue;
        }
        if (await _send(r)) {
          sent++;
        }
      }
    } on Object catch (e) {
      AppLogger.error('upload queue run failed', e.runtimeType);
    } finally {
      _running = false;
    }
    return sent;
  }

  Future<bool> _send(DbRow r) async {
    final String id = r['id']! as String;
    final String localPath = (r[UploadQueueCols.localPath] as String?) ?? '';
    final Uint8List? kept = localPath.isEmpty ? null : await readKept(localPath);
    if (kept == null) {
      // Nothing left to send: the copy on this PC is gone for good.
      AppLogger.warn('upload queue: local file missing, row dropped');
      await _forget(id, null);
      return false;
    }
    final SupabaseClient? client = _client();
    if (client == null) {
      return false;
    }
    try {
      await _storageFor(client).put(r[UploadQueueCols.path]! as String, kept);
    } on ClinicStorageException catch (e) {
      await _failed(r, await _errorOf(client, r, e));
      return false;
    } on Object catch (e) {
      await _failed(r, e.runtimeType.toString());
      return false;
    }
    await _forget(id, localPath);
    return true;
  }

  /// The stored error of a refused upload: `quota:<MB>` when the clinic's storage is full (the server's own
  /// count `org_storage_usage` gives the limit), else `storage <status> <code>`.
  Future<String> _errorOf(SupabaseClient client, DbRow r, ClinicStorageException e) async {
    if (!e.isQuota) {
      return 'storage ${e.status} ${e.code}';
    }
    try {
      final String org = ((r[UploadQueueCols.path] as String?) ?? '').split('/').first;
      final Object? usage = await client
          .rpc<Object?>('org_storage_usage', params: <String, dynamic>{'p_org': org})
          .timeout(const Duration(seconds: 10));
      final num? limit = usage is Map ? usage['limit'] as num? : null;
      if (limit != null) {
        return '$quotaError:${limit ~/ (1024 * 1024)}';
      }
    } on Object catch (_) {
      AppLogger.warn('upload queue: storage count not read');
    }
    return quotaError;
  }

  /// [UploadQueueCols.lastError] of a file refused because the clinic's storage is full (`quota` or `quota:<MB>`).
  static const String quotaError = 'quota';

  /// The clinic's limit in MB when [error] is a full-storage refusal (100 when the count was not read), else null.
  static int? quotaMegabytes(String? error) {
    if (error == null || !error.startsWith(quotaError)) {
      return null;
    }
    return int.tryParse(error.split(':').last) ?? 100;
  }

  Future<void> _failed(DbRow r, String error) async {
    final int attempts = ((r[UploadQueueCols.attempts] as num?)?.toInt() ?? 0) + 1;
    final String next = clock.now().toUtc().add(delayAfter(attempts)).toIso8601String();
    await db.writeTransaction(
      (DbTransaction tx) => tx.executeLocal(
        'UPDATE ${Tables.uploadQueue} SET ${UploadQueueCols.attempts} = ?, ${UploadQueueCols.lastError} = ?, '
        '${UploadQueueCols.nextAt} = ? WHERE id = ?',
        <Object?>[attempts, error, next, r['id']],
      ),
    );
  }

  Future<void> _forget(String id, String? localPath) async {
    await db.writeTransaction(
      (DbTransaction tx) =>
          tx.executeLocal('DELETE FROM ${Tables.uploadQueue} WHERE id = ?', <Object?>[id]),
    );
    if (localPath == null) {
      return;
    }
    if (localPath.startsWith(memoryPrefix)) {
      _memory.remove(localPath);
      return;
    }
    try {
      final File file = File(localPath);
      if (file.existsSync()) {
        await file.delete();
      }
    } on Object {
      AppLogger.warn('upload queue: local copy not removed');
    }
  }
}
