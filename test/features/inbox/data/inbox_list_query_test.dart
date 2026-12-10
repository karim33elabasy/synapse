import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/features/inbox/data/local_inbox_datasource.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_entity.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_filter.dart';

import '../../../helpers/test_database.dart';
import '../inbox_seed.dart';

/// The list query: search, the filter sheet and keyset pages of 50 on a real local database.
void main() {
  late TestDatabase t;
  late LocalInboxDatasource local;

  setUp(() async {
    t = await TestDatabase.open();
    local = LocalInboxDatasource(db: t.db, identity: const TemporaryIdentity(), clock: t.clock);
    await InboxSeed.seed(t.db, now: t.clock.now());
  });
  tearDown(() => t.dispose());

  Future<List<String>> ids(InboxFilter f, {InboxCursor? until}) async =>
      (await local.watchConversations(f, until: until).first)
          .map((ConversationEntity c) => c.id)
          .toList();

  test('search finds a name, a number typed the national way, or a word', () async {
    const InboxFilter all = InboxFilter(tab: InboxTab.all);
    expect(await ids(all.copyWith(search: 'omar')), <String>[InboxSeed.cvOmar]);
    expect(await ids(all.copyWith(search: '01005550142')), <String>[InboxSeed.cvSara]);
    expect(await ids(all.copyWith(search: 'saturday')), <String>[InboxSeed.cvOmar]);
    expect(await ids(all.copyWith(search: 'nobody')), isEmpty);
  });

  test('the filter sheet: temperature, source, no person yet', () async {
    const InboxFilter all = InboxFilter(tab: InboxTab.all);
    expect(
      await ids(all.copyWith(temperatures: <InboxTemperature>{InboxTemperature.hot})),
      <String>[InboxSeed.cvSara],
    );
    expect(await ids(all.copyWith(source: InboxSource.ad)), <String>[InboxSeed.cvSara]);
    expect(await ids(all.copyWith(source: InboxSource.direct)), <String>[InboxSeed.cvOmar]);
    expect(await ids(all.copyWith(noPersonOnly: true)), isEmpty);
  });

  test('keyset pages: 50, then down to the next page end, then no more', () async {
    await t.db.writeTransaction((DbTransaction tx) async {
      for (int i = 0; i < 70; i++) {
        final String at = t.clock.now().subtract(Duration(days: 2, minutes: i)).toIso8601String();
        await tx.executeLocal(
          'INSERT INTO conversations (id, identity_id, last_message_at, unread_count) '
          'VALUES (?, ?, ?, 0)',
          <Object?>['p${i.toString().padLeft(3, '0')}', 'i2', at],
        );
      }
    });
    const InboxFilter all = InboxFilter(tab: InboxTab.all);
    final List<String> first = await ids(all);
    expect(first, hasLength(50));
    final InboxCursor? next = await local.nextPage(all, afterId: first.last);
    expect(next?.id, 'p069');
    final List<String> two = await ids(all, until: next);
    expect(two, hasLength(72));
    expect(two.take(50), first);
    expect(await local.nextPage(all, afterId: two.last), isNull);
  });

  test(
    'the Not delivered tab lists conversations whose failed message was not followed by a sent one',
    () async {
      const InboxFilter tab = InboxFilter(tab: InboxTab.notDelivered);
      expect(await ids(tab), isEmpty);
      expect(await local.watchNotDeliveredCount().first, 0);
      Future<void> out(String id, String cv, String state, Duration ago) =>
          t.db.writeTransaction((DbTransaction tx) async {
            await tx.executeLocal(
              'INSERT INTO messages (id, conversation_id, direction, kind, body, sent_via, state, occurred_at) '
              "VALUES (?, ?, 'out', 'text', 'x', 'api', ?, ?)",
              <Object?>[id, cv, state, t.clock.now().subtract(ago).toUtc().toIso8601String()],
            );
          });
      await out('f1', InboxSeed.cvSara, 'failed', const Duration(hours: 2));
      expect(await ids(tab), <String>[InboxSeed.cvSara]);
      expect(await local.watchNotDeliveredCount().first, 1);
      // A later message of ours that went out settles it.
      await out('s1', InboxSeed.cvSara, 'sent', const Duration(hours: 1));
      expect(await ids(tab), isEmpty);
      expect(await local.watchNotDeliveredCount().first, 0);
    },
  );

  test('overdue replies count the ones waiting past the reply limit (30 minutes by default)', () async {
    final int before = await local.watchOverdueCount().first;
    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal(
        'INSERT INTO conversations (id, identity_id, last_message_at, waiting_since, unread_count) '
        'VALUES (?, ?, ?, ?, 1)',
        <Object?>[
          'late1',
          'i2',
          DateTime.now().toUtc().toIso8601String(),
          DateTime.now().subtract(const Duration(hours: 3)).toUtc().toIso8601String(),
        ],
      );
      await tx.executeLocal(
        'INSERT INTO conversations (id, identity_id, last_message_at, waiting_since, unread_count) '
        'VALUES (?, ?, ?, ?, 1)',
        <Object?>[
          'fresh1',
          'i2',
          DateTime.now().toUtc().toIso8601String(),
          DateTime.now().toUtc().toIso8601String(),
        ],
      );
    });
    expect(await local.watchOverdueCount().first, before + 1);
  });
}
