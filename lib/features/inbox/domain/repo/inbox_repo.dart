import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_entity.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_extras.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_filter.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_person.dart';
import 'package:synapse/features/inbox/domain/entities/message_entity.dart';
import 'package:synapse/features/inbox/domain/params/inbox_params.dart';

/// The Inbox (specs/016 US1). Reading is local and works offline; sending, older pages, media and
/// the few server answers need the internet and give [NeedsInternetFailure] without it.
abstract class InboxRepo {
  /// The live list for [filter], from the top down to [until] (the first page when null).
  Stream<Either<Failure, List<ConversationEntity>>> watchConversations({
    required InboxFilter filter,
    InboxCursor? until,
  });

  /// Where the next page of 50 ends after the row [afterId] (the last one shown; from the top when
  /// null); null when there is no more.
  Future<Either<Failure, InboxCursor?>> nextPage({required InboxFilter filter, String? afterId});

  /// How many conversations wait for a reply (the rail badge and the Waiting tab).
  Stream<Either<Failure, int>> watchWaitingCount();

  /// How many conversations wait longer than the reply limit (they are Reply lines in Do now).
  Stream<Either<Failure, int>> watchOverdueCount();

  /// How many conversations hold a message of ours that was not delivered (the Not delivered tab).
  Stream<Either<Failure, int>> watchNotDeliveredCount();

  /// One conversation, live; null when it is not on this PC.
  Stream<Either<Failure, ConversationEntity?>> watchConversation({required String id});

  /// The synced messages of a conversation (the last 30 days), oldest first.
  Stream<Either<Failure, List<MessageEntity>>> watchMessages({required String conversationId});

  /// Online: up to 50 messages older than [before], oldest first.
  Future<Either<Failure, List<MessageEntity>>> loadEarlier({
    required String conversationId,
    required DateTime before,
  });

  /// Online: sends a reply as the working member. The same [ReplyParams.clientId] twice is one
  /// message.
  Future<Either<Failure, MessageEntity>> sendReply({required ReplyParams params});

  /// Online: sends an approved template when the window is closed (specs/017 FR-023); the same client id twice is
  /// one message.
  Future<Either<Failure, MessageEntity>> sendTemplate({required SendTemplateParams params});

  /// Online: sends a failed message again with a new client id.
  Future<Either<Failure, MessageEntity>> resend({required ResendParams params});

  /// Online: the file of a media message.
  Future<Either<Failure, MediaFile>> openMedia({required String messageId});

  /// Opens a file in the system's app from a temporary copy (deleted by [discardMediaFiles]).
  Future<Either<Failure, Unit>> openMediaExternally({required MediaFile file});

  /// Deletes every temporary media copy.
  Future<Either<Failure, Unit>> discardMediaFiles();

  /// Sets the conversation's unread count to 0 (uploads as `unread_count`).
  Future<Either<Failure, Unit>> markRead({required String conversationId});

  /// Live: whether this PC is connected to the clinic's server now.
  Stream<Either<Failure, bool>> watchOnline();

  /// Live: the clinic's WhatsApp connection.
  Stream<Either<Failure, InboxConnection>> watchConnection();

  /// The person of a conversation (or of a profile), live.
  Stream<Either<Failure, InboxPerson?>> watchPerson({required String contactId});

  /// Online: the "Do not message" switch (`set_do_not_message`).
  Future<Either<Failure, Unit>> setDoNotMessage({required DoNotMessageParams params});

  /// Online: "WhatsApp on this number" by hand (`set_wa_state`).
  Future<Either<Failure, Unit>> setWaState({required WaStateParams params});

  /// Online: "Is this their number?" (`answer_pending_phone`).
  Future<Either<Failure, Unit>> answerPendingPhone({required PendingPhoneParams params});

  /// Online: "Who is writing?" (`attach_conversation`); a null contact makes a new lead.
  Future<Either<Failure, Unit>> attachConversation({required AttachParams params});

  /// The people who share the number of a conversation.
  Future<Either<Failure, List<SharedPerson>>> sharedPeople({required String conversationId});

  /// Manual messages left today on this clinic's limit.
  Stream<Either<Failure, int>> watchManualLeftToday();

  /// Writes the manual message locally (`manual_pending`) and returns the WhatsApp links.
  Future<Either<Failure, ManualDraft>> startManual({required ManualParams params});

  /// Opens WhatsApp with the first link that works.
  Future<Either<Failure, Unit>> openWhatsapp({required List<Uri> links});

  /// "Did the message go?": sent, or the number has no WhatsApp.
  Future<Either<Failure, Unit>> finishManual({required FinishManualParams params});

  /// True once per PC: show the note that answers reach the Inbox only when WhatsApp on this PC
  /// uses the clinic's number.
  Future<Either<Failure, bool>> takeManualNote();

  /// The last messages of a person, newest first (the profile's "Messages" section).
  Stream<Either<Failure, List<MessageEntity>>> watchPersonMessages({
    required String contactId,
    int limit = 3,
  });

  /// The conversation of a person, if any.
  Stream<Either<Failure, String?>> watchPersonConversation({required String contactId});

  /// New inbound messages no notice was raised for on this PC.
  Stream<Either<Failure, List<InboundNotice>>> watchUnnoticed();

  /// Marks messages as told about, so each is told once.
  Future<Either<Failure, Unit>> markNoticed({required List<String> messageIds});
}
