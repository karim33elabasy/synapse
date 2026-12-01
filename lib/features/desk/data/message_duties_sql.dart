import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/core/db/cols/catalog_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/cols/doctors_cols.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/db/cols/events_cols.dart';
import 'package:synapse/core/db/cols/growth_cols.dart';
import 'package:synapse/core/db/event_keys.dart';
import 'package:synapse/core/db/tables.dart';

/// SQL of the Desk's message lines (specs/016 US5) on the synced Inbox tables. They hold rows
/// only on PCs of members who see the Inbox. Values are always bound.
abstract final class MessageDutiesSql {
  static const String _id = CommonCols.id;
  static const String _del = CommonCols.deletedAt;

  /// The person has not asked for no messages (on the contact or on the number).
  static const String _messageable =
      "COALESCE(p.${ContactsCols.doNotMessage}, 0) NOT IN (1, '1', 'true')";

  /// Conversations that may need reception: waiting, a typed number to confirm, or our message
  /// unanswered while a free window is open.
  static const String conversations =
      'SELECT c.$_id AS id, c.${ConversationsCols.contactId} AS contact_id, '
      'c.${ConversationsCols.waitingSince} AS waiting_since, '
      'c.${ConversationsCols.windowEndsAt} AS window_ends_at, '
      'c.${ConversationsCols.freeEndsAt} AS free_ends_at, '
      'c.${ConversationsCols.lastDirection} AS last_direction, '
      'c.${ConversationsCols.lastMessageAt} AS last_message_at, '
      'CASE WHEN c.${ConversationsCols.pendingPhoneAnswer} IS NULL '
      'THEN c.${ConversationsCols.pendingPhone} END AS pending_phone, '
      'i.${ChannelIdentitiesCols.address} AS address, p.${ContactsCols.fullName} AS full_name '
      'FROM ${Tables.conversations} c '
      'JOIN ${Tables.channelIdentities} i ON i.$_id = c.${ConversationsCols.identityId} '
      'LEFT JOIN ${Tables.contacts} p ON p.$_id = c.${ConversationsCols.contactId} '
      'WHERE c.$_del IS NULL AND $_messageable '
      "AND COALESCE(i.${ChannelIdentitiesCols.permission}, '') != 'withdrawn' AND ("
      'c.${ConversationsCols.waitingSince} IS NOT NULL '
      'OR (c.${ConversationsCols.pendingPhone} IS NOT NULL '
      'AND c.${ConversationsCols.pendingPhoneAnswer} IS NULL) '
      "OR c.${ConversationsCols.lastDirection} = 'out')";

  /// Hot leads, with their latest conversation and when the clinic last reached out (our last
  /// message, or the last call outcome recorded on the Desk).
  static const String hotLeads =
      'SELECT p.$_id AS id, p.${ContactsCols.fullName} AS full_name, '
      'p.${ContactsCols.temperatureAt} AS hot_since, '
      '(SELECT c.$_id FROM ${Tables.conversations} c WHERE c.${ConversationsCols.contactId} = p.$_id '
      'AND c.$_del IS NULL ORDER BY datetime(c.${ConversationsCols.lastMessageAt}) DESC LIMIT 1) '
      'AS conversation_id, '
      '(SELECT MAX(datetime(m.${MessagesCols.occurredAt})) FROM ${Tables.messages} m '
      'LEFT JOIN ${Tables.conversations} c ON c.$_id = m.${MessagesCols.conversationId} '
      "WHERE m.${MessagesCols.direction} = 'out' AND m.$_del IS NULL "
      'AND (c.${ConversationsCols.contactId} = p.$_id OR m.${MessagesCols.contactId} = p.$_id)) '
      'AS last_out, '
      '(SELECT MAX(datetime(e.${EventsCols.occurredAt})) FROM ${Tables.events} e '
      'WHERE e.${EventsCols.contactId} = p.$_id '
      "AND e.${EventsCols.eventTypeKey} = '${EventKeys.messageTaskOutcome}') AS last_outcome "
      'FROM ${Tables.contacts} p WHERE p.$_del IS NULL AND p.${ContactsCols.mergedIntoId} IS NULL '
      "AND p.${ContactsCols.lifecycle} = 'lead' AND p.${ContactsCols.temperature} = 'hot' "
      'AND $_messageable';

  /// People whose current number Meta found without WhatsApp (not set so by hand).
  static const String unreachable =
      'SELECT p.$_id AS id, p.${ContactsCols.fullName} AS full_name, '
      'i.${ChannelIdentitiesCols.address} AS phone, MAX(i.${CommonCols.updatedAt}) AS since '
      'FROM ${Tables.channelIdentities} i JOIN ${Tables.contacts} p '
      'ON p.$_id = i.${ChannelIdentitiesCols.contactId} '
      "WHERE i.$_del IS NULL AND i.${ChannelIdentitiesCols.waState} = 'none' "
      "AND COALESCE(i.${ChannelIdentitiesCols.waStateBy}, '') != 'manual' "
      'AND i.${ChannelIdentitiesCols.address} = p.${ContactsCols.phoneE164} '
      'AND p.$_del IS NULL AND p.${ContactsCols.mergedIntoId} IS NULL AND $_messageable '
      'GROUP BY p.$_id';

  /// Messages to send by hand, oldest first, with the flow that asked for one (specs/017).
  static const String manual =
      'SELECT m.$_id AS id, COALESCE(m.${MessagesCols.contactId}, c.${ConversationsCols.contactId}) '
      'AS contact_id, p.${ContactsCols.fullName} AS full_name, '
      'COALESCE(i.${ChannelIdentitiesCols.address}, p.${ContactsCols.phoneE164}) AS phone, '
      'm.${MessagesCols.body} AS body, m.${MessagesCols.occurredAt} AS occurred_at, '
      'f.${FlowsCols.nameEn} AS flow_en, f.${FlowsCols.nameAr} AS flow_ar '
      'FROM ${Tables.messages} m '
      'LEFT JOIN ${Tables.conversations} c ON c.$_id = m.${MessagesCols.conversationId} '
      'LEFT JOIN ${Tables.channelIdentities} i ON i.$_id = c.${ConversationsCols.identityId} '
      'LEFT JOIN ${Tables.contacts} p '
      'ON p.$_id = COALESCE(m.${MessagesCols.contactId}, c.${ConversationsCols.contactId}) '
      'LEFT JOIN ${Tables.flows} f ON f.$_id = m.${MessagesCols.flowId} '
      "WHERE m.${MessagesCols.sentVia} = 'manual' AND m.${MessagesCols.state} = 'manual_pending' "
      'AND m.$_del IS NULL ORDER BY datetime(m.${MessagesCols.occurredAt})';

  /// Open calls the flows asked for (specs/017 `flow_tasks`), oldest due first. Synced to every
  /// member; the Desk shows them to who replies to messages (the outcome needs `inbox.reply`).
  static const String flowCalls =
      'SELECT t.$_id AS id, t.${FlowTasksCols.contactId} AS contact_id, '
      'p.${ContactsCols.fullName} AS full_name, p.${ContactsCols.phoneE164} AS phone, '
      't.${FlowTasksCols.titleEn} AS title_en, t.${FlowTasksCols.titleAr} AS title_ar, '
      't.${FlowTasksCols.note} AS note, t.${FlowTasksCols.roleId} AS role_id, '
      't.${FlowTasksCols.dueAt} AS due_at, f.${FlowsCols.nameEn} AS flow_en, '
      'f.${FlowsCols.nameAr} AS flow_ar, t.${FlowTasksCols.suggestionKey} AS suggestion_key '
      'FROM ${Tables.flowTasks} t '
      'JOIN ${Tables.contacts} p ON p.$_id = t.${FlowTasksCols.contactId} '
      'LEFT JOIN ${Tables.flows} f ON f.$_id = t.${FlowTasksCols.flowId} '
      "WHERE t.$_del IS NULL AND t.${FlowTasksCols.status} = 'open' "
      "AND t.${FlowTasksCols.kind} = 'call' AND p.$_del IS NULL "
      'ORDER BY datetime(t.${FlowTasksCols.dueAt})';

  /// Open booking requests from the website (specs/024), oldest first. Only holders of `appointments.manage` ever
  /// receive these rows from the server; the Desk shows them to the same people.
  static const String webRequests =
      'SELECT t.$_id AS id, t.${FlowTasksCols.contactId} AS contact_id, '
      'p.${ContactsCols.fullName} AS full_name, p.${ContactsCols.phoneE164} AS phone, '
      't.${FlowTasksCols.note} AS note, t.${FlowTasksCols.data} AS data, '
      't.${CommonCols.createdAt} AS created_at, '
      'd.${DoctorsCols.name} AS doctor_name, i.${CatalogItemsCols.name} AS item_name, '
      'h.$_id AS held_id, h.${AppointmentsCols.date} AS held_date, h.${AppointmentsCols.starts} AS held_starts '
      'FROM ${Tables.flowTasks} t '
      'JOIN ${Tables.contacts} p ON p.$_id = t.${FlowTasksCols.contactId} '
      "LEFT JOIN ${Tables.doctors} d ON d.$_id = json_extract(t.${FlowTasksCols.data}, '\$.doctor_id') "
      // A request that holds a place (specs/024 FR-034a): its appointment, while still `requested`.
      "LEFT JOIN ${Tables.appointments} h ON h.$_id = json_extract(t.${FlowTasksCols.data}, '\$.appointment_id') "
      "AND h.${AppointmentsCols.status} = 'requested' AND h.$_del IS NULL "
      'LEFT JOIN ${Tables.catalogItems} i '
      "ON i.$_id = json_extract(t.${FlowTasksCols.data}, '\$.item_id') "
      "WHERE t.$_del IS NULL AND t.${FlowTasksCols.status} = 'open' "
      "AND t.${FlowTasksCols.kind} = 'web_request' AND p.$_del IS NULL "
      'ORDER BY datetime(t.${CommonCols.createdAt})';

  /// Conversations the AI rated with low confidence that reception has not checked (specs/017).
  static const String ratingChecks =
      'SELECT c.$_id AS id, c.${ConversationsCols.ratingAt} AS rating_at, '
      'p.${ContactsCols.fullName} AS full_name, i.${ChannelIdentitiesCols.address} AS address '
      'FROM ${Tables.conversations} c '
      'JOIN ${Tables.channelIdentities} i ON i.$_id = c.${ConversationsCols.identityId} '
      'LEFT JOIN ${Tables.contacts} p ON p.$_id = c.${ConversationsCols.contactId} '
      "WHERE c.$_del IS NULL AND c.${ConversationsCols.ratingSource} = 'ai' "
      "AND c.${ConversationsCols.aiConfidence} = 'low' "
      "AND COALESCE(c.${ConversationsCols.ratingChecked}, 0) NOT IN (1, '1', 'true')";

  /// The clinic's reply limit (minutes).
  static const String replyLimit =
      'SELECT ${ChannelConnectionsCols.replyLimitMinutes} AS n FROM ${Tables.channelConnections} '
      "WHERE ${ChannelConnectionsCols.channel} = 'whatsapp' AND $_del IS NULL "
      'ORDER BY ${CommonCols.updatedAt} DESC LIMIT 1';
}
