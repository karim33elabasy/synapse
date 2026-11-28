import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/growth_cols.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_entity.dart';
import 'package:synapse/features/inbox/domain/entities/identity_entity.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';
import 'package:synapse/features/inbox/domain/entities/message_entity.dart';
import 'package:synapse/features/inbox/domain/rules/inbox_rules.dart';

/// Row → entity conversions of the Inbox. Parses defensively: a missing column takes a safe default.
abstract final class InboxModels {
  static DateTime? date(Object? v) => v is String ? DateTime.tryParse(v)?.toUtc() : null;

  static int _int(Object? v) => v is int ? v : (v is num ? v.toInt() : 0);

  static bool _bool(Object? v) => v == 1 || v == true || v == '1' || v == 'true';

  static bool _countsAi(DbRow r) =>
      r['rating_source'] == 'ai' && (r['ai_confidence'] != 'low' || _bool(r['rating_checked']));

  /// A list row of [InboxSql.list].
  static ConversationEntity conversation(DbRow r) {
    final String preview = (r['preview'] as String?) ?? '';
    final RegExpMatch? media = InboxRules.mediaPreview.firstMatch(preview);
    final String? contactId = r['contact_id'] as String?;
    return ConversationEntity(
      id: r['id']! as String,
      identityId: (r['identity_id'] as String?) ?? '',
      address: (r['address'] as String?) ?? '',
      contactId: contactId,
      name: contactId == null ? null : r['full_name'] as String?,
      isLead: r['lifecycle'] == InboxCodes.lifecycleLead,
      channel: InboxChannel.fromValue(r['channel'] as String?),
      lastMessageAt: date(r['last_message_at']),
      preview: media == null ? preview : '',
      lastKind: media == null ? null : MessageKind.fromValue(media.group(1)),
      lastOurs: r['last_direction'] == InboxCodes.directionOut,
      waitingSince: date(r['waiting_since']),
      windowEndsAt: date(r['window_ends_at']),
      freeEndsAt: date(r['free_ends_at']),
      unreadCount: _int(r['unread_count']),
      temperature: InboxTemperature.fromValue(r['temperature'] as String?),
      waState: WaState.fromValue(r['wa_state'] as String?),
      engagement: Engagement.fromValue(r['engagement'] as String?),
      doNotMessage: _bool(r['do_not_message']) || r['permission'] == 'withdrawn',
      adHeadline: r['ad_id'] == null ? null : (r['ad_headline'] as String?) ?? '',
      pendingPhone: r['pending_phone'] as String?,
      needsPerson: _bool(r['needs_person']),
      ratingSource: r['rating_source'] as String?,
      // A low-confidence AI rating nobody checked does not count in the temperature yet (decision 6).
      aiScore: _countsAi(r) ? (r['ai_score'] as num?)?.toInt() : null,
      aiReason: _countsAi(r) ? r['ai_reason'] as String? : null,
    );
  }

  /// A row of `messages` (local, or an older page from `messages_before`).
  static MessageEntity message(Map<String, Object?> r) {
    final MessageState state = MessageState.fromValue(r[MessagesCols.state] as String?);
    return MessageEntity(
      id: r[CommonCols.id]! as String,
      conversationId: (r[MessagesCols.conversationId] as String?) ?? '',
      ours: r[MessagesCols.direction] == InboxCodes.directionOut,
      occurredAt:
          date(r[MessagesCols.occurredAt]) ??
          date(r[CommonCols.createdAt]) ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      kind: MessageKind.fromValue(r[MessagesCols.kind] as String?),
      body: (r[MessagesCols.body] as String?) ?? '',
      mediaId: r[MessagesCols.mediaId] as String?,
      mediaMime: r[MessagesCols.mediaMime] as String?,
      byHand: r[MessagesCols.sentVia] == InboxCodes.sentViaManual,
      state: state,
      failureCode: r[MessagesCols.failureCode] as String?,
      senderMemberId: r[MessagesCols.senderMemberId] as String?,
      templateNameEn: r['t_name_en'] as String?,
      templateNameAr: r['t_name_ar'] as String?,
      buttons: _buttons(r['t_buttons']),
    );
  }

  /// The reply-button titles of a template's `buttons` JSON (quick replies only).
  static List<String> _buttons(Object? v) {
    if (v is! String || v.isEmpty) {
      return const <String>[];
    }
    try {
      final Object? d = jsonDecode(v);
      return <String>[
        if (d is List)
          for (final Object? b in d)
            if (b is Map && (b['type'] ?? 'quick_reply') == 'quick_reply' && b['text'] is String)
              b['text'] as String,
      ];
    } on FormatException {
      return const <String>[];
    }
  }

  static ChannelIdentityEntity identity(DbRow r) => ChannelIdentityEntity(
    id: r[CommonCols.id]! as String,
    address: (r[ChannelIdentitiesCols.address] as String?) ?? '',
    profileName: r[ChannelIdentitiesCols.profileName] as String?,
    contactId: r[ChannelIdentitiesCols.contactId] as String?,
    waState: WaState.fromValue(r[ChannelIdentitiesCols.waState] as String?),
    engagement: Engagement.fromValue(r[ChannelIdentitiesCols.engagement] as String?),
    permissionWithdrawn: r[ChannelIdentitiesCols.permission] == 'withdrawn',
    readsKnown: _bool(r[ChannelIdentitiesCols.readsKnown]),
    medianReplySecs: (r[ChannelIdentitiesCols.medianReplySecs] as num?)?.toInt(),
  );
}
