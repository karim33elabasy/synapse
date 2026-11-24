import 'package:equatable/equatable.dart';

/// A template reviewed by Meta, or a conversation message (free text with up to three reply buttons, sent only while
/// the person's reply window is open). specs/017 data-model `message_templates.kind`.
enum TemplateKind {
  template('template'),
  session('session');

  const TemplateKind(this.code);

  final String code;

  static TemplateKind fromCode(Object? code) =>
      values.firstWhere((TemplateKind k) => k.code == code, orElse: () => template);
}

/// Meta's category of a template (null for a conversation message).
enum TemplateCategory {
  marketing('marketing'),
  utility('utility'),
  authentication('authentication');

  const TemplateCategory(this.code);

  final String code;

  static TemplateCategory? fromCode(Object? code) {
    for (final TemplateCategory c in values) {
      if (c.code == code) {
        return c;
      }
    }
    return null;
  }
}

/// A template's state at Meta for this clinic (`message_templates.status`).
enum TemplateStatus {
  draft('draft'),
  submitted('submitted'),
  approved('approved'),
  rejected('rejected'),
  paused('paused'),
  disabled('disabled'),
  archived('archived');

  const TemplateStatus(this.code);

  final String code;

  static TemplateStatus fromCode(Object? code) =>
      values.firstWhere((TemplateStatus s) => s.code == code, orElse: () => draft);
}

enum TemplateButtonType {
  quickReply('quick_reply'),
  url('url'),
  phone('phone');

  const TemplateButtonType(this.code);

  final String code;

  static TemplateButtonType fromCode(Object? code) =>
      values.firstWhere((TemplateButtonType t) => t.code == code, orElse: () => quickReply);
}

/// One button: a quick reply carries our choice key (the flow routes on it; `talk_to_someone` hands the person to
/// reception), a link its address, a call its number.
class TemplateButton extends Equatable {
  const TemplateButton({required this.type, required this.text, this.key, this.url, this.phone});

  factory TemplateButton.fromJson(Map<String, Object?> j) => TemplateButton(
    type: TemplateButtonType.fromCode(j['type']),
    text: (j['text'] as String?) ?? '',
    key: j['key'] as String?,
    url: j['url'] as String?,
    phone: j['phone'] as String?,
  );

  final TemplateButtonType type;
  final String text;
  final String? key;
  final String? url;
  final String? phone;

  Map<String, Object?> toJson() => <String, Object?>{
    'type': type.code,
    'text': text.trim(),
    if (type == TemplateButtonType.quickReply && (key ?? '').isNotEmpty) 'key': key,
    if (type == TemplateButtonType.url) 'url': (url ?? '').trim(),
    if (type == TemplateButtonType.phone) 'phone': (phone ?? '').trim(),
  };

  TemplateButton copyWith({
    TemplateButtonType? type,
    String? text,
    String? url,
    String? phone,
    String? key,
  }) => TemplateButton(
    type: type ?? this.type,
    text: text ?? this.text,
    key: key ?? this.key,
    url: url ?? this.url,
    phone: phone ?? this.phone,
  );

  @override
  List<Object?> get props => <Object?>[type, text, key, url, phone];
}

/// One message of the clinic (a row of `message_templates`).
class MessageTemplateEntity extends Equatable {
  const MessageTemplateEntity({
    required this.id,
    required this.key,
    required this.version,
    required this.kind,
    required this.language,
    required this.body,
    required this.status,
    this.category,
    this.nameEn,
    this.nameAr,
    this.descriptionEn,
    this.descriptionAr,
    this.headerText,
    this.footer,
    this.buttons = const <TemplateButton>[],
    this.variableFallbacks = const <String, String>{},
    this.departmentId,
    this.subSpecialty,
    this.statusReason,
    this.statusAt,
    this.quality,
    this.metaTemplateId,
    this.replacesId,
    this.submittedAt,
    this.usedByFlows = 0,
    this.newerVersion,
  });

  final String id;
  final String key;
  final int version;
  final TemplateKind kind;
  final TemplateCategory? category;

  /// Meta's language code (`ar`, `en`, `ar_EG`…).
  final String language;
  final String? nameEn;
  final String? nameAr;
  final String? descriptionEn;
  final String? descriptionAr;
  final String? headerText;
  final String body;
  final String? footer;
  final List<TemplateButton> buttons;
  final Map<String, String> variableFallbacks;
  final String? departmentId;
  final String? subSpecialty;
  final TemplateStatus status;

  /// Meta's reason for a rejection, pause or disabling.
  final String? statusReason;
  final DateTime? statusAt;

  /// `green`, `yellow`, `red` or `unknown`.
  final String? quality;
  final String? metaTemplateId;

  /// The approved version this one will replace once Meta approves it.
  final String? replacesId;
  final DateTime? submittedAt;

  /// Flows whose live or draft version sends it.
  final int usedByFlows;

  /// A later version of the same key still waiting for Meta (this one keeps being sent meanwhile).
  final MessageTemplateEntity? newerVersion;

  bool get isSession => kind == TemplateKind.session;

  /// Meta's name: `<key>_v<version>` (research R2).
  String get metaName => '${key}_v$version';

  /// The name in [lang], else the other one, else the key.
  String nameIn(String lang) {
    final String? first = lang == 'ar' ? nameAr : nameEn;
    final String? second = lang == 'ar' ? nameEn : nameAr;
    for (final String? n in <String?>[first, second]) {
      if (n != null && n.trim().isNotEmpty) {
        return n.trim();
      }
    }
    return key;
  }

  /// Sendable now: a conversation message that is not archived, or an approved template.
  bool get sendable =>
      isSession ? status != TemplateStatus.archived : status == TemplateStatus.approved;

  MessageTemplateEntity withNewer(MessageTemplateEntity? newer) => MessageTemplateEntity(
    id: id,
    key: key,
    version: version,
    kind: kind,
    language: language,
    body: body,
    status: status,
    category: category,
    nameEn: nameEn,
    nameAr: nameAr,
    descriptionEn: descriptionEn,
    descriptionAr: descriptionAr,
    headerText: headerText,
    footer: footer,
    buttons: buttons,
    variableFallbacks: variableFallbacks,
    departmentId: departmentId,
    subSpecialty: subSpecialty,
    statusReason: statusReason,
    statusAt: statusAt,
    quality: quality,
    metaTemplateId: metaTemplateId,
    replacesId: replacesId,
    submittedAt: submittedAt,
    usedByFlows: usedByFlows,
    newerVersion: newer,
  );

  @override
  List<Object?> get props => <Object?>[
    id,
    key,
    version,
    kind,
    category,
    language,
    nameEn,
    nameAr,
    descriptionEn,
    descriptionAr,
    headerText,
    body,
    footer,
    buttons,
    variableFallbacks,
    departmentId,
    subSpecialty,
    status,
    statusReason,
    statusAt,
    quality,
    metaTemplateId,
    replacesId,
    submittedAt,
    usedByFlows,
    newerVersion,
  ];
}

/// What the Messages tab needs besides the templates: the clinic's country, Meta's prices for it, and whether the PC
/// is online (submitting needs the internet).
class TemplatesContext extends Equatable {
  const TemplatesContext({
    this.country = 'EG',
    this.pricesUsdMicro = const <String, int>{},
    this.online = false,
    this.connected = false,
  });

  final String country;

  /// Category code → price of one message in the clinic's country (millionths of a dollar).
  final Map<String, int> pricesUsdMicro;
  final bool online;

  /// The clinic's WhatsApp number is connected.
  final bool connected;

  @override
  List<Object?> get props => <Object?>[country, pricesUsdMicro, online, connected];
}
