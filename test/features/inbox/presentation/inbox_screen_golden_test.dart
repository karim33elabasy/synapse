import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_entity.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_extras.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_filter.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_person.dart';
import 'package:synapse/features/inbox/domain/entities/message_entity.dart';
import 'package:synapse/features/inbox/domain/repo/inbox_repo.dart';
import 'package:synapse/features/inbox/domain/usecases/inbox_usecases.dart';
import 'package:synapse/features/inbox/domain/usecases/person_usecases.dart';
import 'package:synapse/features/inbox/presentation/inbox_factory.dart';
import 'package:synapse/features/inbox/presentation/inbox_screen.dart';
import 'package:synapse/features/inbox/presentation/manager/inbox_list_cubit.dart';
import 'package:synapse/features/inbox/presentation/manager/person_cubit.dart';
import 'package:synapse/features/inbox/presentation/manager/thread_actions.dart';
import 'package:synapse/features/inbox/presentation/manager/thread_cubit.dart';
import 'package:synapse/features/tags/domain/entities/tag.dart';
import 'package:synapse/features/tags/domain/repo/tags_repo.dart';
import 'package:synapse/features/tags/domain/usecases/tags_usecases.dart';

import '../../../helpers/fake_clock.dart';
import '../../../helpers/pump_app.dart';

class _Repo extends Mock implements InboxRepo {}

class _Tags extends Mock implements TagsRepo {}

final DateTime _now = DateTime.utc(2026, 11, 23, 12, 48);

Stream<Either<Failure, T>> _one<T>(T v) => Stream<Either<Failure, T>>.value(Right<Failure, T>(v));

/// The Inbox at the 1366 reception PC (two panes), in English and Arabic: the one screen picture
/// the contract asks for. Sample people and numbers are made up.
void main() {
  setUpAll(() {
    registerFallbackValue(const InboxFilter());
  });

  for (final Locale l in const <Locale>[Locale('en'), Locale('ar')]) {
    testWidgets('inbox ${l.languageCode} 1366', (WidgetTester tester) async {
      final bool ar = l.languageCode == 'ar';
      String t(String en, String a) => ar ? a : en;
      final _Repo repo = _Repo();
      final List<ConversationEntity> rows = <ConversationEntity>[
        ConversationEntity(
          id: 'cv1',
          identityId: 'i1',
          address: '+201005550142',
          contactId: 'c1',
          name: t('Sara Ibrahim', 'سارة إبراهيم'),
          isLead: true,
          lastMessageAt: _now.subtract(const Duration(minutes: 7)),
          preview: t('How much is it? Can I pay in instalments?', 'السعر كام؟ وفي تقسيط؟'),
          unreadCount: 2,
          temperature: InboxTemperature.hot,
          waState: WaState.confirmed,
          windowEndsAt: _now.add(const Duration(hours: 5, minutes: 12)),
          freeEndsAt: _now.add(const Duration(days: 2, hours: 4)),
          adHeadline: t('Implants offer', 'عرض الزراعة'),
        ),
        ConversationEntity(
          id: 'cv2',
          identityId: 'i2',
          address: '+201005550188',
          lastMessageAt: _now.subtract(const Duration(minutes: 38)),
          preview: t('Hello, I would like to book', 'السلام عليكم، عايز أحجز'),
          unreadCount: 1,
          temperature: InboxTemperature.notYet,
          waitingSince: _now.subtract(const Duration(minutes: 38)),
          windowEndsAt: _now.add(const Duration(hours: 23)),
        ),
        ConversationEntity(
          id: 'cv3',
          identityId: 'i3',
          address: '+201005550199',
          contactId: 'c3',
          name: t('Omar Sherif', 'عمر الشريف'),
          lastMessageAt: _now.subtract(const Duration(days: 1)),
          preview: t('Fine, see you on Saturday', 'تمام، هنستناك يوم السبت'),
          lastOurs: true,
          temperature: InboxTemperature.warm,
        ),
        ConversationEntity(
          id: 'cv4',
          identityId: 'i4',
          address: '+201005550177',
          contactId: 'c4',
          name: t('Mona Elsayed', 'منى السيد'),
          lastMessageAt: _now.subtract(const Duration(days: 5)),
          lastKind: MessageKind.image,
          temperature: InboxTemperature.cold,
        ),
      ];
      final List<MessageEntity> thread = <MessageEntity>[
        MessageEntity(
          id: 'm1',
          conversationId: 'cv1',
          ours: false,
          occurredAt: _now.subtract(const Duration(minutes: 28)),
          body: t(
            'Good evening, I saw the implants ad. Can I know the details?',
            'مساء الخير، شفت إعلان الزراعة. ممكن أعرف التفاصيل؟',
          ),
        ),
        MessageEntity(
          id: 'm2',
          conversationId: 'cv1',
          ours: true,
          occurredAt: _now.subtract(const Duration(minutes: 24)),
          body: t(
            'Hello Sara. Implants start with a check-up and an X-ray. Shall we book one this week?',
            'أهلاً يا أستاذة سارة. الزراعة بتبدأ بكشف وأشعة. تحبي نحجزلك كشف الأسبوع ده؟',
          ),
          state: MessageState.read,
        ),
        MessageEntity(
          id: 'm3',
          conversationId: 'cv1',
          ours: false,
          occurredAt: _now.subtract(const Duration(minutes: 10)),
          kind: MessageKind.image,
          mediaId: 'meta1',
          mediaMime: 'image/jpeg',
          body: t('An old X-ray of mine', 'دي أشعة قديمة عندي'),
        ),
        MessageEntity(
          id: 'm4',
          conversationId: 'cv1',
          ours: false,
          occurredAt: _now.subtract(const Duration(minutes: 7)),
          body: t('How much is it? Can I pay in instalments?', 'السعر كام؟ وفي تقسيط؟'),
        ),
        MessageEntity(
          id: 'm5',
          conversationId: 'cv1',
          ours: true,
          occurredAt: _now.subtract(const Duration(minutes: 6)),
          body: t('I will send you the prices now', 'هبعتلك الأسعار حالاً'),
          state: MessageState.failed,
          failureCode: 'meta_131000',
        ),
      ];
      when(
        () => repo.watchConversations(
          filter: any(named: 'filter'),
          until: any(named: 'until'),
        ),
      ).thenAnswer((_) => _one<List<ConversationEntity>>(rows));
      when(() => repo.watchWaitingCount()).thenAnswer((_) => _one<int>(2));
      when(() => repo.watchOnline()).thenAnswer((_) => _one<bool>(true));
      when(
        () => repo.watchConnection(),
      ).thenAnswer((_) => _one<InboxConnection>(const InboxConnection(connected: true)));
      when(() => repo.watchManualLeftToday()).thenAnswer((_) => _one<int>(50));
      when(
        () => repo.watchConversation(id: 'cv1'),
      ).thenAnswer((_) => _one<ConversationEntity?>(rows.first));
      when(
        () => repo.watchMessages(conversationId: 'cv1'),
      ).thenAnswer((_) => _one<List<MessageEntity>>(thread));
      when(() => repo.watchPerson(contactId: 'c1')).thenAnswer(
        (_) => _one<InboxPerson?>(
          InboxPerson(contactId: 'c1', name: rows.first.name!, phone: rows.first.address),
        ),
      );

      final _Tags tags = _Tags();
      when(
        () => tags.watchCatalogue(includeArchived: false),
      ).thenAnswer((_) => _one<List<TagEntity>>(<TagEntity>[]));
      final FakeClockService clock = FakeClockService(_now);
      final ThreadActions actions = ThreadActions(
        watchConversation: WatchConversationUsecase(repo: repo),
        watchThread: WatchThreadUsecase(repo: repo),
        watchOnline: WatchInboxOnlineUsecase(repo: repo),
        watchConnection: WatchInboxConnectionUsecase(repo: repo),
        watchManualLeft: WatchManualLeftUsecase(repo: repo),
        markRead: MarkConversationReadUsecase(repo: repo),
        sendReply: SendReplyUsecase(repo: repo, member: () => null),
        resend: ResendMessageUsecase(repo: repo, member: () => null),
        loadEarlier: LoadEarlierMessagesUsecase(repo: repo),
        openMedia: OpenMediaUsecase(repo: repo),
        openMediaExternally: OpenMediaExternallyUsecase(repo: repo),
        startManual: StartManualMessageUsecase(repo: repo, member: () => null),
        openWhatsapp: OpenWhatsappUsecase(repo: repo),
        finishManual: FinishManualMessageUsecase(repo: repo),
        answerPendingPhone: AnswerPendingPhoneUsecase(repo: repo),
        attach: AttachConversationUsecase(repo: repo),
        sharedPeople: SharedPeopleUsecase(repo: repo),
      );
      when(
        () => repo.markRead(conversationId: 'cv1'),
      ).thenAnswer((_) async => const Right<Failure, Unit>(unit));
      final InboxListCubit list = InboxListCubit(
        clock: clock,
        watchConversationsUsecase: WatchConversationsUsecase(repo: repo),
        nextInboxPageUsecase: NextInboxPageUsecase(repo: repo),
        watchWaitingCountUsecase: WatchWaitingCountUsecase(repo: repo),
        watchInboxConnectionUsecase: WatchInboxConnectionUsecase(repo: repo),
        watchInboxOnlineUsecase: WatchInboxOnlineUsecase(repo: repo),
      )..start();
      final InboxFactory factory = InboxFactory(
        createList: () => list,
        createThread: (String id) =>
            ThreadCubit(conversationId: id, clock: clock, actions: actions),
        createPerson: (String id) => PersonCubit(
          contactId: id,
          watchInboxPersonUsecase: WatchInboxPersonUsecase(repo: repo),
          watchTagCatalogueUsecase: WatchTagCatalogueUsecase(repo: tags),
          tagPersonUsecase: TagPersonUsecase(repo: tags, member: () => null),
          untagPersonUsecase: UntagPersonUsecase(repo: tags, member: () => null),
          setDoNotMessageUsecase: SetDoNotMessageUsecase(repo: repo, member: () => null),
        ),
        canReply: true,
        canTag: true,
        canEditPerson: true,
      );
      final GoRouter router = GoRouter(
        routes: <RouteBase>[
          GoRoute(
            path: '/',
            builder: (_, _) => BlocProvider<InboxListCubit>.value(
              value: list,
              child: Scaffold(
                body: InboxScreen(
                  factory: factory,
                  conversationId: 'cv1',
                  onOpen: (_) {},
                  onBackToList: () {},
                  onOpenProfile: (_) {},
                ),
              ),
            ),
          ),
        ],
      );
      await pumpApp(tester, router: router, locale: l, size: const Size(1366, 768), settle: false);
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('images/inbox_${l.languageCode}_1366.png'),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      // Not awaited: inside the test's fake clock a cubit's close never completes.
      unawaited(list.close());
      await tester.pump();
    });
  }
}
