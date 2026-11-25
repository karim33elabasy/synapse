import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/patients/data/datasources/local_journeys_datasource.dart';
import 'package:synapse/features/patients/data/repo/journeys_repo_impl.dart';
import 'package:synapse/features/patients/domain/entities/journey.dart';
import 'package:synapse/features/patients/domain/params/journey_params.dart';
import 'package:synapse/features/patients/domain/usecases/journey_usecases.dart';

import '../../helpers/test_database.dart';

/// T034: journeys. A subject is a specialty or service of the clinic, or a few words; a journey
/// moves between stages, and "lost" keeps its reason (required), which any other stage clears.
void main() {
  late TestDatabase t;
  late JourneysRepoImpl repo;
  late OpenJourneyUsecase open;
  late SetJourneyStageUsecase setStage;
  const String person = 'c1';

  Future<List<JourneyEntity>> journeys() async => (await WatchJourneysUsecase(repo: repo)(
    params: person,
  ).first).getOrElse(() => throw StateError('no journeys'));

  setUp(() async {
    t = await TestDatabase.open();
    repo = JourneysRepoImpl(
      local: LocalJourneysDatasource(db: t.db, clock: t.clock),
    );
    open = OpenJourneyUsecase(repo: repo);
    setStage = SetJourneyStageUsecase(repo: repo);
    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal(
        "INSERT INTO contacts (id, full_name, lifecycle) VALUES (?, 'Ali Hassan', 'active')",
        <Object?>[person],
      );
      await tx.executeLocal(
        "INSERT INTO departments (id, name, name_i18n, is_active) VALUES ('d1', 'Orthodontics', "
        '\'{"ar":"تقويم"}\', 1)',
      );
    });
  });
  tearDown(() => t.dispose());

  test('a subject is required: a specialty by id, or a few words', () async {
    final Either<Failure, Unit> none = await open(
      params: const OpenJourneyParams(contactId: person, subjectKind: JourneySubjectKind.free),
    );
    expect(none.swap().getOrElse(() => throw StateError('')), isA<ValidationFailure>());
    final Either<Failure, Unit> noId = await open(
      params: const OpenJourneyParams(
        contactId: person,
        subjectKind: JourneySubjectKind.department,
      ),
    );
    expect(noId.isLeft(), isTrue);
    expect(await journeys(), isEmpty, reason: 'nothing written');

    await open(
      params: const OpenJourneyParams(
        contactId: person,
        subjectKind: JourneySubjectKind.department,
        subjectId: 'd1',
      ),
    );
    t.clock.current = t.clock.current.add(const Duration(minutes: 1));
    await open(
      params: const OpenJourneyParams(
        contactId: person,
        subjectKind: JourneySubjectKind.free,
        subjectText: '  braces   for his son ',
      ),
    );
    final List<JourneyEntity> j = await journeys();
    expect(j.map((JourneyEntity e) => e.subjectIn('en')), <String>[
      'braces for his son',
      'Orthodontics',
    ]);
    expect(j.last.subjectIn('ar'), 'تقويم');
    expect(j.every((JourneyEntity e) => e.stage == JourneyStage.lead), isTrue);
  });

  test(
    'stage changes; "lost" needs a reason from the list and goes last; a new stage clears it',
    () async {
      await open(
        params: const OpenJourneyParams(
          contactId: person,
          subjectKind: JourneySubjectKind.free,
          subjectText: 'Implant',
        ),
      );
      t.clock.current = t.clock.current.add(const Duration(minutes: 1));
      await open(
        params: const OpenJourneyParams(
          contactId: person,
          subjectKind: JourneySubjectKind.free,
          subjectText: 'Whitening',
        ),
      );
      // Newest first while both are open.
      expect((await journeys()).map((JourneyEntity e) => e.subjectIn('en')), <String>[
        'Whitening',
        'Implant',
      ]);
      final String whitening = (await journeys()).first.id;

      final Either<Failure, Unit> noReason = await setStage(
        params: JourneyStageParams(
          journeyId: whitening,
          stage: JourneyStage.lost,
          lostReason: '  ',
        ),
      );
      expect(
        noReason.swap().getOrElse(() => throw StateError('')),
        isA<ValidationFailure>().having(
          (ValidationFailure f) => f.field,
          'field',
          JourneyFields.lostReasonCode,
        ),
        reason:
            'a written reason alone is not enough: the funnel counts by the list (specs/019 FR-023)',
      );

      await setStage(
        params: JourneyStageParams(journeyId: whitening, stage: JourneyStage.booked),
      );
      expect((await journeys()).first.stage, JourneyStage.booked);

      t.clock.current = t.clock.current.add(const Duration(hours: 1));
      await setStage(
        params: JourneyStageParams(
          journeyId: whitening,
          stage: JourneyStage.lost,
          lostReason: ' chose another clinic ',
          lostReasonCode: JourneyLostReason.otherClinic,
        ),
      );
      final List<JourneyEntity> after = await journeys();
      expect(after.map((JourneyEntity e) => e.subjectIn('en')), <String>['Implant', 'Whitening']);
      expect(after.last.stage, JourneyStage.lost);
      expect(after.last.lostReason, 'chose another clinic');
      expect(
        after.last.lostReasonCode,
        JourneyLostReason.otherClinic,
        reason: 'written offline with the stage',
      );
      expect(after.last.stageAt, t.clock.now().toUtc());

      await setStage(
        params: JourneyStageParams(journeyId: whitening, stage: JourneyStage.returned),
      );
      final JourneyEntity back = (await journeys()).firstWhere(
        (JourneyEntity e) => e.id == whitening,
      );
      expect(back.stage, JourneyStage.returned);
      expect(back.lostReason, isNull, reason: 'the reason belongs to "lost" only');
      expect(back.lostReasonCode, isNull);

      // A reason without a note is enough; the note is optional.
      await setStage(
        params: JourneyStageParams(
          journeyId: whitening,
          stage: JourneyStage.lost,
          lostReasonCode: JourneyLostReason.price,
        ),
      );
      final JourneyEntity lost = (await journeys()).firstWhere(
        (JourneyEntity e) => e.id == whitening,
      );
      expect(
        <Object?>[lost.lostReasonCode, lost.lostReason],
        <Object?>[JourneyLostReason.price, null],
      );
    },
  );
}
