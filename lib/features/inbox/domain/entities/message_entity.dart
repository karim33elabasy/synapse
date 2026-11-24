import 'package:equatable/equatable.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';

/// One message of a thread (synced `messages`, or an older page fetched online).
class MessageEntity extends Equatable {
  const MessageEntity({
    required this.id,
    required this.conversationId,
    required this.ours,
    required this.occurredAt,
    this.kind = MessageKind.text,
    this.body = '',
    this.mediaId,
    this.mediaMime,
    this.byHand = false,
    this.state = MessageState.received,
    this.failureCode,
    this.senderMemberId,
    this.templateNameEn,
    this.templateNameAr,
    this.buttons = const <String>[],
  });

  final String id;
  final String conversationId;
  final bool ours;
  final DateTime occurredAt;
  final MessageKind kind;

  /// The text, or a media caption.
  final String body;

  /// Meta's media id; the file itself is fetched on request and never stored.
  final String? mediaId;
  final String? mediaMime;

  /// Sent by hand from WhatsApp on a phone or this PC.
  final bool byHand;
  final MessageState state;

  /// Why it was not sent (`window_closed`, `no_whatsapp`, `meta_131…`).
  final String? failureCode;
  final String? senderMemberId;

  /// The names of the template or conversation message it was sent from (specs/017).
  final String? templateNameEn;
  final String? templateNameAr;

  /// The titles of its reply buttons (what the person could press).
  final List<String> buttons;

  /// Meta keeps media for 7 days; after that the file cannot be opened.
  static const Duration mediaLife = Duration(days: 7);

  bool get hasMedia => kind.isMedia && mediaId != null;

  bool mediaGone(DateTime now) => now.difference(occurredAt) >= mediaLife;

  MessageEntity copyWith({MessageState? state, String? failureCode}) => MessageEntity(
    id: id,
    conversationId: conversationId,
    ours: ours,
    occurredAt: occurredAt,
    kind: kind,
    body: body,
    mediaId: mediaId,
    mediaMime: mediaMime,
    byHand: byHand,
    state: state ?? this.state,
    failureCode: failureCode ?? this.failureCode,
    senderMemberId: senderMemberId,
    templateNameEn: templateNameEn,
    templateNameAr: templateNameAr,
    buttons: buttons,
  );

  static final MessageEntity fake = MessageEntity(
    id: 'm1',
    conversationId: 'cv1',
    ours: false,
    occurredAt: DateTime.utc(2026, 11, 23, 10, 20),
    body: 'Hello',
  );

  @override
  List<Object?> get props => <Object?>[
    id,
    conversationId,
    ours,
    occurredAt,
    kind,
    body,
    mediaId,
    mediaMime,
    byHand,
    state,
    failureCode,
    senderMemberId,
    templateNameEn,
    templateNameAr,
    buttons,
  ];

  /// The template's name in [lang], else the other one; null when it was not sent from one.
  String? templateNameIn(String lang) {
    final String? a = lang == 'ar' ? templateNameAr : templateNameEn;
    final String? b = lang == 'ar' ? templateNameEn : templateNameAr;
    return (a != null && a.trim().isNotEmpty) ? a : ((b != null && b.trim().isNotEmpty) ? b : null);
  }
}
