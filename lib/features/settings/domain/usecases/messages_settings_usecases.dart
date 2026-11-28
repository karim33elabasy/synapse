import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/settings/domain/entities/messages_settings.dart';
import 'package:synapse/features/settings/domain/params/messages_params.dart';
import 'package:synapse/features/settings/domain/repo/messages_settings_repo.dart';

class WatchMessagesConnectionUsecase extends StreamUsecase<MessagesConnection?, NoParams> {
  const WatchMessagesConnectionUsecase({required this.repo});

  final MessagesSettingsRepo repo;

  @override
  Stream<Either<Failure, MessagesConnection?>> call({required NoParams params}) =>
      repo.watchConnection();
}

class WatchMessageNoticesUsecase extends StreamUsecase<bool, String> {
  const WatchMessageNoticesUsecase({required this.repo});

  final MessagesSettingsRepo repo;

  @override
  Stream<Either<Failure, bool>> call({required String params}) => repo.watchNotices(params);
}

/// Needs `settings.clinic` (the server checks again when the change is uploaded).
class SaveMessageLimitsUsecase extends MainUsecase<Unit, SaveMessageLimitsParams> {
  const SaveMessageLimitsUsecase({required this.repo, required this.member});

  final MessagesSettingsRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required SaveMessageLimitsParams params}) async {
    if (!(member()?.can(Permission.settingsClinic) ?? false)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.saveLimits(params: params);
  }
}

class SetMessageNoticesUsecase extends MainUsecase<Unit, SetMessageNoticesParams> {
  const SetMessageNoticesUsecase({required this.repo});

  final MessagesSettingsRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetMessageNoticesParams params}) =>
      repo.setNotices(params: params);
}

/// The Synapse team only.
class SendTestMessageUsecase extends MainUsecase<Unit, SendTestMessageParams> {
  const SendTestMessageUsecase({required this.repo, required this.member});

  final MessagesSettingsRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required SendTestMessageParams params}) async {
    if (!(member()?.isSystem ?? false)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.sendTest(params: params);
  }
}

/// The Synapse team only.
class RefreshMessagesHealthUsecase extends MainUsecase<Unit, String> {
  const RefreshMessagesHealthUsecase({required this.repo, required this.member});

  final MessagesSettingsRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required String params}) async {
    if (!(member()?.isSystem ?? false)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.refreshHealth(connectionId: params);
  }
}

class WatchMetaChannelsUsecase extends StreamUsecase<List<MetaChannel>, NoParams> {
  const WatchMetaChannelsUsecase({required this.repo});

  final MessagesSettingsRepo repo;

  @override
  Stream<Either<Failure, List<MetaChannel>>> call({required NoParams params}) => repo.watchMeta();
}

/// "Connect Facebook & Instagram": needs `settings.clinic` (wa-send checks it again).
class ConnectMetaUsecase extends MainUsecase<Unit, NoParams> {
  const ConnectMetaUsecase({required this.repo, required this.member});

  final MessagesSettingsRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required NoParams params}) async {
    if (!(member()?.can(Permission.settingsClinic) ?? false)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.connectMeta();
  }
}
