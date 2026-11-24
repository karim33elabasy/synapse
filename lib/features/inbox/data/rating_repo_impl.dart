import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/inbox/data/local_rating_datasource.dart';
import 'package:synapse/features/inbox/data/rating_remote.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_rating.dart';
import 'package:synapse/features/inbox/domain/params/rating_params.dart';
import 'package:synapse/features/inbox/domain/repo/rating_repo.dart';

class RatingRepoImpl with RepoExecutor implements RatingRepo {
  const RatingRepoImpl({required this.local, required this.identity, this.remote});

  final LocalRatingDatasource local;
  final CurrentIdentity identity;

  /// Null where the app has no server (tests, development): Rate now needs the internet.
  final RatingRemote? remote;

  @override
  Stream<Either<Failure, ConversationRating?>> watchRating({required String conversationId}) =>
      executeStream(() => local.watch(conversationId));

  @override
  Stream<Either<Failure, List<RatingServiceOption>>> watchServices() =>
      executeStream(local.watchServices);

  @override
  Future<Either<Failure, Unit>> rateByHand({required HandRatingParams params}) => execute(() async {
    await local.rateByHand(params);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> markChecked({required String conversationId}) => execute(() async {
    await local.markChecked(conversationId);
    return unit;
  });

  @override
  Future<Either<Failure, bool>> rateNow({required String conversationId}) => execute(() async {
    final RatingRemote? r = remote;
    if (r == null || !await local.isOnline()) {
      throw const NeedsInternetException();
    }
    return r.rateNow(memberId: identity.memberId, conversationId: conversationId);
  });
}
