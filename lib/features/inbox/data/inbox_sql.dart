import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/db/cols/growth_cols.dart';
import 'package:synapse/core/db/cols/visits_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_filter.dart';

/// The SQL of the Inbox, built from [Tables] and the column constants, with bound parameters.
abstract final class InboxSql {
  static const String _id = CommonCols.id;
  static const String _del = CommonCols.deletedAt;

  /// The columns of one list row (conversation `c`, identity `i`, person `p`, first ad `t`).
  static const String _row =
      'SELECT c.$_id AS id, c.${ConversationsCols.identityId} AS identity_id, '
      'c.${ConversationsCols.contactId} AS contact_id, '
      'c.${ConversationsCols.lastMessageAt} AS last_message_at, '
      'c.${ConversationsCols.lastMessagePreview} AS preview, '
      'c.${ConversationsCols.lastDirection} AS last_direction, '
      'c.${ConversationsCols.waitingSince} AS waiting_since, '
      'c.${ConversationsCols.windowEndsAt} AS window_ends_at, '
      'c.${ConversationsCols.freeEndsAt} AS free_ends_at, '
      'c.${ConversationsCols.unreadCount} AS unread_count, '
      'c.${ConversationsCols.pendingPhone} AS pending_phone, '
      'c.${ConversationsCols.needsPerson} AS needs_person, '
      'c.${ConversationsCols.ratingSource} AS rating_source, c.${ConversationsCols.aiScore} AS ai_score, '
      'c.${ConversationsCols.aiReason} AS ai_reason, c.${ConversationsCols.aiConfidence} AS ai_confidence, '
      'c.${ConversationsCols.ratingChecked} AS rating_checked, '
      'i.${ChannelIdentitiesCols.address} AS address, i.${ChannelIdentitiesCols.channel} AS channel, '
      'i.${ChannelIdentitiesCols.waState} AS wa_state, '
      'i.${ChannelIdentitiesCols.engagement} AS engagement, '
      'i.${ChannelIdentitiesCols.permission} AS permission, '
      'p.${ContactsCols.fullName} AS full_name, p.${ContactsCols.lifecycle} AS lifecycle, '
      'p.${ContactsCols.temperature} AS temperature, '
      'p.${ContactsCols.doNotMessage} AS do_not_message, '
      't.${AdTouchesCols.headline} AS ad_headline, t.${AdTouchesCols.adId} AS ad_id ';

  static const String _from =
      'FROM ${Tables.conversations} c '
      'JOIN ${Tables.channelIdentities} i ON i.$_id = c.${ConversationsCols.identityId} '
      'LEFT JOIN ${Tables.contacts} p ON p.$_id = c.${ConversationsCols.contactId} '
      'LEFT JOIN ${Tables.adTouches} t ON t.$_id = c.${ConversationsCols.firstTouchId} '
      'WHERE c.$_del IS NULL ';

  /// The sort key of a tab: the longest wait first on Waiting, the latest message elsewhere.
  static String sortKey(InboxTab tab) => tab == InboxTab.waiting
      ? 'datetime(c.${ConversationsCols.waitingSince})'
      : "COALESCE(datetime(c.${ConversationsCols.lastMessageAt}), '')";

  static bool _ascending(InboxTab tab) => tab == InboxTab.waiting;

  /// The conditions of [f] (tab, search, the filter sheet) and their parameters.
  static (String, List<Object?>) where(InboxFilter f, {required String memberId}) {
    final StringBuffer w = StringBuffer();
    final List<Object?> p = <Object?>[];
    switch (f.tab) {
      case InboxTab.waiting:
        w.write('AND c.${ConversationsCols.waitingSince} IS NOT NULL ');
      case InboxTab.all:
        break;
      case InboxTab.notDelivered:
        w.write('AND $_notDelivered ');
      case InboxTab.mine:
        // The member who sent the latest of our messages.
        w.write(
          'AND (SELECT m.${MessagesCols.senderMemberId} FROM ${Tables.messages} m '
          'WHERE m.${MessagesCols.conversationId} = c.$_id '
          "AND m.${MessagesCols.direction} = '${InboxCodes.directionOut}' AND m.$_del IS NULL "
          'ORDER BY datetime(m.${MessagesCols.occurredAt}) DESC LIMIT 1) = ? ',
        );
        p.add(memberId);
    }
    final String q = f.search.trim();
    if (q.isNotEmpty) {
      final String norm = '%${_escape(SearchNormalizer.normalize(q))}%';
      final String digits = q.replaceAll(RegExp(r'\D'), '');
      w.write(
        "AND (p.${ContactsCols.searchText} LIKE ? ESCAPE '\\' "
        "OR lower(p.${ContactsCols.fullName}) LIKE ? ESCAPE '\\' "
        "OR lower(i.${ChannelIdentitiesCols.profileName}) LIKE ? ESCAPE '\\' "
        "OR lower(c.${ConversationsCols.lastMessagePreview}) LIKE ? ESCAPE '\\' ",
      );
      final String lower = '%${_escape(q.toLowerCase())}%';
      p.addAll(<Object?>[norm, lower, lower, lower]);
      if (digits.length >= 3) {
        w.write("OR i.${ChannelIdentitiesCols.address} LIKE ? ESCAPE '\\' ");
        p.add('%${_nationalTail(digits)}%');
      }
      w.write(') ');
    }
    if (f.temperatures.isNotEmpty) {
      w.write('AND p.${ContactsCols.temperature} IN (${_marks(f.temperatures.length)}) ');
      p.addAll(f.temperatures.map((InboxTemperature t) => t.value));
    }
    if (f.tagIds.isNotEmpty) {
      w.write(
        'AND EXISTS (SELECT 1 FROM ${Tables.contactTags} ct '
        'WHERE ct.${ContactTagsCols.contactId} = c.${ConversationsCols.contactId} '
        'AND ct.${ContactTagsCols.tagId} IN (${_marks(f.tagIds.length)})) ',
      );
      p.addAll(f.tagIds);
    }
    switch (f.source) {
      case InboxSource.any:
        break;
      case InboxSource.ad:
        w.write('AND t.${AdTouchesCols.adId} IS NOT NULL ');
      case InboxSource.direct:
        w.write('AND t.${AdTouchesCols.adId} IS NULL ');
    }
    if (f.waStates.isNotEmpty) {
      w.write(
        "AND COALESCE(i.${ChannelIdentitiesCols.waState}, '${WaState.unknown.value}') "
        'IN (${_marks(f.waStates.length)}) ',
      );
      p.addAll(f.waStates.map((WaState s) => s.value));
    }
    if (f.channels.isNotEmpty) {
      w.write('AND i.${ChannelIdentitiesCols.channel} IN (${_marks(f.channels.length)}) ');
      p.addAll(f.channels.map((InboxChannel c) => c.value));
    }
    if (f.unreadOnly) {
      w.write('AND COALESCE(c.${ConversationsCols.unreadCount}, 0) > 0 ');
    }
    if (f.noPersonOnly) {
      w.write('AND c.${ConversationsCols.contactId} IS NULL ');
    }
    switch (f.people) {
      case InboxPeople.all:
        break;
      case InboxPeople.leads:
        w.write("AND p.${ContactsCols.lifecycle} = '${InboxCodes.lifecycleLead}' ");
      case InboxPeople.patients:
        w.write(
          'AND c.${ConversationsCols.contactId} IS NOT NULL '
          "AND COALESCE(p.${ContactsCols.lifecycle}, '') <> '${InboxCodes.lifecycleLead}' ",
        );
    }
    return (w.toString(), p);
  }

  /// The list from the top down to [until] (inclusive), or the first [limit] rows.
  static (String, List<Object?>) list(
    InboxFilter f, {
    required String memberId,
    InboxCursor? until,
    int limit = InboxFilter.pageSize,
  }) {
    final (String w, List<Object?> p) = where(f, memberId: memberId);
    final String key = sortKey(f.tab);
    final bool asc = _ascending(f.tab);
    final StringBuffer sql = StringBuffer('$_row, $key AS sort_key $_from$w');
    if (until != null) {
      sql.write('AND ($key, c.$_id) ${asc ? '<=' : '>='} (?, ?) ');
      p.addAll(<Object?>[until.sortKey, until.id]);
    }
    final String dir = asc ? 'ASC' : 'DESC';
    sql.write('ORDER BY $key $dir, c.$_id $dir LIMIT ?');
    // A loaded window is bounded by its cursor; the limit only guards against runaway lists.
    p.add(until == null ? limit : 5000);
    return (sql.toString(), p);
  }

  /// The sort keys and ids of the next page after the row [afterId] (from the top when null).
  static (String, List<Object?>) nextPage(
    InboxFilter f, {
    required String memberId,
    String? afterId,
  }) {
    final (String w, List<Object?> p) = where(f, memberId: memberId);
    final String key = sortKey(f.tab);
    final bool asc = _ascending(f.tab);
    final StringBuffer sql = StringBuffer('SELECT $key AS sort_key, c.$_id AS id $_from$w');
    if (afterId != null) {
      sql.write(
        'AND ($key, c.$_id) ${asc ? '>' : '<'} '
        '((SELECT $key FROM ${Tables.conversations} c WHERE c.$_id = ?), ?) ',
      );
      p.addAll(<Object?>[afterId, afterId]);
    }
    final String dir = asc ? 'ASC' : 'DESC';
    sql.write('ORDER BY $key $dir, c.$_id $dir LIMIT ?');
    p.add(InboxFilter.pageSize);
    return (sql.toString(), p);
  }

  static const String one = '$_row $_from AND c.$_id = ?';

  /// A failed message of ours with no later message of ours that went out: the person was not
  /// answered, and nobody may know.
  static const String _notDelivered =
      'EXISTS (SELECT 1 FROM ${Tables.messages} f '
      'WHERE f.${MessagesCols.conversationId} = c.$_id '
      "AND f.${MessagesCols.direction} = '${InboxCodes.directionOut}' "
      "AND f.${MessagesCols.state} = 'failed' AND f.$_del IS NULL "
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.messages} g '
      'WHERE g.${MessagesCols.conversationId} = c.$_id '
      "AND g.${MessagesCols.direction} = '${InboxCodes.directionOut}' "
      "AND g.${MessagesCols.state} <> 'failed' AND g.$_del IS NULL "
      'AND datetime(g.${MessagesCols.occurredAt}) > datetime(f.${MessagesCols.occurredAt})))';

  static const String notDeliveredCount =
      'SELECT COUNT(*) AS n FROM ${Tables.conversations} c '
      'WHERE c.$_del IS NULL AND $_notDelivered';

  /// Conversations waiting longer than the clinic's reply limit (30 minutes when none is saved).
  static const String overdueCount =
      'SELECT COUNT(*) AS n FROM ${Tables.conversations} c '
      'WHERE c.$_del IS NULL AND c.${ConversationsCols.waitingSince} IS NOT NULL '
      "AND (julianday('now') - julianday(c.${ConversationsCols.waitingSince})) * 1440 >= COALESCE("
      '(SELECT ${ChannelConnectionsCols.replyLimitMinutes} FROM ${Tables.channelConnections} '
      "WHERE ${ChannelConnectionsCols.channel} = 'whatsapp' AND $_del IS NULL "
      'ORDER BY ${CommonCols.updatedAt} DESC LIMIT 1), 30)';

  static const String waitingCount =
      'SELECT COUNT(*) AS n FROM ${Tables.conversations} '
      'WHERE ${ConversationsCols.waitingSince} IS NOT NULL AND $_del IS NULL';

  /// A thread's messages, with the name and buttons of the template or conversation message each was sent from.
  static const String messages =
      'SELECT m.*, t.${MessageTemplatesCols.nameEn} AS t_name_en, t.${MessageTemplatesCols.nameAr} AS t_name_ar, '
      't.${MessageTemplatesCols.buttons} AS t_buttons FROM ${Tables.messages} m '
      'LEFT JOIN ${Tables.messageTemplates} t ON t.$_id = m.${MessagesCols.templateId} '
      'WHERE m.${MessagesCols.conversationId} = ? AND m.$_del IS NULL '
      'ORDER BY datetime(m.${MessagesCols.occurredAt}), m.$_id';

  static const String connection =
      'SELECT * FROM ${Tables.channelConnections} '
      "WHERE ${ChannelConnectionsCols.channel} = 'whatsapp' AND $_del IS NULL "
      'ORDER BY ${CommonCols.updatedAt} DESC LIMIT 1';

  /// The clinic's manual limit and the manual messages written since the start of today (UTC text).
  static const String manualLeft =
      'SELECT (SELECT ${ChannelConnectionsCols.manualDailyLimit} FROM ${Tables.channelConnections} '
      "WHERE ${ChannelConnectionsCols.channel} = 'whatsapp' AND $_del IS NULL "
      'ORDER BY ${CommonCols.updatedAt} DESC LIMIT 1) AS lim, '
      '(SELECT COUNT(*) FROM ${Tables.messages} '
      "WHERE ${MessagesCols.sentVia} = '${InboxCodes.sentViaManual}' "
      'AND datetime(${MessagesCols.occurredAt}) >= datetime(?) AND $_del IS NULL) AS used';

  static const String personMessages =
      'SELECT m.* FROM ${Tables.messages} m '
      'JOIN ${Tables.conversations} c ON c.$_id = m.${MessagesCols.conversationId} '
      'WHERE c.${ConversationsCols.contactId} = ? AND m.$_del IS NULL AND c.$_del IS NULL '
      'ORDER BY datetime(m.${MessagesCols.occurredAt}) DESC, m.$_id DESC LIMIT ?';

  static const String personConversation =
      'SELECT $_id FROM ${Tables.conversations} '
      'WHERE ${ConversationsCols.contactId} = ? AND $_del IS NULL '
      "ORDER BY COALESCE(datetime(${ConversationsCols.lastMessageAt}), '') DESC LIMIT 1";

  /// Inbound messages no notice was raised for, newest first, with who wrote them.
  static const String unnoticed =
      'SELECT m.$_id AS id, m.${MessagesCols.conversationId} AS conversation_id, '
      'm.${MessagesCols.body} AS body, m.${MessagesCols.occurredAt} AS occurred_at, '
      'p.${ContactsCols.fullName} AS full_name, i.${ChannelIdentitiesCols.address} AS address '
      'FROM ${Tables.messages} m '
      'JOIN ${Tables.conversations} c ON c.$_id = m.${MessagesCols.conversationId} '
      'JOIN ${Tables.channelIdentities} i ON i.$_id = c.${ConversationsCols.identityId} '
      'LEFT JOIN ${Tables.contacts} p ON p.$_id = c.${ConversationsCols.contactId} '
      "WHERE m.${MessagesCols.direction} = '${InboxCodes.directionIn}' AND m.$_del IS NULL "
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.inboxAlertMarks} k '
      'WHERE k.${InboxAlertMarksCols.messageId} = m.$_id) '
      'ORDER BY datetime(m.${MessagesCols.occurredAt}) DESC LIMIT 200';

  // Person pane.
  static const String person =
      'SELECT p.$_id AS id, p.${ContactsCols.fullName} AS full_name, p.${ContactsCols.code} AS code, '
      'p.${ContactsCols.phoneE164} AS phone, p.${ContactsCols.lifecycle} AS lifecycle, '
      'p.${ContactsCols.temperature} AS temperature, p.${ContactsCols.doNotMessage} AS dnm, '
      't.$_id AS touch_id, t.${AdTouchesCols.adId} AS ad_id, t.${AdTouchesCols.headline} AS headline, '
      't.${AdTouchesCols.touchedAt} AS touched_at, t.${AdTouchesCols.channel} AS channel, '
      't.${AdTouchesCols.sourceUrl} AS source_url '
      'FROM ${Tables.contacts} p '
      'LEFT JOIN ${Tables.adTouches} t ON t.$_id = p.${ContactsCols.firstTouchId} '
      'WHERE p.$_id = ?';

  static const String identityOf =
      'SELECT * FROM ${Tables.channelIdentities} '
      'WHERE ${ChannelIdentitiesCols.contactId} = ? AND $_del IS NULL '
      "AND ${ChannelIdentitiesCols.channel} = 'whatsapp' "
      'ORDER BY ${ChannelIdentitiesCols.lastInboundAt} DESC LIMIT 1';

  static const String lastVisit =
      'SELECT MAX(${VisitsCols.visitedAt}) AS at FROM ${Tables.visits} '
      'WHERE ${VisitsCols.contactId} = ? AND $_del IS NULL';

  static const String nextAppointment =
      'SELECT MIN(${AppointmentsCols.date}) AS day FROM ${Tables.appointments} '
      'WHERE ${AppointmentsCols.contactId} = ? AND ${AppointmentsCols.date} >= ? '
      "AND ${AppointmentsCols.status} IN ('booked', 'confirmed') AND $_del IS NULL";

  /// Everyone on the number of a conversation (for "Who is writing?").
  static const String sharedPeople =
      'SELECT p.$_id AS id, p.${ContactsCols.fullName} AS full_name, p.${ContactsCols.code} AS code '
      'FROM ${Tables.conversations} c '
      'JOIN ${Tables.channelIdentities} i ON i.$_id = c.${ConversationsCols.identityId} '
      'JOIN ${Tables.contacts} p ON (p.${ContactsCols.phoneE164} = i.${ChannelIdentitiesCols.address} '
      'OR p.${ContactsCols.phone2} = i.${ChannelIdentitiesCols.address}) '
      "WHERE c.$_id = ? AND p.$_del IS NULL AND COALESCE(p.${ContactsCols.lifecycle}, '') <> 'merged' "
      'ORDER BY p.${ContactsCols.fullName} LIMIT 12';

  static String _marks(int n) => List<String>.filled(n, '?').join(', ');

  static String _escape(String s) =>
      s.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');

  /// "0100…" typed the national way still finds "+20100…".
  static String _nationalTail(String digits) =>
      digits.startsWith('0') ? digits.substring(1) : digits;
}
