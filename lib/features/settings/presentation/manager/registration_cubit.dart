import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/auth/domain/usecases/device_usecases.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';

/// This PC's registration, live (for the "This PC" panel).
class RegistrationCubit extends StreamCubit<DeviceRegistrationEntity?> {
  RegistrationCubit({required this.watchRegistrationUsecase});

  final WatchRegistrationUsecase watchRegistrationUsecase;

  void watch() => listenTo(watchRegistrationUsecase(params: const NoParams()));
}
