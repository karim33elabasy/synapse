import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/tags/domain/entities/engagement_settings.dart';
import 'package:synapse/features/tags/domain/repo/temperature_settings_repo.dart';

class WatchEngagementSettingsUsecase extends StreamUsecase<EngagementSettings, NoParams> {
  const WatchEngagementSettingsUsecase({required this.repo});

  final TemperatureSettingsRepo repo;

  @override
  Stream<Either<Failure, EngagementSettings>> call({required NoParams params}) => repo.watch();
}

class PreviewTemperatureCountsUsecase extends MainUsecase<TemperatureCounts, EngagementSettings> {
  const PreviewTemperatureCountsUsecase({required this.repo});

  final TemperatureSettingsRepo repo;

  @override
  Future<Either<Failure, TemperatureCounts>> call({required EngagementSettings params}) =>
      repo.preview(settings: params);
}

/// Needs `tags.manage` (the server's rule for `engagement_settings`).
class SaveEngagementSettingsUsecase extends MainUsecase<Unit, EngagementSettings> {
  const SaveEngagementSettingsUsecase({required this.repo, required this.member});

  final TemperatureSettingsRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required EngagementSettings params}) async {
    if (!(member()?.can(Permission.tagsManage) ?? false)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    for (final EngagementField f in EngagementField.values) {
      if (!f.accepts(params.valueOf(f))) {
        return Left<Failure, Unit>(
          ValidationFailure(field: f.column, messageKey: 'errors.invalid_value'),
        );
      }
    }
    return repo.save(settings: params);
  }
}

class WatchAiRatingUsecase extends StreamUsecase<AiRatingSwitch, NoParams> {
  const WatchAiRatingUsecase({required this.repo});

  final TemperatureSettingsRepo repo;

  @override
  Stream<Either<Failure, AiRatingSwitch>> call({required NoParams params}) => repo.watchAi();
}

/// Turns the clinic's own AI rating on or off. Needs `tags.manage` (the server's rule for `engagement_settings`).
class SaveAiRatingUsecase extends MainUsecase<Unit, bool> {
  const SaveAiRatingUsecase({required this.repo, required this.member});

  final TemperatureSettingsRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required bool params}) async {
    if (!(member()?.can(Permission.tagsManage) ?? false)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.saveAi(on: params);
  }
}
