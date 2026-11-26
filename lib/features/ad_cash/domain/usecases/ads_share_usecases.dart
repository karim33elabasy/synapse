import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/ad_cash/domain/repo/ads_share_repo.dart';

/// A patient's "Share with Meta" (specs/023 US1).
class WatchAdsShareUsecase extends StreamUsecase<bool, String> {
  const WatchAdsShareUsecase({required this.repo});

  final AdsShareRepo repo;

  @override
  Stream<Either<Failure, bool>> call({required String params}) => repo.watch(params);
}

class AdsShareParams {
  const AdsShareParams({required this.contactId, required this.on});

  final String contactId;
  final bool on;
}

/// Turning it on or off: `reports.money_ads` only (the owner and the Synapse team); the server checks again and
/// records who and when.
class SetAdsShareUsecase extends MainUsecase<Unit, AdsShareParams> {
  const SetAdsShareUsecase({required this.repo, required this.member});

  final AdsShareRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required AdsShareParams params}) async {
    if (!(member()?.can(Permission.reportsMoneyAds) ?? false)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.set(contactId: params.contactId, on: params.on);
  }
}
