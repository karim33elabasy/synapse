import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/patients/domain/entities/journey.dart';
import 'package:synapse/features/patients/domain/params/journey_params.dart';
import 'package:synapse/features/patients/domain/repo/journeys_repo.dart';

/// Field names of journey rule failures.
abstract final class JourneyFields {
  static const String subject = 'subject';
  static const String lostReason = 'lost_reason';
  static const String lostReasonCode = 'lost_reason_code';
}

/// Limits the server checks too (`opportunities`).
abstract final class JourneyRules {
  static const int subjectMax = 120;
  static const int lostReasonMax = 200;
}

class WatchJourneysUsecase extends StreamUsecase<List<JourneyEntity>, String> {
  const WatchJourneysUsecase({required this.repo});

  final JourneysRepo repo;

  @override
  Stream<Either<Failure, List<JourneyEntity>>> call({required String params}) =>
      repo.watchJourneys(contactId: params);
}

class LoadJourneySubjectsUsecase extends MainUsecase<JourneySubjects, NoParams> {
  const LoadJourneySubjectsUsecase({required this.repo});

  final JourneysRepo repo;

  @override
  Future<Either<Failure, JourneySubjects>> call({required NoParams params}) => repo.subjects();
}

/// "+ New": a specialty or service needs its id; free text needs a few words (at most 120).
class OpenJourneyUsecase extends MainUsecase<Unit, OpenJourneyParams> {
  const OpenJourneyUsecase({required this.repo});

  final JourneysRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required OpenJourneyParams params}) {
    final String text = (params.subjectText ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
    final bool ok = params.subjectKind == JourneySubjectKind.free
        ? text.isNotEmpty && text.length <= JourneyRules.subjectMax
        : (params.subjectId ?? '').isNotEmpty;
    if (!ok) {
      return Future<Either<Failure, Unit>>.value(
        const Left<Failure, Unit>(
          ValidationFailure(
            field: JourneyFields.subject,
            messageKey: InboxStrings.journeySubjectMissing,
          ),
        ),
      );
    }
    return repo.open(
      params: OpenJourneyParams(
        contactId: params.contactId,
        subjectKind: params.subjectKind,
        subjectId: params.subjectKind == JourneySubjectKind.free ? null : params.subjectId,
        subjectText: params.subjectKind == JourneySubjectKind.free ? text : null,
      ),
    );
  }
}

/// Moves a journey on (or back). "Lost" needs its reason from the short list (specs/019 FR-023) and may carry a
/// note of at most 200; any other stage clears both.
class SetJourneyStageUsecase extends MainUsecase<Unit, JourneyStageParams> {
  const SetJourneyStageUsecase({required this.repo});

  final JourneysRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required JourneyStageParams params}) {
    final String reason = (params.lostReason ?? '').trim();
    final bool lost = params.stage == JourneyStage.lost;
    if (lost && params.lostReasonCode == null) {
      return Future<Either<Failure, Unit>>.value(
        const Left<Failure, Unit>(
          ValidationFailure(
            field: JourneyFields.lostReasonCode,
            messageKey: GrowthStrings.lostNeedReason,
          ),
        ),
      );
    }
    if (lost && reason.length > JourneyRules.lostReasonMax) {
      return Future<Either<Failure, Unit>>.value(
        const Left<Failure, Unit>(
          ValidationFailure(
            field: JourneyFields.lostReason,
            messageKey: InboxStrings.journeyLostReasonMissing,
          ),
        ),
      );
    }
    return repo.setStage(
      params: JourneyStageParams(
        journeyId: params.journeyId,
        stage: params.stage,
        lostReason: lost && reason.isNotEmpty ? reason : null,
        lostReasonCode: lost ? params.lostReasonCode : null,
      ),
    );
  }
}
