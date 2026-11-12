import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/auth/domain/usecases/device_usecases.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

/// Whether this PC belongs to a clinic. The router listens to it: an unregistered PC shows
/// only the sign-in screens (ARCHITECTURE section 6). Its value is the registration, or null.
class RegistrationGate extends ValueNotifier<DeviceRegistrationEntity?> {
  RegistrationGate({required this.watchRegistrationUsecase}) : super(null);

  final WatchRegistrationUsecase watchRegistrationUsecase;

  StreamSubscription<Either<Failure, DeviceRegistrationEntity?>>? _subscription;
  bool _known = false;

  /// False until the first answer from the local database.
  bool get isKnown => _known;

  bool get isRegistered => value != null;

  /// Starts listening and completes after the first answer, so the router never guesses.
  Future<void> start() {
    final Completer<void> first = Completer<void>();
    _subscription?.cancel();
    _subscription = watchRegistrationUsecase(params: const NoParams()).listen(
      (Either<Failure, DeviceRegistrationEntity?> result) {
        result.fold((Failure _) {}, (DeviceRegistrationEntity? r) => value = r);
        _known = true;
        if (!first.isCompleted) {
          first.complete();
        }
      },
      onError: (Object _) {
        _known = true;
        if (!first.isCompleted) {
          first.complete();
        }
      },
    );
    return first.future;
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
