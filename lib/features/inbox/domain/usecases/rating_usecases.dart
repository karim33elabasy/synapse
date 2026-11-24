import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_rating.dart';
import 'package:synapse/features/inbox/domain/params/rating_params.dart';
import 'package:synapse/features/inbox/domain/repo/rating_repo.dart';

/// A conversation's rating, live (specs/017 US8).
class WatchConversationRatingUsecase extends StreamUsecase<ConversationRating?, String> {
  const WatchConversationRatingUsecase({required this.repo});

  final RatingRepo repo;

  @override
  Stream<Either<Failure, ConversationRating?>> call({required String params}) =>
      repo.watchRating(conversationId: params);
}

/// The clinic's services for the change dialog.
class WatchRatingServicesUsecase extends StreamUsecase<List<RatingServiceOption>, NoParams> {
  const WatchRatingServicesUsecase({required this.repo});

  final RatingRepo repo;

  @override
  Stream<Either<Failure, List<RatingServiceOption>>> call({required NoParams params}) =>
      repo.watchServices();
}

/// A rating changed by hand: `inbox.view` (the server's rule), works offline. It holds until more than five new
/// messages ask for the next AI rating (FR-053).
class RateByHandUsecase extends MainUsecase<Unit, HandRatingParams> {
  const RateByHandUsecase({required this.repo, required this.member});

  final RatingRepo repo;
  final CurrentMember? Function() member;

  static const Set<String> grades = <String>{'hot', 'warm', 'cold'};

  @override
  Future<Either<Failure, Unit>> call({required HandRatingParams params}) async {
    if (!(member()?.can(Permission.inboxView) ?? false)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    if (!grades.contains(params.grade) ||
        params.concerns < 0 ||
        params.concerns > 63 ||
        (params.note?.trim().length ?? 0) > HandRatingParams.noteMax) {
      return const Left<Failure, Unit>(
        Failure(errorMessage: 'invalid_value', messageKey: 'errors.generic'),
      );
    }
    return repo.rateByHand(params: params);
  }
}

/// "Looks right" on a low-confidence rating (`inbox.view`), works offline; the rating then joins the temperature.
class MarkRatingCheckedUsecase extends MainUsecase<Unit, String> {
  const MarkRatingCheckedUsecase({required this.repo, required this.member});

  final RatingRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required String params}) async {
    if (!(member()?.can(Permission.inboxView) ?? false)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.markChecked(conversationId: params);
  }
}

/// **Rate now** (FR-049): `inbox.view`, online, limited per clinic per day by the server.
class RateNowUsecase extends MainUsecase<bool, String> {
  const RateNowUsecase({required this.repo, required this.member});

  final RatingRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, bool>> call({required String params}) async {
    if (!(member()?.can(Permission.inboxView) ?? false)) {
      return const Left<Failure, bool>(NotAllowedFailure());
    }
    return repo.rateNow(conversationId: params);
  }
}
