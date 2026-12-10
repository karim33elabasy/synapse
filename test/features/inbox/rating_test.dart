import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/inbox/data/local_rating_datasource.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_rating.dart';
import 'package:synapse/features/inbox/domain/params/rating_params.dart';
import 'package:synapse/features/tags/data/tags_sql.dart';
import 'package:synapse/features/tags/domain/entities/computed_tags.dart';

import '../../helpers/test_database.dart';
import 'inbox_seed.dart';

/// T049/T050 (specs/017 US8): the rating card's data on this PC, a hand rating and "Looks right" queued for
/// merge_row with only what the server takes, and the computed tags of the rating.
void main() {
  late TestDatabase t;
  late LocalRatingDatasource ds;
  setUp(() async {
    t = await TestDatabase.open();
    ds = LocalRatingDatasource(db: t.db, clock: t.clock);
    await InboxSeed.seed(t.db, now: t.clock.now());
  });
  tearDown(() => t.dispose());

  Future<bool> tagged(String key) async {
    final SqlPart p = ComputedTagSql.forPerson(
      <String>[key],
      contactId: InboxSeed.sara,
      now: t.clock.now(),
    );
    final DbRow? r = await t.db.getOptional(p.sql, p.params);
    return (r?['k0'] as num?) == 1;
  }

  test('not rated yet: no grade, nothing to rate', () async {
    final ConversationRating? r = await ds.watch(InboxSeed.cvSara).first;
    expect(r, isNotNull);
    expect(r!.rated, isFalse);
    expect(r.needsRating, isFalse);
    expect(await tagged(ComputedTags.aiHot), isFalse);
  });

  test('an AI rating with low confidence waits for a check; "Looks right" is queued', () async {
    await t.db.writeTransaction(
      (DbTransaction tx) => tx.executeLocal(
        "UPDATE conversations SET rating = 'hot', rating_source = 'ai', ai_score = 82, ai_confidence = 'low', "
        "ai_concerns = 5, ai_service_key = 'general_checkup', ai_reason = 'asked for a time', rating_checked = 0, "
        'rating_at = ? WHERE id = ?',
        <Object?>[t.clock.now().toIso8601String(), InboxSeed.cvSara],
      ),
    );
    ConversationRating r = (await ds.watch(InboxSeed.cvSara).first)!;
    expect(r.source, RatingSource.ai);
    expect(r.score, 82);
    expect(RatingConcern.of(r.concerns), <RatingConcern>[RatingConcern.price, RatingConcern.fear]);
    expect(r.needsCheck, isTrue);
    expect(await tagged(ComputedTags.aiHot), isTrue);
    expect(await tagged(ComputedTags.aiConcernFear), isTrue);
    expect(await tagged(ComputedTags.aiConcernClean), isFalse);
    expect(await tagged(ComputedTags.aiLowConfidence), isTrue);

    await ds.markChecked(InboxSeed.cvSara);
    r = (await ds.watch(InboxSeed.cvSara).first)!;
    expect(r.needsCheck, isFalse);
    expect(await tagged(ComputedTags.aiLowConfidence), isFalse);
    final String queued = (await t.db.getAll('SELECT data FROM ps_crud'))
        .map((DbRow x) => x['data'])
        .join();
    expect(queued, contains('"type":"${Tables.conversations}"'));
    expect(queued, contains('"rating_checked":1'));
  });

  test(
    'a hand rating shows at once and is queued with its grade, service, concerns and note',
    () async {
      await ds.rateByHand(
        const HandRatingParams(
          conversationId: InboxSeed.cvSara,
          grade: 'warm',
          serviceKey: RatingServiceKey.unclear,
          concerns: 1,
          note: ' called back ',
        ),
      );
      final ConversationRating r = (await ds.watch(InboxSeed.cvSara).first)!;
      expect(r.grade, 'warm');
      expect(r.source, RatingSource.manual);
      expect(r.score, isNull);
      expect(r.reason, 'called back');
      expect(await tagged(ComputedTags.aiWarm), isTrue);
      expect(await tagged(ComputedTags.aiConcernPrice), isTrue);
      final String queued = (await t.db.getAll('SELECT data FROM ps_crud'))
          .map((DbRow x) => x['data'])
          .join();
      expect(queued, contains('"rating":"warm"'));
      expect(queued, contains('"ai_reason":"called back"'));
      expect(queued, contains('"ai_service_key":"unclear"'));
    },
  );
}
