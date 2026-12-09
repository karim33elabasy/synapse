import 'dart:typed_data';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/expenses_cols.dart';
import 'package:synapse/core/db/cols/patient_file_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/files/upload_queue.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/dental_scope.dart';
import 'package:synapse/features/patient_files/domain/patient_file.dart';
import 'package:synapse/features/patients/data/datasources/contact_roots_sql.dart';
import 'package:uuid/uuid.dart';

/// Patient files on this PC (specs/031 W-12): the row is written at once (offline), the file goes up through the
/// upload queue when there is a connection, and both reach the other PCs on their own.
class PatientFilesDatasource {
  const PatientFilesDatasource({
    required this.db,
    required this.identity,
    required this.clock,
    required this.uploads,
  });

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;
  final UploadQueue uploads;

  static const Uuid _uuid = Uuid();

  static const String _files = 'f';

  /// The files of a person (and of whoever was merged into them), newest first. [PatientFile.waiting] while the
  /// file is still on this PC.
  Stream<List<PatientFile>> watch(String contactId) {
    return db
        .watch(
          'SELECT $_files.*, m.display_name AS by_name, '
          '(SELECT COUNT(*) FROM ${Tables.uploadQueue} q WHERE q.${UploadQueueCols.entityId} = $_files.id) '
          'AS waiting_n '
          'FROM ${Tables.patientFiles} $_files LEFT JOIN ${Tables.members} m ON m.id = $_files.created_by '
          'WHERE $_files.${CommonCols.deletedAt} IS NULL AND $_files.${PatientFilesCols.contactId} IN '
          '(${ContactRoot.ids}) '
          'ORDER BY COALESCE($_files.${PatientFilesCols.takenAt}, substr($_files.created_at, 1, 10)) DESC, '
          '$_files.created_at DESC',
          parameters: <Object?>[contactId],
        )
        .map(filesOf);
  }

  /// How many files a person has (for the card and the section title).
  Stream<int> watchCount(String contactId) {
    return db
        .watch(
          'SELECT COUNT(*) AS n FROM ${Tables.patientFiles} WHERE ${CommonCols.deletedAt} IS NULL '
          'AND ${PatientFilesCols.contactId} IN (${ContactRoot.ids})',
          parameters: <Object?>[contactId],
        )
        .map((List<DbRow> rows) => rows.isEmpty ? 0 : _int(rows.first['n']));
  }

  static int _int(Object? v) => v is int ? v : (v is num ? v.toInt() : 0);

  static List<PatientFile> filesOf(List<DbRow> rows) => <PatientFile>[
    for (final DbRow r in rows)
      PatientFile(
        id: r[CommonCols.id]! as String,
        contactId: r[PatientFilesCols.contactId]! as String,
        kind: PatientFileKind.fromValue(r[PatientFilesCols.kind] as String?),
        title: (r[PatientFilesCols.title] as String?) ?? '',
        takenAt: r[PatientFilesCols.takenAt] as String?,
        teeth: r[PatientFilesCols.teeth] as String?,
        visitId: r[PatientFilesCols.visitId] as String?,
        planId: r[PatientFilesCols.planId] as String?,
        phase: PatientFilePhase.fromValue(r[PatientFilesCols.phase] as String?),
        pairOf: r[PatientFilesCols.pairOf] as String?,
        mime: (r[PatientFilesCols.mime] as String?) ?? 'image/jpeg',
        sizeBytes: _int(r[PatientFilesCols.sizeBytes]),
        storageKey: (r[PatientFilesCols.storageKey] as String?) ?? '',
        createdAt: (r[CommonCols.createdAt] as String?) ?? '',
        uploadedBy: r['by_name'] as String?,
        waiting: _int(r['waiting_n']) > 0,
      ),
  ];

  /// Keeps the (already compressed) file, writes its row and puts it in the upload line, in one transaction.
  /// Returns the new file's id.
  Future<String> add({
    required String contactId,
    required Uint8List bytes,
    required String extension,
    required String mime,
    required PatientFileKind kind,
    required String title,
    String? takenAt,
    String? teeth,
    String? planId,
    String? visitId,
    PatientFilePhase? phase,
    String? pairOf,
  }) async {
    final String id = _uuid.v4();
    final String key = PatientFileRules.storageKey(identity.orgId, contactId, id, extension);
    final String kept = await uploads.keep(bytes, extension: extension);
    final String now = clock.now().toUtc().toIso8601String();
    await db.writeTransaction((DbTransaction tx) async {
      await tx.insert(Tables.patientFiles, <String, Object?>{
        CommonCols.id: id,
        PatientFilesCols.branchId: identity.branchId,
        PatientFilesCols.contactId: contactId,
        PatientFilesCols.kind: kind.value,
        PatientFilesCols.title: PatientFileRules.tidyTitle(title),
        PatientFilesCols.takenAt: takenAt,
        PatientFilesCols.teeth: teeth == null || teeth.isEmpty ? null : teeth,
        PatientFilesCols.planId: planId,
        PatientFilesCols.visitId: visitId,
        PatientFilesCols.phase: phase?.value,
        PatientFilesCols.pairOf: pairOf,
        PatientFilesCols.sizeBytes: bytes.length,
        PatientFilesCols.mime: mime,
        PatientFilesCols.storageKey: key,
      });
      await UploadQueue.enqueueIn(
        tx,
        path: key,
        localPath: kept,
        entity: Tables.patientFiles,
        entityId: id,
        now: now,
      );
    });
    uploads.kick();
    return id;
  }

  /// Takes the file off the patient's page (a soft delete: the row stays, with who and when).
  Future<void> remove(String id) => db.writeTransaction(
    (DbTransaction tx) => tx.update(Tables.patientFiles, id, <String, Object?>{
      CommonCols.deletedAt: clock.now().toUtc().toIso8601String(),
    }),
  );

  /// Changes the words and the link of a file (never the file itself).
  Future<void> edit(
    String id, {
    required PatientFileKind kind,
    required String title,
    String? takenAt,
    String? teeth,
    String? planId,
    PatientFilePhase? phase,
    String? pairOf,
  }) => db.writeTransaction(
    (DbTransaction tx) => tx.update(Tables.patientFiles, id, <String, Object?>{
      PatientFilesCols.kind: kind.value,
      PatientFilesCols.title: PatientFileRules.tidyTitle(title),
      PatientFilesCols.takenAt: takenAt,
      PatientFilesCols.teeth: teeth == null || teeth.isEmpty ? null : teeth,
      PatientFilesCols.planId: planId,
      PatientFilesCols.phase: phase?.value,
      PatientFilesCols.pairOf: pairOf,
    }),
  );

  /// The person's treatment plans, to link a file to one.
  Future<List<({String id, String title})>> plans(String contactId) async {
    final List<DbRow> rows = await db.getAll(
      'SELECT id, title FROM ${Tables.treatmentPlans} WHERE ${CommonCols.deletedAt} IS NULL '
      'AND contact_id IN (${ContactRoot.ids}) ORDER BY proposed_at DESC',
      <Object?>[contactId],
    );
    return <({String id, String title})>[
      for (final DbRow r in rows) (id: r['id']! as String, title: (r['title'] as String?) ?? ''),
    ];
  }

  /// A file's bytes: the copy still on this PC, else the clinic's copy (online). Null when neither is there.
  Future<Uint8List?> bytesOf(PatientFile f) async {
    final String? local = await uploads.localPathFor(f.id);
    if (local != null) {
      final Uint8List? b = await UploadQueue.readKept(local);
      if (b != null) {
        return b;
      }
    }
    return uploads.download(f.storageKey);
  }

  /// The copy of a file still waiting on this PC, or null.
  Future<Uint8List?> localBytes(String fileId) async {
    final String? p = await uploads.localPathFor(fileId);
    return p == null ? null : UploadQueue.readKept(p);
  }

  /// A short-lived link to the clinic's copy (online), or null.
  Future<String?> linkOf(PatientFile f) async {
    final ({String url, DateTime at})? hit = _links[f.storageKey];
    final DateTime now = clock.now();
    if (hit != null && now.difference(hit.at) < const Duration(minutes: 8)) {
      return hit.url;
    }
    final String? url = await uploads.signedUrl(f.storageKey);
    if (url != null) {
      _links[f.storageKey] = (url: url, at: now);
    }
    return url;
  }

  /// Links stay good for ten minutes: a picture shown again soon reuses its link.
  static final Map<String, ({String url, DateTime at})> _links =
      <String, ({String url, DateTime at})>{};

  /// Whether teeth make sense in this clinic (a dental clinic or a dentistry specialty).
  Future<bool> teethMakeSense() async => (await DentalScope.load(db)).any;

  /// How full the clinic's storage is (online): used and limit in bytes, or null when it cannot be read now.
  Future<({int used, int limit})?> storage() => uploads.storageUsage(identity.orgId);
}
