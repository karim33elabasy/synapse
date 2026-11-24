import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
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
