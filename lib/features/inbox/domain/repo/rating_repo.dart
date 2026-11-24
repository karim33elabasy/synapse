import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_rating.dart';
import 'package:synapse/features/inbox/domain/params/rating_params.dart';

/// A conversation's rating (specs/017 US8): read and changed on this PC; **Rate now** online.
abstract class RatingRepo {
  Stream<Either<Failure, ConversationRating?>> watchRating({required String conversationId});

  /// The clinic's services, for the change dialog.
  Stream<Either<Failure, List<RatingServiceOption>>> watchServices();

  /// Works offline; sent through `merge_row`.
  Future<Either<Failure, Unit>> rateByHand({required HandRatingParams params});

  /// "Looks right" on a low-confidence rating; works offline.
  Future<Either<Failure, Unit>> markChecked({required String conversationId});

  /// Online only. True when the rating finished; false when it goes on in the background.
  Future<Either<Failure, bool>> rateNow({required String conversationId});
}
