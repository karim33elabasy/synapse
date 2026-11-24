import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/settings/domain/device_settings_repo.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

/// Live display size of this PC in percent; null while none was chosen.
class WatchDisplaySizeUsecase extends StreamUsecase<int?, NoParams> {
  const WatchDisplaySizeUsecase({required this.repo});

  final DeviceSettingsRepo repo;

  @override
  Stream<Either<Failure, int?>> call({required NoParams params}) => repo.watchDisplaySize();
}

/// Saves the display size of this PC; null goes back to this PC's default size.
class SetDisplaySizeUsecase extends MainUsecase<void, int?> {
  const SetDisplaySizeUsecase({required this.repo});

  final DeviceSettingsRepo repo;

  @override
  Future<Either<Failure, void>> call({required int? params}) =>
      repo.setDisplaySize(percent: params);
}
