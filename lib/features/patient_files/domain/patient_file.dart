import 'package:equatable/equatable.dart';
import 'package:synapse/core/files/image_compress.dart';

/// What a file of a patient is (specs/031 W-12).
enum PatientFileKind {
  xray('xray'),
  photo('photo'),
  consent('consent'),
  lab('lab'),
  referral('referral'),
  other('other');

  const PatientFileKind(this.value);

  final String value;

  static PatientFileKind fromValue(String? v) =>
      PatientFileKind.values.firstWhere((PatientFileKind k) => k.value == v, orElse: () => other);
}

/// A photo of a pair: taken before or after the treatment.
enum PatientFilePhase {
  before('before'),
  after('after');

  const PatientFilePhase(this.value);

  final String value;

  static PatientFilePhase? fromValue(String? v) {
    for (final PatientFilePhase p in PatientFilePhase.values) {
      if (p.value == v) {
        return p;
      }
    }
    return null;
  }
}

/// One file of a patient as every PC knows it. The file itself is in the clinic's storage under [storageKey].
class PatientFile extends Equatable {
  const PatientFile({
    required this.id,
    required this.contactId,
    required this.kind,
    required this.title,
    required this.mime,
    required this.sizeBytes,
    required this.storageKey,
    required this.createdAt,
    this.takenAt,
    this.teeth,
    this.visitId,
    this.planId,
    this.phase,
    this.pairOf,
    this.uploadedBy,
    this.waiting = false,
  });

  final String id;
  final String contactId;
  final PatientFileKind kind;
  final String title;

  /// `YYYY-MM-DD`.
  final String? takenAt;
  final String? teeth;
  final String? visitId;
  final String? planId;
  final PatientFilePhase? phase;

  /// On an "after" photo: the "before" it is paired with.
  final String? pairOf;
  final String mime;
  final int sizeBytes;
  final String storageKey;
  final String createdAt;

  /// The name of who added it.
  final String? uploadedBy;

  /// Still on this PC, not in the clinic's storage yet.
  final bool waiting;

  bool get isImage => mime.startsWith('image/');
  bool get isPdf => mime == ImageCompress.pdf;

  /// The day that counts on the timeline and in the list: the day it was taken, else the day it was added.
  String get day =>
      takenAt ?? createdAt.substring(0, createdAt.length < 10 ? createdAt.length : 10);

  /// A file name for saving: the title, safe on every system, with the right ending.
  String get fileName {
    final String safe = title.replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_');
    final String ext = isPdf ? 'pdf' : (mime == ImageCompress.png ? 'png' : 'jpg');
    return '${safe.isEmpty ? 'file' : safe}.$ext';
  }

  @override
  List<Object?> get props => <Object?>[
    id,
    contactId,
    kind,
    title,
    takenAt,
    teeth,
    visitId,
    planId,
    phase,
    pairOf,
    mime,
    sizeBytes,
    storageKey,
    createdAt,
    uploadedBy,
    waiting,
  ];
}

/// A before photo and the after photo paired with it.
class PhotoPair extends Equatable {
  const PhotoPair({required this.before, required this.after});

  final PatientFile before;
  final PatientFile after;

  @override
  List<Object?> get props => <Object?>[before, after];
}

/// The rules of patient files that need no database (tested on their own).
abstract class PatientFileRules {
  /// Where the file lives in the bucket: `<org>/patients/<contact>/<file id>.<ext>`.
  static String storageKey(String orgId, String contactId, String fileId, String extension) =>
      '$orgId/patients/$contactId/$fileId.$extension';

  /// The file's title when the person typed none: the kind's name is added by the screen, so this only tidies
  /// what was typed (spaces, length).
  static String tidyTitle(String raw) {
    final String t = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    return t.length > 120 ? t.substring(0, 120) : t;
  }

  /// The before / after pairs: each "after" photo that names a "before" still in the list, newest first.
  static List<PhotoPair> pairs(List<PatientFile> files) {
    final Map<String, PatientFile> byId = <String, PatientFile>{
      for (final PatientFile f in files) f.id: f,
    };
    final List<PhotoPair> out = <PhotoPair>[];
    for (final PatientFile f in files) {
      final PatientFile? b = f.pairOf == null ? null : byId[f.pairOf];
      if (f.phase == PatientFilePhase.after && b != null && b.phase == PatientFilePhase.before) {
        out.add(PhotoPair(before: b, after: f));
      }
    }
    return out;
  }

  /// How full the clinic's storage is.
  static StorageLevel storageLevel(int used, int limit) {
    if (limit <= 0) {
      return StorageLevel.ok;
    }
    if (used >= limit) {
      return StorageLevel.full;
    }
    return used * 100 >= limit * 80 ? StorageLevel.near : StorageLevel.ok;
  }

  /// Whether [bytes] more still fit in the clinic's storage (the server refuses a file past the limit).
  static bool fits(int used, int limit, int bytes) => limit <= 0 || used + bytes <= limit;
}

/// `near` from 80 % of the clinic's storage, `full` at the limit.
enum StorageLevel { ok, near, full }
