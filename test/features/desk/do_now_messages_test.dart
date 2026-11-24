import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/features/desk/data/local_duties_datasource.dart';
import 'package:synapse/features/desk/domain/do_now.dart';
import 'package:synapse/features/desk/domain/duties.dart';
import 'package:synapse/features/desk/domain/message_duties.dart';
import 'package:synapse/features/tasks/domain/task_entities.dart';

import '../../helpers/test_database.dart';
import '../inbox/inbox_seed.dart';

/// T047 (specs/016 US5): each message line of "Do now" appears for its reason, once, and leaves
/// when the reason ends; the lines are only for who sees the Inbox.
void main() {
  final DateTime now = DateTime.utc(2026, 11, 24, 10);

  List<DoNowItem> items(MessageDuties m, {DateTime? at, bool inbox = true, bool reply = true}) =>
      dutyItems(
        DeskDuties(messages: m),
        now: at ?? now,
        clinicMinute: 12 * 60,
        today: '2026-11-24',
        weekday: DateTime.tuesday,
        viewer: const TaskViewer(memberId: 'm-1', branchId: 'br-1'),
        phones: true,
        inbox: inbox,
        reply: reply,
      ).now;

  List<DoNowKind> kinds(List<DoNowItem> l) => l.map((DoNowItem i) => i.kind).toList();

  ConversationDuty conv({
    DateTime? waitingSince,
    DateTime? windowEndsAt,
    DateTime? freeEndsAt,
    bool lastOurs = false,
    String? pendingPhone,
  }) => ConversationDuty(
    conversationId: 'cv-1',
    address: '+201005550142',
    contactId: 'c-1',
    name: 'Sara',
    waitingSince: waitingSince,
    windowEndsAt: windowEndsAt,
    freeEndsAt: freeEndsAt,
    lastOurs: lastOurs,
    lastMessageAt: now.subtract(const Duration(hours: 1)),
    pendingPhone: pendingPhone,
  );

  test('reply: once past the clinic limit, gone when answered', () {
    MessageDuties waiting(Duration ago) => MessageDuties(
      replyLimitMinutes: 30,
      conversations: <ConversationDuty>[conv(waitingSince: now.subtract(ago))],
    );
    expect(kinds(items(waiting(const Duration(minutes: 20)))), isEmpty);
    final List<DoNowItem> due = items(waiting(const Duration(minutes: 38)));
    expect(kinds(due), <DoNowKind>[DoNowKind.reply]);
    expect(due.single.subjectId, 'cv-1');
    expect(due.single.action, DoNowAction.openConversation);
    // The same reason a minute later: still one line, with the same id (no flicker).
    final List<DoNowItem> later = items(
      waiting(const Duration(minutes: 38)),
      at: now.add(const Duration(minutes: 1)),
    );
    expect(later.single.id, due.single.id);
    // Answered: waiting_since is cleared.
    expect(items(MessageDuties(conversations: <ConversationDuty>[conv()])), isEmpty);
  });

  test('hot lead: after two quiet hours; a message or a call outcome takes it away', () {
    MessageDuties hot(DateTime? lastContact) => MessageDuties(
      hotLeads: <HotLeadDuty>[
        HotLeadDuty(
          contactId: 'c-1',
          name: 'Sara',
          conversationId: 'cv-1',
          hotSince: now.subtract(const Duration(hours: 3)),
          lastContactAt: lastContact,
        ),
      ],
    );
    final List<DoNowItem> due = items(hot(null));
    expect(kinds(due), <DoNowKind>[DoNowKind.hotLead]);
    expect(due.single.action, DoNowAction.callDone);
    expect(kinds(items(hot(now.subtract(const Duration(hours: 3))))), <DoNowKind>[
      DoNowKind.hotLead,
    ]);
    expect(items(hot(now.subtract(const Duration(minutes: 30)))), isEmpty);
    expect(items(const MessageDuties()), isEmpty);
  });

  test('confirm number: while a typed number waits for an answer', () {
    final List<DoNowItem> due = items(
      MessageDuties(conversations: <ConversationDuty>[conv(pendingPhone: '+201001234567')]),
    );
    expect(kinds(due), <DoNowKind>[DoNowKind.confirmNumber]);
    expect(due.single.detail, '+201001234567');
    expect(items(MessageDuties(conversations: <ConversationDuty>[conv()])), isEmpty);
  });

  test('window closing: our message unanswered and the free window ends within 5 hours', () {
    MessageDuties closing(Duration left, {bool ours = true}) => MessageDuties(
      conversations: <ConversationDuty>[conv(windowEndsAt: now.add(left), lastOurs: ours)],
    );
    final List<DoNowItem> due = items(closing(const Duration(hours: 4)));
    expect(kinds(due), <DoNowKind>[DoNowKind.windowClosing]);
    expect(due.single.until, now.add(const Duration(hours: 4)));
    expect(items(closing(const Duration(hours: 7))), isEmpty);
    expect(items(closing(const Duration(hours: -1))), isEmpty);
    // They answered (the last message is theirs): no longer "with no reply".
    expect(items(closing(const Duration(hours: 4), ours: false)), isEmpty);
    // The free entry window still runs for days: messages stay free.
    expect(
      items(
        MessageDuties(
          conversations: <ConversationDuty>[
            conv(
              windowEndsAt: now.add(const Duration(hours: 4)),
              freeEndsAt: now.add(const Duration(days: 2)),
              lastOurs: true,
            ),
          ],
        ),
      ),
      isEmpty,
    );
  });

  test('update number and send by hand: one line each while the reason lasts', () {
    const MessageDuties m = MessageDuties(
      unreachable: <UnreachableDuty>[
        UnreachableDuty(contactId: 'c-2', name: 'Mona', phone: '+201005550111'),
      ],
    );
    expect(kinds(items(m)), <DoNowKind>[DoNowKind.updateNumber]);
    expect(items(const MessageDuties()), isEmpty);

    final MessageDuties manual = MessageDuties(
      manual: <ManualDuty>[
        ManualDuty(
          messageId: 'msg-1',
          contactId: 'c-3',
          name: 'Ali',
          phone: '+201005550123',
          text: 'Your results are ready',
          createdAt: now.subtract(const Duration(minutes: 5)),
        ),
      ],
    );
    final List<DoNowItem> due = items(manual);
    expect(kinds(due), <DoNowKind>[DoNowKind.sendByHand]);
    expect(due.single.detail, 'Your results are ready');
    expect(due.single.action, DoNowAction.sendByHand);
    // Marked sent: the row is no longer manual_pending.
    expect(items(const MessageDuties()), isEmpty);
    // Sending by hand needs inbox.reply.
    expect(items(manual, reply: false), isEmpty);
  });

  test('specs/017 flow call: due, for who replies, and only for its role when it has one', () {
    MessageDuties calls({Duration dueIn = Duration.zero, String? role}) => MessageDuties(
      flowCalls: <FlowCallDuty>[
        FlowCallDuty(
          taskId: 'task-1',
          contactId: 'c-4',
          name: 'Ali',
          dueAt: now.add(dueIn),
          topic: const BothNames(en: 'the crown'),
          note: 'Ask about the pain',
          roleId: role,
          flow: const BothNames(en: 'Crown after root canal', ar: 'تاج بعد علاج العصب'),
        ),
      ],
    );
    final List<DoNowItem> due = items(calls());
    expect(kinds(due), <DoNowKind>[DoNowKind.flowCall]);
    expect(due.single.subjectId, 'task-1');
    expect(due.single.action, DoNowAction.flowCallDone);
    expect(due.single.flow?.inLang('ar'), 'تاج بعد علاج العصب');
    expect(due.single.topic?.inLang('ar'), 'the crown');
    expect(due.single.detail, 'Ask about the pain');
    // Not due yet, another role's, or a member who cannot reply: no line.
    expect(items(calls(dueIn: const Duration(hours: 1))), isEmpty);
    expect(items(calls(role: 'role-other')), isEmpty);
    expect(items(calls(), reply: false), isEmpty);
  });

  test('specs/017 send by hand from a flow names the flow', () {
    final List<DoNowItem> due = items(
      MessageDuties(
        manual: <ManualDuty>[
          ManualDuty(
            messageId: 'msg-2',
            contactId: 'c-5',
            name: 'Huda',
            phone: '+201005550124',
            text: 'Your crown is ready',
            createdAt: now.subtract(const Duration(minutes: 3)),
            flow: const BothNames(en: 'Crown after root canal'),
          ),
        ],
      ),
    );
    expect(kinds(due), <DoNowKind>[DoNowKind.sendByHand]);
    expect(due.single.flow?.inLang('en'), 'Crown after root canal');
  });

  test('specs/017 check rating: a low-confidence AI rating, for who sees the Inbox', () {
    final MessageDuties m = MessageDuties(
      ratingChecks: <RatingCheckDuty>[
        RatingCheckDuty(conversationId: 'cv-9', who: 'Sara', ratedAt: now),
      ],
    );
    final List<DoNowItem> due = items(m, reply: false);
    expect(kinds(due), <DoNowKind>[DoNowKind.checkRating]);
    expect(due.single.action, DoNowAction.openConversation);
    expect(items(m, inbox: false), isEmpty);
    expect(items(const MessageDuties()), isEmpty);
  });

  test('specs/017 decision 2: no kind is about spending', () {
    expect(
      DoNowKind.values.where((DoNowKind k) => RegExp('spend|cost|cap').hasMatch(k.value)),
      isEmpty,
    );
  });

  test('only for who sees the Inbox; reply lines also need inbox.reply', () {
    final MessageDuties m = MessageDuties(
      conversations: <ConversationDuty>[
        conv(waitingSince: now.subtract(const Duration(hours: 1)), pendingPhone: '+2010'),
      ],
    );
    expect(items(m, inbox: false), isEmpty);
    expect(kinds(items(m, reply: false)), <DoNowKind>[DoNowKind.confirmNumber]);
  });

  test('message lines rank just below money and arrivals', () {
    expect(DoNowKind.reply.index, greaterThan(DoNowKind.completeOnArrival.index));
    expect(DoNowKind.hotLead.index, lessThan(DoNowKind.conflictOpen.index));
    expect(DoNowKind.toPay.index, lessThan(DoNowKind.reply.index));
  });

  group('synced rows', () {
    late TestDatabase t;
    setUp(() async {
      t = await TestDatabase.open();
      await InboxSeed.seed(t.db, now: t.clock.now());
    });
    tearDown(() => t.dispose());

    test('are read as the Desk\'s message duties', () async {
      final LocalDutiesDatasource ds = LocalDutiesDatasource(
        db: t.db,
        clock: t.clock,
        identity: const TemporaryIdentity(),
      );
      final DeskDuties d = await ds
          .watch(branchId: 'br-1', memberId: InboxSeed.me, day: t.clock.now())
          .first;
      final MessageDuties m = d.messages;
      final ConversationDuty sara = m.conversation(InboxSeed.cvSara)!;
      expect(sara.name, 'Sara Ibrahim');
      expect(sara.waitingSince, t.clock.now().subtract(const Duration(minutes: 40)));
      expect(m.conversation(InboxSeed.cvOmar)!.lastOurs, isTrue);
      // Sara is a hot lead nobody wrote to yet.
      expect(m.hotLeads.single.contactId, InboxSeed.sara);
      expect(m.hotLeads.single.lastContactAt, isNull);

      final List<DoNowItem> lines = dutyItems(
        d,
        now: t.clock.now(),
        clinicMinute: 11 * 60,
        today: '2026-11-11',
        weekday: DateTime.wednesday,
        viewer: const TaskViewer(memberId: InboxSeed.me, branchId: 'br-1'),
        phones: true,
        inbox: true,
        reply: true,
      ).now;
      expect(
        kinds(lines),
        unorderedEquals(<DoNowKind>[DoNowKind.reply, DoNowKind.hotLead, DoNowKind.windowClosing]),
      );

      // A call outcome on Sara: the hot-lead line leaves.
      await ds.recordMessageOutcome(
        contactId: InboxSeed.sara,
        task: 'hot_lead',
        outcome: 'reached',
      );
      final DeskDuties after = await ds
          .watch(branchId: 'br-1', memberId: InboxSeed.me, day: t.clock.now())
          .first;
      expect(after.messages.hotLeads.single.lastContactAt, isNotNull);
      expect(
        messageItems(
          after.messages,
          now: t.clock.now(),
          reply: true,
        ).where((DoNowItem i) => i.kind == DoNowKind.hotLead),
        isEmpty,
      );
    });
  });
}
