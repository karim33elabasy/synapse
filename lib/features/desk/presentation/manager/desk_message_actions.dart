import 'package:synapse/features/desk/domain/duties_repository.dart';
import 'package:synapse/features/inbox/domain/usecases/person_usecases.dart';
import 'package:synapse/features/inbox/domain/usecases/rating_usecases.dart';

/// What the Desk's message lines do (specs/016 US5 and US6), handed over together by the app.
/// Without it the Desk shows no message lines.
class DeskMessageActions {
  const DeskMessageActions({
    required this.recordOutcome,
    required this.setDoNotMessage,
    required this.setWaState,
    required this.answerPendingPhone,
    required this.openWhatsapp,
    required this.finishManual,
    this.markRatingChecked,
  });

  /// The outcomes dialog: an `events` row on the person (works offline).
  final RecordMessageOutcomeUsecase recordOutcome;

  /// "Not interested": messages stop (online).
  final SetDoNotMessageUsecase setDoNotMessage;

  /// "Wrong number" and "Has no WhatsApp": the number has no WhatsApp (online).
  final SetWaStateUsecase setWaState;

  /// "Is 0100… their number?" Yes / No (online).
  final AnswerPendingPhoneUsecase answerPendingPhone;

  /// "Open in WhatsApp" for a message sent by hand.
  final OpenWhatsappUsecase openWhatsapp;

  /// "Sent" / "Has no WhatsApp" after WhatsApp opened (works offline).
  final FinishManualMessageUsecase finishManual;

  /// "Looks right" on a low-confidence rating (specs/017 T049; works offline). Null hides the button.
  final MarkRatingCheckedUsecase? markRatingChecked;
}
