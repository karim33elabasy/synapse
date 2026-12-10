import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_entity.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_extras.dart';
import 'package:synapse/features/inbox/domain/entities/message_entity.dart';
import 'package:synapse/features/inbox/domain/failures/inbox_failures.dart';
import 'package:synapse/features/inbox/domain/params/inbox_params.dart';
import 'package:synapse/features/inbox/domain/repo/inbox_repo.dart';
import 'package:synapse/features/inbox/domain/usecases/inbox_usecases.dart';
import 'package:synapse/features/inbox/domain/usecases/person_usecases.dart';
import 'package:synapse/features/inbox/presentation/manager/thread_actions.dart';
import 'package:synapse/features/inbox/presentation/manager/thread_cubit.dart';

import '../../../helpers/fake_clock.dart';

class _Repo extends Mock implements InboxRepo {}

/// Sending from a thread: the reply shows at once, then sent or failed with its reason.
void main() {
  setUpAll(() {
    registerFallbackValue(const ReplyParams(conversationId: '', clientId: '', text: ''));
  });

  late _Repo repo;
  late ThreadCubit cubit;
  const CurrentMember member = CurrentMember(
    memberId: 'me',
    displayName: 'Mona',
    roleKey: RoleKey.receptionist,
    permissions: <Permission>{Permission.inboxView, Permission.inboxReply},
  );

  setUp(() async {
    repo = _Repo();
    when(() => repo.watchConversation(id: 'cv1')).thenAnswer(
      (_) => Stream<Either<Failure, ConversationEntity?>>.value(
        const Right<Failure, ConversationEntity?>(ConversationEntity.fake),
      ),
    );
    when(() => repo.watchMessages(conversationId: 'cv1')).thenAnswer(
      (_) => Stream<Either<Failure, List<MessageEntity>>>.value(
        const Right<Failure, List<MessageEntity>>(<MessageEntity>[]),
      ),
    );
    when(
      () => repo.watchOnline(),
    ).thenAnswer((_) => Stream<Either<Failure, bool>>.value(const Right<Failure, bool>(true)));
    when(() => repo.watchConnection()).thenAnswer(
      (_) => Stream<Either<Failure, InboxConnection>>.value(
        const Right<Failure, InboxConnection>(InboxConnection(connected: true)),
      ),
    );
    when(
      () => repo.watchManualLeftToday(),
    ).thenAnswer((_) => Stream<Either<Failure, int>>.value(const Right<Failure, int>(50)));
    CurrentMember? who() => member;
    cubit = ThreadCubit(
      conversationId: 'cv1',
      clock: FakeClockService(DateTime.utc(2026, 11, 23, 10)),
      actions: ThreadActions(
        watchConversation: WatchConversationUsecase(repo: repo),
        watchThread: WatchThreadUsecase(repo: repo),
        watchOnline: WatchInboxOnlineUsecase(repo: repo),
        watchConnection: WatchInboxConnectionUsecase(repo: repo),
        watchManualLeft: WatchManualLeftUsecase(repo: repo),
        markRead: MarkConversationReadUsecase(repo: repo),
        sendReply: SendReplyUsecase(repo: repo, member: who),
        resend: ResendMessageUsecase(repo: repo, member: who),
        loadEarlier: LoadEarlierMessagesUsecase(repo: repo),
        openMedia: OpenMediaUsecase(repo: repo),
        openMediaExternally: OpenMediaExternallyUsecase(repo: repo),
        startManual: StartManualMessageUsecase(repo: repo, member: who),
        openWhatsapp: OpenWhatsappUsecase(repo: repo),
        finishManual: FinishManualMessageUsecase(repo: repo),
        answerPendingPhone: AnswerPendingPhoneUsecase(repo: repo),
        attach: AttachConversationUsecase(repo: repo),
        sharedPeople: SharedPeopleUsecase(repo: repo),
      ),
    )..start();
    await Future<void>.delayed(Duration.zero);
  });
  tearDown(() => cubit.close());

  test('a sent reply stays shown as sent until sync brings it', () async {
    when(() => repo.sendReply(params: any(named: 'params'))).thenAnswer((Invocation i) async {
      final ReplyParams p = i.namedArguments[#params] as ReplyParams;
      return Right<Failure, MessageEntity>(
        MessageEntity(
          id: p.clientId,
          conversationId: p.conversationId,
          ours: true,
          occurredAt: DateTime.utc(2026, 11, 23, 10),
          body: p.text,
          state: MessageState.sent,
        ),
      );
    });
    expect(await cubit.send(' Hello '), isNull);
    expect(cubit.state.messages.single.body, 'Hello');
    expect(cubit.state.messages.single.state, MessageState.sent);
  });

  test('a refusal leaves a failed bubble with its reason; Send again uses the same id', () async {
    when(
      () => repo.sendReply(params: any(named: 'params')),
    ).thenAnswer((_) async => Left<Failure, MessageEntity>(InboxSendFailure.of('window_closed')));
    expect(await cubit.send('Hello'), isNull);
    final MessageEntity failed = cubit.state.messages.single;
    expect(failed.state, MessageState.failed);
    expect(failed.failureCode, 'window_closed');

    await cubit.sendAgain(failed);
    final ReplyParams again =
        verify(() => repo.sendReply(params: captureAny(named: 'params'))).captured.last
            as ReplyParams;
    expect(again.clientId, failed.id);
  });

  test('no internet: nothing stays in the thread and the failure goes back to the box', () async {
    when(
      () => repo.sendReply(params: any(named: 'params')),
    ).thenAnswer((_) async => const Left<Failure, MessageEntity>(NeedsInternetFailure()));
    expect(await cubit.send('Hello'), const NeedsInternetFailure());
    expect(cubit.state.messages, isEmpty);
  });
}
