import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_entity.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_extras.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_filter.dart';
import 'package:synapse/features/inbox/domain/entities/message_entity.dart';
import 'package:synapse/features/inbox/domain/params/inbox_params.dart';
import 'package:synapse/features/inbox/domain/repo/inbox_repo.dart';
import 'package:synapse/features/inbox/domain/rules/inbox_rules.dart';

/// The list for a tab and filter, down to a page's end.
class WatchConversationsUsecase
    extends StreamUsecase<List<ConversationEntity>, ({InboxFilter filter, InboxCursor? until})> {
  const WatchConversationsUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Stream<Either<Failure, List<ConversationEntity>>> call({
    required ({InboxFilter filter, InboxCursor? until}) params,
  }) => repo.watchConversations(filter: params.filter, until: params.until);
}

/// Where the next page of 50 ends (keyset), or null when there is no more.
class NextInboxPageUsecase
    extends MainUsecase<InboxCursor?, ({InboxFilter filter, String? afterId})> {
  const NextInboxPageUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Future<Either<Failure, InboxCursor?>> call({
    required ({InboxFilter filter, String? afterId}) params,
  }) => repo.nextPage(filter: params.filter, afterId: params.afterId);
}

class WatchWaitingCountUsecase extends StreamUsecase<int, NoParams> {
  const WatchWaitingCountUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Stream<Either<Failure, int>> call({required NoParams params}) => repo.watchWaitingCount();
}

class WatchOverdueRepliesUsecase extends StreamUsecase<int, NoParams> {
  const WatchOverdueRepliesUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Stream<Either<Failure, int>> call({required NoParams params}) => repo.watchOverdueCount();
}

class WatchNotDeliveredCountUsecase extends StreamUsecase<int, NoParams> {
  const WatchNotDeliveredCountUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Stream<Either<Failure, int>> call({required NoParams params}) => repo.watchNotDeliveredCount();
}

class WatchConversationUsecase extends StreamUsecase<ConversationEntity?, String> {
  const WatchConversationUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Stream<Either<Failure, ConversationEntity?>> call({required String params}) =>
      repo.watchConversation(id: params);
}

/// A thread's synced messages (the last 30 days), oldest first.
class WatchThreadUsecase extends StreamUsecase<List<MessageEntity>, String> {
  const WatchThreadUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Stream<Either<Failure, List<MessageEntity>>> call({required String params}) =>
      repo.watchMessages(conversationId: params);
}

/// Online: older messages than the first one shown.
class LoadEarlierMessagesUsecase
    extends MainUsecase<List<MessageEntity>, ({String conversationId, DateTime before})> {
  const LoadEarlierMessagesUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Future<Either<Failure, List<MessageEntity>>> call({
    required ({String conversationId, DateTime before}) params,
  }) => repo.loadEarlier(conversationId: params.conversationId, before: params.before);
}

/// Needs `inbox.reply`, a text of 1 to 4,096 characters, and the internet.
class SendReplyUsecase extends MainUsecase<MessageEntity, ReplyParams> {
  const SendReplyUsecase({required this.repo, required this.member});

  final InboxRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, MessageEntity>> call({required ReplyParams params}) async {
    if (!(member()?.can(Permission.inboxReply) ?? false)) {
      return const Left<Failure, MessageEntity>(NotAllowedFailure());
    }
    if (!InboxRules.canSend(params.text)) {
      return const Left<Failure, MessageEntity>(
        ValidationFailure(field: 'text', messageKey: InboxStrings.composerTooLong),
      );
    }
    return repo.sendReply(params: params);
  }
}

/// The Inbox's template send when the window is closed (specs/017 FR-023, `inbox.reply`).
class SendTemplateUsecase extends MainUsecase<MessageEntity, SendTemplateParams> {
  const SendTemplateUsecase({required this.repo, required this.member});

  final InboxRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, MessageEntity>> call({required SendTemplateParams params}) async {
    if (!(member()?.can(Permission.inboxReply) ?? false)) {
      return const Left<Failure, MessageEntity>(NotAllowedFailure());
    }
    return repo.sendTemplate(params: params);
  }
}

class ResendMessageUsecase extends MainUsecase<MessageEntity, ResendParams> {
  const ResendMessageUsecase({required this.repo, required this.member});

  final InboxRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, MessageEntity>> call({required ResendParams params}) async {
    if (!(member()?.can(Permission.inboxReply) ?? false)) {
      return const Left<Failure, MessageEntity>(NotAllowedFailure());
    }
    return repo.resend(params: params);
  }
}

class OpenMediaUsecase extends MainUsecase<MediaFile, String> {
  const OpenMediaUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Future<Either<Failure, MediaFile>> call({required String params}) =>
      repo.openMedia(messageId: params);
}

class OpenMediaExternallyUsecase extends MainUsecase<Unit, MediaFile> {
  const OpenMediaExternallyUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required MediaFile params}) =>
      repo.openMediaExternally(file: params);
}

class DiscardMediaFilesUsecase extends MainUsecase<Unit, NoParams> {
  const DiscardMediaFilesUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required NoParams params}) => repo.discardMediaFiles();
}

class MarkConversationReadUsecase extends MainUsecase<Unit, String> {
  const MarkConversationReadUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required String params}) =>
      repo.markRead(conversationId: params);
}

class WatchInboxOnlineUsecase extends StreamUsecase<bool, NoParams> {
  const WatchInboxOnlineUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Stream<Either<Failure, bool>> call({required NoParams params}) => repo.watchOnline();
}

class WatchInboxConnectionUsecase extends StreamUsecase<InboxConnection, NoParams> {
  const WatchInboxConnectionUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Stream<Either<Failure, InboxConnection>> call({required NoParams params}) =>
      repo.watchConnection();
}

/// The last messages of a person, newest first (profile "Messages").
class WatchPersonMessagesUsecase extends StreamUsecase<List<MessageEntity>, String> {
  const WatchPersonMessagesUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Stream<Either<Failure, List<MessageEntity>>> call({required String params}) =>
      repo.watchPersonMessages(contactId: params);
}

class WatchPersonConversationUsecase extends StreamUsecase<String?, String> {
  const WatchPersonConversationUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Stream<Either<Failure, String?>> call({required String params}) =>
      repo.watchPersonConversation(contactId: params);
}

/// New inbound messages this PC has not told about yet.
class WatchUnnoticedMessagesUsecase extends StreamUsecase<List<InboundNotice>, NoParams> {
  const WatchUnnoticedMessagesUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Stream<Either<Failure, List<InboundNotice>>> call({required NoParams params}) =>
      repo.watchUnnoticed();
}

class MarkMessagesNoticedUsecase extends MainUsecase<Unit, List<String>> {
  const MarkMessagesNoticedUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required List<String> params}) =>
      repo.markNoticed(messageIds: params);
}
