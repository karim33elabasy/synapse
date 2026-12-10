import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/inbox/data/inbox_media_store.dart';
import 'package:synapse/features/inbox/data/inbox_models.dart';
import 'package:synapse/features/inbox/data/inbox_remote.dart';
import 'package:synapse/features/inbox/data/local_inbox_datasource.dart';
import 'package:synapse/features/inbox/data/local_person_datasource.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_entity.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_extras.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_filter.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_person.dart';
import 'package:synapse/features/inbox/domain/entities/message_entity.dart';
import 'package:synapse/features/inbox/domain/failures/inbox_failures.dart';
import 'package:synapse/features/inbox/domain/params/inbox_params.dart';
import 'package:synapse/features/inbox/domain/repo/inbox_repo.dart';
import 'package:synapse/features/inbox/domain/rules/inbox_rules.dart';

/// Local reads and writes, plus the online calls. Sending is the one online exception of the
/// offline-first app (constitution II): with no connection it answers [NeedsInternetFailure] at
/// once and nothing is written, so the composer keeps the text.
class InboxRepoImpl with RepoExecutor implements InboxRepo {
  const InboxRepoImpl({
    required this.local,
    required this.person,
    required this.remote,
    required this.media,
    required this.identity,
    required this.clock,
    required this.launch,
  });

  final LocalInboxDatasource local;
  final LocalPersonDatasource person;

  /// Null where the app has no server (tests, development): every online call needs the internet.
  final InboxRemote? remote;
  final InboxMediaStore? media;
  final CurrentIdentity identity;
  final ClockService clock;

  /// Opens a link in the system (`url_launcher`).
  final Future<bool> Function(Uri uri) launch;

  /// The remote, when this PC is connected now; otherwise "needs the internet".
  Future<InboxRemote> _online() async {
    final InboxRemote? r = remote;
    if (r == null || !await local.isOnline()) {
      throw const NeedsInternetException();
    }
    return r;
  }

  @override
  Stream<Either<Failure, List<ConversationEntity>>> watchConversations({
    required InboxFilter filter,
    InboxCursor? until,
  }) => executeStream(() => local.watchConversations(filter, until: until));

  @override
  Future<Either<Failure, InboxCursor?>> nextPage({required InboxFilter filter, String? afterId}) =>
      execute(() => local.nextPage(filter, afterId: afterId));

  @override
  Stream<Either<Failure, int>> watchWaitingCount() => executeStream(local.watchWaitingCount);

  @override
  Stream<Either<Failure, int>> watchOverdueCount() => executeStream(local.watchOverdueCount);

  @override
  Stream<Either<Failure, int>> watchNotDeliveredCount() =>
      executeStream(local.watchNotDeliveredCount);

  @override
  Stream<Either<Failure, ConversationEntity?>> watchConversation({required String id}) =>
      executeStream(() => local.watchConversation(id));

  @override
  Stream<Either<Failure, List<MessageEntity>>> watchMessages({required String conversationId}) =>
      executeStream(() => local.watchMessages(conversationId));

  @override
  Future<Either<Failure, List<MessageEntity>>> loadEarlier({
    required String conversationId,
    required DateTime before,
  }) => execute(() async {
    final InboxRemote r = await _online();
    final List<Map<String, Object?>> rows = await r.messagesBefore(
      memberId: identity.memberId,
      conversationId: conversationId,
      before: before,
    );
    return rows.reversed.map(InboxModels.message).toList(growable: false);
  });

  MessageEntity _sent(String id, String conversationId, String text, String state) => MessageEntity(
    id: id,
    conversationId: conversationId,
    ours: true,
    occurredAt: clock.now().toUtc(),
    body: text,
    state: MessageState.fromValue(state),
    senderMemberId: identity.memberId,
  );

  @override
  Future<Either<Failure, MessageEntity>> sendReply({required ReplyParams params}) =>
      execute(() async {
        final InboxRemote r = await _online();
        final String text = params.text.trim();
        final String state = await r.reply(
          memberId: identity.memberId,
          conversationId: params.conversationId,
          clientId: params.clientId,
          text: text,
          templateId: params.templateId,
        );
        return _sent(params.clientId, params.conversationId, text, state);
      });

  @override
  Future<Either<Failure, MessageEntity>> sendTemplate({required SendTemplateParams params}) =>
      execute(() async {
        final InboxRemote r = await _online();
        final String state = await r.sendTemplate(
          memberId: identity.memberId,
          conversationId: params.conversationId,
          clientId: params.clientId,
          templateId: params.templateId,
          values: params.values,
        );
        return _sent(params.clientId, params.conversationId, params.preview, state);
      });

  @override
  Future<Either<Failure, MessageEntity>> resend({required ResendParams params}) =>
      execute(() async {
        final InboxRemote r = await _online();
        final String state = await r.resend(
          memberId: identity.memberId,
          messageId: params.messageId,
          clientId: params.clientId,
        );
        return _sent(params.clientId, '', '', state);
      });

  @override
  Future<Either<Failure, MediaFile>> openMedia({required String messageId}) => execute(() async {
    final InboxRemote r = await _online();
    return r.media(memberId: identity.memberId, messageId: messageId);
  });

  @override
  Future<Either<Failure, Unit>> openMediaExternally({required MediaFile file}) => execute(() async {
    final InboxMediaStore? m = media;
    if (m == null || !await m.open(file)) {
      throw const CannotOpenLinkFailure();
    }
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> discardMediaFiles() => execute(() async {
    await media?.discardAll();
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> markRead({required String conversationId}) => execute(() async {
    await local.markRead(conversationId);
    return unit;
  });

  @override
  Stream<Either<Failure, bool>> watchOnline() => executeStream(local.watchOnline);

  @override
  Stream<Either<Failure, InboxConnection>> watchConnection() =>
      executeStream(local.watchConnection);

  @override
  Stream<Either<Failure, InboxPerson?>> watchPerson({required String contactId}) =>
      executeStream(() => person.watchPerson(contactId));

  @override
  Future<Either<Failure, Unit>> setDoNotMessage({required DoNotMessageParams params}) =>
      execute(() async {
        await (await _online()).setDoNotMessage(
          memberId: identity.memberId,
          contactId: params.contactId,
          value: params.value,
          reason: params.reason,
        );
        return unit;
      });

  @override
  Future<Either<Failure, Unit>> setWaState({required WaStateParams params}) => execute(() async {
    await (await _online()).setWaState(
      memberId: identity.memberId,
      contactId: params.contactId,
      state: params.state.value,
    );
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> answerPendingPhone({required PendingPhoneParams params}) =>
      execute(() async {
        await (await _online()).answerPendingPhone(
          memberId: identity.memberId,
          conversationId: params.conversationId,
          yes: params.yes,
        );
        return unit;
      });

  @override
  Future<Either<Failure, Unit>> attachConversation({required AttachParams params}) =>
      execute(() async {
        await (await _online()).attachConversation(
          memberId: identity.memberId,
          conversationId: params.conversationId,
          contactId: params.contactId,
        );
        return unit;
      });

  @override
  Future<Either<Failure, List<SharedPerson>>> sharedPeople({required String conversationId}) =>
      execute(() => person.sharedPeople(conversationId));

  @override
  Stream<Either<Failure, int>> watchManualLeftToday() => executeStream(local.watchManualLeftToday);

  @override
  Future<Either<Failure, ManualDraft>> startManual({required ManualParams params}) =>
      execute(() async {
        if (await local.watchManualLeftToday().first <= 0) {
          throw const ManualLimitFailure();
        }
        if (await local.doNotMessage(params.contactId)) {
          throw InboxSendFailure.of('do_not_message');
        }
        final List<Uri> links = InboxRules.whatsappLinks(params.phone, params.text.trim());
        if (links.isEmpty) {
          throw const CannotOpenLinkFailure();
        }
        await local.insertManual(params);
        return ManualDraft(messageId: params.messageId, links: links);
      });

  @override
  Future<Either<Failure, Unit>> openWhatsapp({required List<Uri> links}) => execute(() async {
    for (final Uri u in links) {
      try {
        if (await launch(u)) {
          return unit;
        }
      } on Object {
        // try the next link
      }
    }
    throw const CannotOpenLinkFailure();
  });

  @override
  Future<Either<Failure, Unit>> finishManual({required FinishManualParams params}) =>
      execute(() async {
        await local.finishManual(params);
        return unit;
      });

  @override
  Future<Either<Failure, bool>> takeManualNote() => execute(local.takeManualNote);

  @override
  Stream<Either<Failure, List<MessageEntity>>> watchPersonMessages({
    required String contactId,
    int limit = 3,
  }) => executeStream(() => local.watchPersonMessages(contactId, limit));

  @override
  Stream<Either<Failure, String?>> watchPersonConversation({required String contactId}) =>
      executeStream(() => local.watchPersonConversation(contactId));

  @override
  Stream<Either<Failure, List<InboundNotice>>> watchUnnoticed() =>
      executeStream(local.watchUnnoticed);

  @override
  Future<Either<Failure, Unit>> markNoticed({required List<String> messageIds}) =>
      execute(() async {
        await local.markNoticed(messageIds);
        return unit;
      });
}
