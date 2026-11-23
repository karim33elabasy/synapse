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
}
