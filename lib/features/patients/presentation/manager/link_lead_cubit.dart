import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/patients/domain/params/journey_params.dart';
import 'package:synapse/features/patients/domain/usecases/lead_usecases.dart';

/// What a link answered: null while idle, then online (links now) or waiting for the internet.
enum LinkOutcome { linked, waiting }

/// "Link to an existing patient" (specs/016 Person pane): one link at a time. Works offline: the
/// link is queued with the other changes.
class LinkLeadCubit extends Cubit<bool> {
  LinkLeadCubit({required this.linkLeadUsecase, required this.linkGoesNowUsecase}) : super(false);

  final LinkLeadUsecase linkLeadUsecase;
  final LinkGoesNowUsecase linkGoesNowUsecase;

  /// Whether a link already queued (with a registration) goes now.
  Future<bool> isOnline() async =>
      (await linkGoesNowUsecase(params: const NoParams())).getOrElse(() => false);

  /// Busy while true. Returns the outcome, or the failure.
  Future<Either<Failure, LinkOutcome>> link(LinkLeadParams params) async {
    if (state) {
      return const Left<Failure, LinkOutcome>(StorageFailure(errorMessage: 'busy'));
    }
    emit(true);
    final Either<Failure, bool> r = await linkLeadUsecase(params: params);
    if (!isClosed) {
      emit(false);
    }
    return r.map((bool online) => online ? LinkOutcome.linked : LinkOutcome.waiting);
  }
}
