import 'package:equatable/equatable.dart';

/// One synced conversation as the Desk needs it for its message lines (specs/016 US5).
class ConversationDuty extends Equatable {
  const ConversationDuty({
    required this.conversationId,
    required this.address,
    this.contactId,
    this.name,
    this.waitingSince,
    this.windowEndsAt,
    this.freeEndsAt,
    this.lastOurs = false,
    this.lastMessageAt,
    this.pendingPhone,
  });

  final String conversationId;

  /// The number writing (E.164).
  final String address;
  final String? contactId;

  /// The person's name; null while the number is nobody's yet.
  final String? name;

  /// Since when the person waits for a reply; null when answered.
  final DateTime? waitingSince;

  /// The 24-hour reply window, and the free entry-point window (from an ad).
  final DateTime? windowEndsAt;
  final DateTime? freeEndsAt;

  /// The last message is ours (the person has not answered it).
  final bool lastOurs;
  final DateTime? lastMessageAt;

  /// A number typed in the chat, waiting for "Is this their number?".
  final String? pendingPhone;

  /// The name, or the number when nobody is linked yet.
  String get who => (name ?? '').trim().isEmpty ? address : name!;

  @override
  List<Object?> get props => <Object?>[
    conversationId,
    address,
    contactId,
    name,
    waitingSince,
    windowEndsAt,
    freeEndsAt,
    lastOurs,
    lastMessageAt,
    pendingPhone,
  ];
}

/// A hot lead and when the clinic last reached out to them (a message of ours, or a call's
/// outcome).
class HotLeadDuty extends Equatable {
  const HotLeadDuty({
    required this.contactId,
    required this.name,
    this.conversationId,
    this.hotSince,
    this.lastContactAt,
  });

  final String contactId;
  final String name;

  /// Their latest conversation (to open it).
  final String? conversationId;

  /// When the temperature last changed (to hot).
  final DateTime? hotSince;

  /// Our last message to them or the last recorded call outcome; null when never.
  final DateTime? lastContactAt;

  @override
  List<Object?> get props => <Object?>[contactId, name, conversationId, hotSince, lastContactAt];
}

/// A person whose number was found to have no WhatsApp (by Meta's failures, not by hand).
class UnreachableDuty extends Equatable {
  const UnreachableDuty({
    required this.contactId,
    required this.name,
    required this.phone,
    this.since,
  });

  final String contactId;
  final String name;
  final String phone;
  final DateTime? since;

  @override
  List<Object?> get props => <Object?>[contactId, name, phone, since];
}

/// A name kept in both languages (a flow's name, a flow task's title), shown in the reader's.
class BothNames extends Equatable {
  const BothNames({this.en, this.ar});

  final String? en;
  final String? ar;

  /// Null when neither is set.
  static BothNames? of(String? en, String? ar) =>
      (en ?? '').trim().isEmpty && (ar ?? '').trim().isEmpty ? null : BothNames(en: en, ar: ar);

  /// The name in [lang], else the other one.
  String inLang(String lang) {
    final String a = ((lang == 'ar' ? ar : en) ?? '').trim();
    return a.isNotEmpty ? a : ((lang == 'ar' ? en : ar) ?? '').trim();
  }

  @override
  List<Object?> get props => <Object?>[en, ar];
}

/// A message written to be sent by hand that is not marked sent (or "no WhatsApp") yet.
class ManualDuty extends Equatable {
  const ManualDuty({
    required this.messageId,
    required this.contactId,
    required this.name,
    required this.phone,
    required this.text,
    required this.createdAt,
    this.flow,
  });

  final String messageId;
  final String contactId;
  final String name;

  /// E.164.
  final String phone;
  final String text;
  final DateTime createdAt;

  /// The flow that asked for it (specs/017: a fallback to "by hand"); null for the Inbox's own.
  final BothNames? flow;

  @override
  List<Object?> get props => <Object?>[messageId, contactId, name, phone, text, createdAt, flow];
}

/// A call a flow asked for (specs/017 `flow_tasks`, kind `call`), open and due.
class FlowCallDuty extends Equatable {
  const FlowCallDuty({
    required this.taskId,
    required this.contactId,
    required this.name,
    required this.dueAt,
    this.phone,
    this.topic,
    this.note,
    this.roleId,
    this.flow,
    this.suggestionKey,
  });

  final String taskId;
  final String contactId;
  final String name;
  final DateTime dueAt;
  final String? phone;

  /// What the call is about (the step's task title).
  final BothNames? topic;
  final String? note;

  /// Only members of this role see it; null for everyone who handles messages.
  final String? roleId;
  final BothNames? flow;

  /// Made from a Growth suggestion (specs/019 FR-037): its rule key; the Desk says "(suggestion)".
  final String? suggestionKey;

  @override
  List<Object?> get props => <Object?>[
    taskId,
    contactId,
    name,
    dueAt,
    phone,
    topic,
    note,
    roleId,
    flow,
    suggestionKey,
  ];
}

/// A booking request from the clinic's website (specs/024 `flow_tasks`, kind `web_request`), open. Only members who
/// hold `appointments.manage` ever receive these rows.
class WebRequestDuty extends Equatable {
  const WebRequestDuty({
    required this.taskId,
    required this.contactId,
    required this.name,
    required this.createdAt,
    this.phone,
    this.note,
    this.doctorId,
    this.doctorName,
    this.serviceName,
    this.day,
    this.heldId,
    this.heldDate,
    this.heldStarts,
    this.urgent = false,
    this.typedName,
    this.person,
    this.fileName,
    this.nameDiffers = false,
    this.samePhone = 0,
    this.repeat = 1,
    this.upcomingDate,
    this.forOther = false,
    this.relation,
    this.ownerName,
    this.askReception = false,
  });

  final String taskId;
  final String contactId;
  final String name;

  /// The name the visitor typed on the site (the file's name may be another: a parent books for a child).
  final String? typedName;

  /// Who the phone belongs to in the clinic's files: `new`, `lead` or `patient` (null on older requests).
  final String? person;

  /// The name on the matched file when it does not read like the typed name, or the file that shares the phone.
  final String? fileName;
  final bool nameDiffers;

  /// How many files share this phone (a family), when more than one.
  final int samePhone;

  /// How many times the person sent this request (one Desk line for all of them).
  final int repeat;

  /// The person's next booked visit (yyyy-MM-dd), when they already have one.
  final String? upcomingDate;

  /// The visit is for someone else on this phone (a child, a spouse): their relation to the phone's owner
  /// (`son`, `wife` ...) and the owner's name. [askReception]: a different name on a shared number, who is this?
  final bool forOther;
  final String? relation;
  final String? ownerName;
  final bool askReception;
  final DateTime createdAt;
  final String? phone;
  final String? note;

  /// What the person picked on the form; each may be empty.
  final String? doctorId;
  final String? doctorName;
  final String? serviceName;

  /// The wished day (yyyy-MM-dd), when the person gave one.
  final String? day;

  /// The appointment the request holds (status `requested`), when it holds a place: confirm turns it into a
  /// booking, decline frees it (the server does it when the task is closed).
  final String? heldId;

  /// The held day (yyyy-MM-dd) and clock time (HH:mm, null when the doctor gives no times).
  final String? heldDate;
  final String? heldStarts;

  /// The person asked for the urgent visit today (`data.urgent`, specs/024 US10).
  final bool urgent;

  @override
  List<Object?> get props => <Object?>[
    taskId,
    contactId,
    name,
    createdAt,
    phone,
    note,
    doctorId,
    doctorName,
    serviceName,
    day,
    heldId,
    heldDate,
    heldStarts,
    urgent,
    typedName,
    person,
    fileName,
    nameDiffers,
    samePhone,
    repeat,
    upcomingDate,
    forOther,
    relation,
    ownerName,
    askReception,
  ];
}

/// A conversation the AI rated with low confidence, not checked by reception yet (specs/017).
class RatingCheckDuty extends Equatable {
  const RatingCheckDuty({required this.conversationId, required this.who, this.ratedAt});

  final String conversationId;

  /// The person's name, or the number.
  final String who;
  final DateTime? ratedAt;

  @override
  List<Object?> get props => <Object?>[conversationId, who, ratedAt];
}

/// What the synced messages ask of reception (only on PCs of members who see the Inbox: the
/// tables are empty elsewhere).
class MessageDuties extends Equatable {
  const MessageDuties({
    this.conversations = const <ConversationDuty>[],
    this.hotLeads = const <HotLeadDuty>[],
    this.unreachable = const <UnreachableDuty>[],
    this.manual = const <ManualDuty>[],
    this.flowCalls = const <FlowCallDuty>[],
    this.webRequests = const <WebRequestDuty>[],
    this.ratingChecks = const <RatingCheckDuty>[],
    this.replyLimitMinutes = kDefaultReplyLimitMinutes,
  });

  static const MessageDuties none = MessageDuties();

  final List<ConversationDuty> conversations;
  final List<HotLeadDuty> hotLeads;
  final List<UnreachableDuty> unreachable;
  final List<ManualDuty> manual;

  /// specs/017: calls the flows asked for, and ratings to check.
  final List<FlowCallDuty> flowCalls;
  final List<RatingCheckDuty> ratingChecks;

  /// specs/024: booking requests from the website.
  final List<WebRequestDuty> webRequests;

  /// `channel_connections.reply_limit_minutes`: a wait longer than this becomes a "Reply" line.
  final int replyLimitMinutes;

  ConversationDuty? conversation(String id) {
    for (final ConversationDuty c in conversations) {
      if (c.conversationId == id) {
        return c;
      }
    }
    return null;
  }

  HotLeadDuty? hotLead(String contactId) {
    for (final HotLeadDuty h in hotLeads) {
      if (h.contactId == contactId) {
        return h;
      }
    }
    return null;
  }

  ManualDuty? manualMessage(String id) {
    for (final ManualDuty m in manual) {
      if (m.messageId == id) {
        return m;
      }
    }
    return null;
  }

  FlowCallDuty? flowCall(String taskId) {
    for (final FlowCallDuty f in flowCalls) {
      if (f.taskId == taskId) {
        return f;
      }
    }
    return null;
  }

  WebRequestDuty? webRequest(String taskId) {
    for (final WebRequestDuty w in webRequests) {
      if (w.taskId == taskId) {
        return w;
      }
    }
    return null;
  }

  @override
  List<Object?> get props => <Object?>[
    conversations,
    hotLeads,
    unreachable,
    manual,
    flowCalls,
    webRequests,
    ratingChecks,
    replyLimitMinutes,
  ];
}

/// The clinic's reply limit when its connection has none.
const int kDefaultReplyLimitMinutes = 30;

/// A hot lead becomes a call when nobody has reached out for this long.
const Duration kHotLeadQuietFor = Duration(hours: 2);

/// A free window that ends sooner than this, with our message unanswered, is worth a follow-up.
const Duration kWindowClosingWithin = Duration(hours: 5);
