import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/ad_cash/data/local_ads_share_datasource.dart';
import 'package:synapse/features/ad_cash/domain/repo/ads_share_repo.dart';

class AdsShareRepoImpl with RepoExecutor implements AdsShareRepo {
  const AdsShareRepoImpl({required this.local});

  final LocalAdsShareDatasource local;

  @override
  Stream<Either<Failure, bool>> watch(String contactId) =>
      executeStream(() => local.watch(contactId).distinct());

  @override
  Future<Either<Failure, Unit>> set({required String contactId, required bool on}) =>
      execute(() async {
        await local.set(contactId, on: on);
        return unit;
      });
}
