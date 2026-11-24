import 'package:synapse/features/automation/domain/usecases/template_usecases.dart';
import 'package:synapse/features/inbox/domain/usecases/inbox_usecases.dart';
import 'package:synapse/features/inbox/domain/usecases/person_usecases.dart';

/// The use cases one open conversation needs, handed over together by the route.
class ThreadActions {
  const ThreadActions({
    required this.watchConversation,
    required this.watchThread,
    required this.watchOnline,
    required this.watchConnection,
    required this.watchManualLeft,
    required this.markRead,
    required this.sendReply,
    required this.resend,
    required this.loadEarlier,
    required this.openMedia,
    required this.openMediaExternally,
    required this.startManual,
    required this.openWhatsapp,
    required this.finishManual,
    required this.answerPendingPhone,
    required this.attach,
    required this.sharedPeople,
    this.takeManualNote,
    this.watchTemplates,
    this.templateValues,
    this.sendTemplate,
  });

  final WatchConversationUsecase watchConversation;
  final WatchThreadUsecase watchThread;
  final WatchInboxOnlineUsecase watchOnline;
  final WatchInboxConnectionUsecase watchConnection;
  final WatchManualLeftUsecase watchManualLeft;
  final MarkConversationReadUsecase markRead;
  final SendReplyUsecase sendReply;
  final ResendMessageUsecase resend;
  final LoadEarlierMessagesUsecase loadEarlier;
  final OpenMediaUsecase openMedia;
  final OpenMediaExternallyUsecase openMediaExternally;
  final StartManualMessageUsecase startManual;
  final OpenWhatsappUsecase openWhatsapp;
  final FinishManualMessageUsecase finishManual;
  final AnswerPendingPhoneUsecase answerPendingPhone;
  final AttachConversationUsecase attach;
  final SharedPeopleUsecase sharedPeople;

  /// Once per PC: the manual dialog's note about the clinic's number. Null: never shown.
  final TakeManualNoteUsecase? takeManualNote;

  /// The clinic's approved templates and conversation messages (specs/017); null hides template sending.
  final WatchSendableTemplatesUsecase? watchTemplates;

  /// The person's values for the variables, prefilled in the send sheet.
  final TemplateValuesUsecase? templateValues;

  /// The template send when the window is closed (`wa-templates send_template`).
  final SendTemplateUsecase? sendTemplate;
}
