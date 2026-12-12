import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/files/image_compress.dart';
import 'package:synapse/core/utils/app_logger.dart';
import 'package:synapse/features/patient_files/data/patient_files_datasource.dart';
import 'package:synapse/features/patient_files/domain/patient_file.dart';

class PatientFilesState {
  const PatientFilesState({
    this.files = const <PatientFile>[],
    this.loading = true,
    this.filter,
    this.used,
    this.limit,
  });

  final List<PatientFile> files;
  final bool loading;

  /// Only this kind is shown; null shows all.
  final PatientFileKind? filter;

  /// The clinic's storage in bytes, when it could be read (online).
  final int? used;
  final int? limit;

  List<PatientFile> get shown =>
      filter == null ? files : files.where((PatientFile f) => f.kind == filter).toList();

  List<PhotoPair> get pairs => PatientFileRules.pairs(files);

  StorageLevel get storageLevel => used == null || limit == null
      ? StorageLevel.ok
      : PatientFileRules.storageLevel(used!, limit!);

  PatientFilesState copyWith({
    List<PatientFile>? files,
    bool? loading,
    PatientFileKind? filter,
    bool clearFilter = false,
    int? used,
    int? limit,
  }) => PatientFilesState(
    files: files ?? this.files,
    loading: loading ?? this.loading,
    filter: clearFilter ? null : (filter ?? this.filter),
    used: used ?? this.used,
    limit: limit ?? this.limit,
  );
}

/// Why a file was not added (the screen says it in words).
enum AddFileProblem { notSupported, tooLarge, storageFull, failed }

/// The files of one person (specs/031 W-12), live from this PC.
class PatientFilesCubit extends Cubit<PatientFilesState> {
  PatientFilesCubit({required this.source}) : super(const PatientFilesState());

  final PatientFilesDatasource source;
  StreamSubscription<List<PatientFile>>? _sub;
  String? _contactId;

  String? get contactId => _contactId;

  void watch(String contactId) {
    if (_contactId == contactId) {
      return;
    }
    _contactId = contactId;
    unawaited(_sub?.cancel());
    _sub = source.watch(contactId).listen((List<PatientFile> f) {
      if (!isClosed) {
        emit(state.copyWith(files: f, loading: false));
      }
    });
    unawaited(refreshStorage());
  }

  void setFilter(PatientFileKind? kind) =>
      emit(kind == null ? state.copyWith(clearFilter: true) : state.copyWith(filter: kind));

  /// Reads how full the clinic's storage is (online only); the banner shows near the limit.
  Future<void> refreshStorage() async {
    final ({int used, int limit})? s = await source.storage();
    if (s != null && !isClosed) {
      emit(state.copyWith(used: s.used, limit: s.limit));
    }
  }

  /// Makes [raw] smaller (a picture) or keeps it (a PDF), then saves it for the person. Null when it went through.
  Future<AddFileProblem?> add({
    required Uint8List raw,
    required PatientFileKind kind,
    required String title,
    String? takenAt,
    String? teeth,
    String? planId,
    String? visitId,
    PatientFilePhase? phase,
    String? pairOf,
  }) async {
    final String? contact = _contactId;
    if (contact == null) {
      return AddFileProblem.failed;
    }
    final CompressResult r = await ImageCompress.run(raw, profile: CompressProfile.clinical);
    final Uint8List? ready = r.bytes;
    if (ready == null) {
      return r.problem == CompressProblem.tooLarge
          ? AddFileProblem.tooLarge
          : AddFileProblem.notSupported;
    }
    final int? used = state.used;
    final int? limit = state.limit;
    if (used != null && limit != null && !PatientFileRules.fits(used, limit, ready.length)) {
      return AddFileProblem.storageFull;
    }
    try {
      await source.add(
        contactId: contact,
        bytes: ready,
        extension: r.extension,
        mime: r.contentType,
        kind: kind,
        title: title,
        takenAt: takenAt,
        teeth: teeth,
        planId: planId,
        visitId: visitId,
        phase: phase,
        pairOf: pairOf,
      );
      return null;
    } on Object catch (e) {
      AppLogger.warn('patient file not saved (${e.runtimeType})');
      return AddFileProblem.failed;
    }
  }

  Future<bool> remove(String id) async {
    try {
      await source.remove(id);
      return true;
    } on Object catch (e) {
      AppLogger.warn('patient file not removed (${e.runtimeType})');
      return false;
    }
  }

  Future<bool> edit(
    String id, {
    required PatientFileKind kind,
    required String title,
    String? takenAt,
    String? teeth,
    String? planId,
    PatientFilePhase? phase,
    String? pairOf,
  }) async {
    try {
      await source.edit(
        id,
        kind: kind,
        title: title,
        takenAt: takenAt,
        teeth: teeth,
        planId: planId,
        phase: phase,
        pairOf: pairOf,
      );
      return true;
    } on Object catch (e) {
      AppLogger.warn('patient file not changed (${e.runtimeType})');
      return false;
    }
  }

  Future<List<({String id, String title})>> plans() => _contactId == null
      ? Future<List<({String id, String title})>>.value(const [])
      : source.plans(_contactId!);

  Future<Uint8List?> localBytes(String fileId) => source.localBytes(fileId);
  Future<bool> teethMakeSense() => source.teethMakeSense();

  Future<Uint8List?> bytesOf(PatientFile f) => source.bytesOf(f);
  Future<String?> linkOf(PatientFile f) => source.linkOf(f);

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
