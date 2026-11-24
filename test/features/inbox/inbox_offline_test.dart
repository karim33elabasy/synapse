import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/inbox/data/inbox_remote.dart';
import 'package:synapse/features/inbox/data/inbox_repo_impl.dart';
import 'package:synapse/features/inbox/data/local_inbox_datasource.dart';
import 'package:synapse/features/inbox/data/local_person_datasource.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_entity.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_extras.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_filter.dart';
import 'package:synapse/features/inbox/domain/entities/message_entity.dart';
import 'package:synapse/features/inbox/domain/params/inbox_params.dart';
import 'package:synapse/features/inbox/domain/usecases/inbox_usecases.dart';
import 'package:synapse/features/inbox/presentation/manager/thread_cubit.dart';
import 'package:synapse/features/inbox/presentation/widgets/composer.dart';
import 'package:synapse/features/tags/data/local_tags_datasource.dart';

import '../../helpers/pump_app.dart';
import '../../helpers/test_database.dart';
import 'inbox_seed.dart';

/// Any call here would mean the app tried the network while offline.
class _NoRemote implements InboxRemote {
  int calls = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    calls++;
    throw StateError('offline: no server call expected');
  }
}

/// T030: with no connection the Inbox lists synced conversations and a thread, and Send answers
/// "needs the internet" without writing anything, so the reply box keeps the text.
void main() {
  late TestDatabase t;
  late InboxRepoImpl repo;
  late _NoRemote remote;
  const CurrentMember member = CurrentMember(
    memberId: InboxSeed.me,
    displayName: 'Mona',
    roleKey: RoleKey.receptionist,
    permissions: <Permission>{Permission.inboxView, Permission.inboxReply},
  );

  setUp(() async {
    t = await TestDatabase.open();
    remote = _NoRemote();
    const TemporaryIdentity identity = TemporaryIdentity();
    repo = InboxRepoImpl(
      local: LocalInboxDatasource(db: t.db, identity: identity, clock: t.clock),
      person: LocalPersonDatasource(
        db: t.db,
        clock: t.clock,
        tags: LocalTagsDatasource(db: t.db, identity: identity, clock: t.clock),
      ),
      remote: remote,
      media: null,
      identity: identity,
      clock: t.clock,
      launch: (Uri _) async => false,
    );
    await InboxSeed.seed(t.db, now: t.clock.now());
  });
  tearDown(() => t.dispose());

  test('offline, the synced conversations are listed by tab', () async {
    final List<ConversationEntity> waiting =
        (await repo.watchConversations(filter: const InboxFilter()).first).getOrElse(
          () => <ConversationEntity>[],
        );
    expect(waiting.map((ConversationEntity c) => c.name), <String>['Sara Ibrahim']);
    expect(waiting.single.adHeadline, 'Implants offer');
    expect(waiting.single.unreadCount, 2);

    final List<ConversationEntity> all =
        (await repo.watchConversations(filter: const InboxFilter(tab: InboxTab.all)).first)
            .getOrElse(() => <ConversationEntity>[]);
    expect(all.map((ConversationEntity c) => c.id), <String>[InboxSeed.cvSara, InboxSeed.cvOmar]);

    final List<ConversationEntity> mine =
        (await repo.watchConversations(filter: const InboxFilter(tab: InboxTab.mine)).first)
            .getOrElse(() => <ConversationEntity>[]);
    expect(mine.map((ConversationEntity c) => c.id), <String>[InboxSeed.cvOmar]);
  });

  test('offline, a thread shows its synced messages, oldest first', () async {
    final List<MessageEntity> thread =
        (await repo.watchMessages(conversationId: InboxSeed.cvSara).first).getOrElse(
          () => <MessageEntity>[],
        );
    expect(thread.map((MessageEntity m) => m.body), <String>[
      'Good evening, I saw the implants ad',
      'How much is it?',
    ]);
  });

  test('offline, Send answers NeedsInternetFailure and writes nothing', () async {
    final SendReplyUsecase send = SendReplyUsecase(repo: repo, member: () => member);
    final Either<Failure, MessageEntity> r = await send(
      params: const ReplyParams(
        conversationId: InboxSeed.cvSara,
        clientId: 'a0000000-0000-4000-8000-000000000001',
        text: 'Our prices start at 500',
      ),
    );
    expect(r, const Left<Failure, MessageEntity>(NeedsInternetFailure()));
    expect(remote.calls, 0);
    final List<DbRow> rows = await t.db.getAll('SELECT id FROM messages');
    expect(rows, hasLength(4));

    // Older pages need the internet too.
    final Either<Failure, List<MessageEntity>> older = await repo.loadEarlier(
      conversationId: InboxSeed.cvSara,
      before: t.clock.now(),
    );
    expect(older.isLeft(), isTrue);
  });

  testWidgets('the reply box keeps the text when sending needs the internet', (
    WidgetTester tester,
  ) async {
    String draft = '';
    await pumpComponent(
      tester,
      Composer(
        block: ComposerBlock.none,
        online: true,
        draft: '',
        onDraft: (String d) => draft = d,
        onSend: (String _) async => const NeedsInternetFailure(),
        onSendByHand: null,
        manualLeft: 50,
      ),
    );
    await tester.enterText(find.byType(TextField), 'Our prices start at 500');
    await tester.tap(find.byKey(const ValueKey<String>('inbox_send')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Our prices start at 500'), findsOneWidget);
    expect(draft, 'Our prices start at 500');
  });

  test('the connection reads offline and not connected', () async {
    expect((await repo.watchOnline().first).getOrElse(() => true), isFalse);
    expect(
      (await repo.watchConnection().first).getOrElse(() => InboxConnection.none).connected,
      isFalse,
    );
  });
}
