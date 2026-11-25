import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/settings/domain/entities/ads_settings.dart';
import 'package:synapse/features/settings/domain/repo/ads_settings_repo.dart';

class WatchAdsSettingsUsecase extends StreamUsecase<AdsSettings?, NoParams> {
  const WatchAdsSettingsUsecase({required this.repo});

  final AdsSettingsRepo repo;

  @override
  Stream<Either<Failure, AdsSettings?>> call({required NoParams params}) => repo.watch();
}

class SendOutcomesParams {
  const SendOutcomesParams({required this.id, required this.on});

  final String id;
  final bool on;
}

/// "Send outcomes to Meta": `reports.money_ads` only (the owner and the Synapse team; the server checks again in
/// `merge_row` and records who and when).
class SetSendOutcomesUsecase extends MainUsecase<Unit, SendOutcomesParams> {
  const SetSendOutcomesUsecase({required this.repo, required this.member});

  final AdsSettingsRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required SendOutcomesParams params}) async {
    if (!(member()?.can(Permission.reportsMoneyAds) ?? false)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.setSendOutcomes(id: params.id, on: params.on);
  }
}
