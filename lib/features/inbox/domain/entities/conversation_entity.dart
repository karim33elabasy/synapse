import 'package:equatable/equatable.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';

/// One conversation as the Inbox lists it (synced `conversations` joined with its person,
/// identity and first ad).
class ConversationEntity extends Equatable {
  const ConversationEntity({
    required this.id,
    required this.identityId,
    required this.address,
    this.contactId,
    this.name,
    this.isLead = false,
    this.channel = InboxChannel.whatsapp,
    this.lastMessageAt,
    this.preview = '',
    this.lastKind,
    this.lastOurs = false,
    this.waitingSince,
    this.windowEndsAt,
    this.freeEndsAt,
    this.unreadCount = 0,
    this.temperature,
    this.waState = WaState.unknown,
    this.engagement = Engagement.unknown,
    this.doNotMessage = false,
    this.adHeadline,
    this.pendingPhone,
    this.needsPerson = false,
    this.ratingSource,
    this.aiScore,
    this.aiReason,
  });

  final String id;
  final String identityId;

  /// The number in E.164 (WhatsApp).
  final String address;

  /// Null while reception has not said who writes on a shared number.
  final String? contactId;

  /// The person's name; null when the number is not linked to anyone yet.
  final String? name;
  final bool isLead;

  /// WhatsApp, Messenger or Instagram; on the last two [address] is Meta's person id, never shown.
  final InboxChannel channel;
  final DateTime? lastMessageAt;

  /// The last message, or its caption (120 characters).
  final String preview;

  /// Set when the last message was a photo, voice note, video or file without a caption.
  final MessageKind? lastKind;

  /// The last message is ours.
  final bool lastOurs;

  /// Since when the person waits for a reply; null when answered.
  final DateTime? waitingSince;
  final DateTime? windowEndsAt;
  final DateTime? freeEndsAt;
  final int unreadCount;
  final InboxTemperature? temperature;
  final WaState waState;

  /// What the person does with our messages (the temperature's reason).
  final Engagement engagement;
  final bool doNotMessage;

  /// The headline of the ad that started it ("Implants offer"); null for a direct message.
  final String? adHeadline;

  /// A number typed in the chat, waiting for "Is this their number?".
  final String? pendingPhone;

  /// The number belongs to several people: "Who is writing?".
  final bool needsPerson;

  /// The conversation's rating (specs/017 US8): `ai`, `manual` or `automatic`; null when not rated.
  final String? ratingSource;

  /// The AI's score 0–100 and its sentence, for the header's two-part reason line; null when the rating is not
  /// the AI's or a low-confidence one nobody checked (it does not count yet).
  final int? aiScore;
  final String? aiReason;

  bool get isWaiting => waitingSince != null;

  /// The name, or the number when nobody is linked yet.
  String get title => name ?? address;

  static const ConversationEntity fake = ConversationEntity(
    id: 'cv1',
    identityId: 'id1',
    address: '+201005550142',
    contactId: 'c1',
    name: 'Sara Ibrahim',
  );

  @override
  List<Object?> get props => <Object?>[
    id,
    identityId,
    address,
    contactId,
    name,
    isLead,
    channel,
    lastMessageAt,
    preview,
    lastKind,
    lastOurs,
    waitingSince,
    windowEndsAt,
    freeEndsAt,
    unreadCount,
    temperature,
    waState,
    engagement,
    doNotMessage,
    adHeadline,
    pendingPhone,
    needsPerson,
    ratingSource,
    aiScore,
    aiReason,
  ];
}
