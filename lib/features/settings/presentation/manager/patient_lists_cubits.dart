import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/features/patients/domain/entities/patient_flag.dart';
import 'package:synapse/features/patients/domain/entities/payer.dart';
import 'package:synapse/features/patients/domain/usecases/profile_usecases.dart';

/// Settings > Payers: every payer, switched-off ones included, live.
class PayersAdminCubit extends StreamCubit<List<Payer>> {
  PayersAdminCubit({
    required this.watchAllPayersUsecase,
    required this.savePayerUsecase,
    required this.payerUseUsecase,
  });

  final WatchAllPayersUsecase watchAllPayersUsecase;
  final SavePayerUsecase savePayerUsecase;
  final PayerUseUsecase payerUseUsecase;

  void watch() => listenTo(watchAllPayersUsecase(params: const NoParams()));

  /// Null when saved, otherwise the failure to show.
  Future<Failure?> save(SavePayerParams params) async {
    final Either<Failure, Payer> r = await savePayerUsecase(params: params);
    return r.fold((Failure f) => f, (Payer _) => null);
  }

  /// How many patients use this payer (0 when it cannot be read).
  Future<int> use(String id) async {
    final Either<Failure, int> r = await payerUseUsecase(params: id);
    return r.getOrElse(() => 0);
  }
}

/// Settings > Patient flags: every flag, switched-off ones included, live.
class FlagsAdminCubit extends StreamCubit<List<PatientFlag>> {
  FlagsAdminCubit({
    required this.watchAllFlagsUsecase,
    required this.saveFlagUsecase,
    required this.flagUseUsecase,
  });

  final WatchAllFlagsUsecase watchAllFlagsUsecase;
  final SaveFlagUsecase saveFlagUsecase;
  final FlagUseUsecase flagUseUsecase;

  void watch() => listenTo(watchAllFlagsUsecase(params: const NoParams()));

  Future<Failure?> save(SaveFlagParams params) async {
    final Either<Failure, PatientFlag> r = await saveFlagUsecase(params: params);
    return r.fold((Failure f) => f, (PatientFlag _) => null);
  }

  Future<int> use(String id) async {
    final Either<Failure, int> r = await flagUseUsecase(params: id);
    return r.getOrElse(() => 0);
  }

  /// Moves the flag at [from] to [to] and rewrites `sort` for the ones that changed.
  Future<Failure?> reorder(List<PatientFlag> flags, int from, int to) async {
    final List<PatientFlag> next = List<PatientFlag>.of(flags);
    final PatientFlag moved = next.removeAt(from);
    next.insert(to, moved);
    for (int i = 0; i < next.length; i++) {
      if (next[i].sort == i) continue;
      final Failure? f = await save(
        SaveFlagParams(
          id: next[i].id,
          name: next[i].name,
          nameI18n: next[i].nameI18n,
          colorIndex: next[i].colorIndex,
          isActive: next[i].isActive,
          sort: i,
        ),
      );
      if (f != null) return f;
    }
    return null;
  }
}
