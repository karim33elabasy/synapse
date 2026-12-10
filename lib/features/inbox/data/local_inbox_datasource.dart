import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/cols/growth_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/settings/data/device_settings_datasource.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/inbox/data/inbox_models.dart';
import 'package:synapse/features/inbox/data/inbox_sql.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_entity.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_extras.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_filter.dart';
import 'package:synapse/features/inbox/domain/entities/message_entity.dart';
import 'package:synapse/features/inbox/domain/params/inbox_params.dart';

/// The Inbox on this PC: live queries on the synced tables, and the few local writes the contract
/// allows (unread count, manual messages, notice marks). Throws; the repository maps errors.
class LocalInboxDatasource {
  const LocalInboxDatasource({required this.db, required this.identity, required this.clock});

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;

  String get _member {
    try {
      return identity.memberId;
    } on Object {
      return '';
    }
  }

  Stream<List<ConversationEntity>> watchConversations(InboxFilter f, {InboxCursor? until}) {
    final (String sql, List<Object?> p) = InboxSql.list(f, memberId: _member, until: until);
    return db
        .watch(sql, parameters: p)
        .map((List<DbRow> rows) => rows.map(InboxModels.conversation).toList(growable: false));
  }

  Future<InboxCursor?> nextPage(InboxFilter f, {String? afterId}) async {
    final (String sql, List<Object?> p) = InboxSql.nextPage(f, memberId: _member, afterId: afterId);
    final List<DbRow> rows = await db.getAll(sql, p);
    if (rows.isEmpty) {
      return null;
    }
    final DbRow last = rows.last;
    return InboxCursor(sortKey: (last['sort_key'] as String?) ?? '', id: last['id']! as String);
  }

  Stream<int> watchWaitingCount() => db
      .watch(InboxSql.waitingCount)
      .map((List<DbRow> rows) => rows.isEmpty ? 0 : ((rows.first['n'] as num?)?.toInt() ?? 0));

  Stream<int> watchOverdueCount() => db
      .watch(InboxSql.overdueCount)
      .map((List<DbRow> rows) => rows.isEmpty ? 0 : ((rows.first['n'] as num?)?.toInt() ?? 0));

  Stream<int> watchNotDeliveredCount() => db
      .watch(InboxSql.notDeliveredCount)
      .map((List<DbRow> rows) => rows.isEmpty ? 0 : ((rows.first['n'] as num?)?.toInt() ?? 0));

  Stream<ConversationEntity?> watchConversation(String id) => db
      .watch(InboxSql.one, parameters: <Object?>[id])
      .map((List<DbRow> rows) => rows.isEmpty ? null : InboxModels.conversation(rows.first));

  Stream<List<MessageEntity>> watchMessages(String conversationId) => db
      .watch(InboxSql.messages, parameters: <Object?>[conversationId])
      .map((List<DbRow> rows) => rows.map(InboxModels.message).toList(growable: false));

  /// Only `unread_count` leaves the PC for a conversation (merge_row); 0 means "read".
  Future<void> markRead(String conversationId) => db.writeTransaction((DbTransaction tx) async {
    final DbRow? row = await tx.getOptional(
      'SELECT ${ConversationsCols.unreadCount} AS n FROM ${Tables.conversations} '
      'WHERE ${CommonCols.id} = ?',
      <Object?>[conversationId],
    );
    if (row == null || ((row['n'] as num?)?.toInt() ?? 0) == 0) {
      return;
    }
    await tx.update(Tables.conversations, conversationId, <String, Object?>{
      ConversationsCols.unreadCount: 0,
    });
  });

  Stream<bool> watchOnline() =>
      db.watchConnection().map((ConnectionStatus s) => s.connected).distinct();

  /// Whether the PC is connected now.
  Future<bool> isOnline() async => (await db.watchConnection().first).connected;

  Stream<InboxConnection> watchConnection() =>
      db.watch(InboxSql.connection).map((List<DbRow> rows) {
        if (rows.isEmpty) {
          return InboxConnection.none;
        }
        final DbRow r = rows.first;
        final String? status = r[ChannelConnectionsCols.status] as String?;
        return InboxConnection(
          connected: status == InboxCodes.connected,
          broken: status == InboxCodes.broken,
          brokenReason: r[ChannelConnectionsCols.brokenReason] as String?,
          manualDailyLimit: (r[ChannelConnectionsCols.manualDailyLimit] as num?)?.toInt() ?? 50,
        );
      });

  /// The start of today on this PC, as UTC text.
  String _todayStart() {
    final DateTime now = clock.now().toLocal();
    return DateTime(now.year, now.month, now.day).toUtc().toIso8601String();
  }

  Stream<int> watchManualLeftToday() =>
      db.watch(InboxSql.manualLeft, parameters: <Object?>[_todayStart()]).map((List<DbRow> rows) {
        final DbRow? r = rows.isEmpty ? null : rows.first;
        final int limit = (r?['lim'] as num?)?.toInt() ?? 50;
        final int used = (r?['used'] as num?)?.toInt() ?? 0;
        return (limit - used).clamp(0, limit);
      });

  /// Writes the manual message as the contract allows: `sent_via = manual`, `manual_pending`, and
  /// the local-only person the server needs.
  Future<void> insertManual(ManualParams p) => db.writeTransaction((DbTransaction tx) async {
    await tx.insert(Tables.messages, <String, Object?>{
      CommonCols.id: p.messageId,
      MessagesCols.conversationId: p.conversationId,
      MessagesCols.contactId: p.contactId,
      MessagesCols.direction: InboxCodes.directionOut,
      MessagesCols.kind: MessageKind.text.value,
      MessagesCols.body: p.text.trim(),
      MessagesCols.sentVia: InboxCodes.sentViaManual,
      MessagesCols.state: MessageState.manualPending.value,
      MessagesCols.senderMemberId: _member,
      MessagesCols.occurredAt: clock.now().toUtc().toIso8601String(),
    });
  });

  /// The person asked for no messages (on the contact, or on a number of theirs).
  Future<bool> doNotMessage(String contactId) async {
    final DbRow? r = await db.getOptional(
      'SELECT (SELECT ${ContactsCols.doNotMessage} FROM ${Tables.contacts} '
      'WHERE ${CommonCols.id} = ?) AS dnm, '
      '(SELECT COUNT(*) FROM ${Tables.channelIdentities} '
      'WHERE ${ChannelIdentitiesCols.contactId} = ? AND ${CommonCols.deletedAt} IS NULL '
      "AND ${ChannelIdentitiesCols.permission} = 'withdrawn') AS withdrawn",
      <Object?>[contactId, contactId],
    );
    final Object? d = r?['dnm'];
    return d == 1 || d == true || d == '1' || d == 'true' || ((r?['withdrawn'] as num?) ?? 0) > 0;
  }

  /// This PC's device setting: the note about the clinic's number was shown once.
  static const String manualNoteKey = 'inbox.manual.note_seen';

  /// True the first time on this PC (and marks it shown): the manual dialog then says that answers
  /// reach the Inbox only when WhatsApp on this PC uses the clinic's number.
  Future<bool> takeManualNote() async {
    final LocalDeviceSettingsDatasource s = LocalDeviceSettingsDatasource(db: db);
    if (await s.readValue(manualNoteKey) == '1') {
      return false;
    }
    await s.writeValue(manualNoteKey, '1');
    return true;
  }

  Future<void> finishManual(FinishManualParams p) => db.writeTransaction((DbTransaction tx) async {
    final String now = clock.now().toUtc().toIso8601String();
    await tx.update(
      Tables.messages,
      p.messageId,
      p.sent
          ? <String, Object?>{
              MessagesCols.state: MessageState.manualSent.value,
              MessagesCols.sentAt: now,
            }
          : <String, Object?>{
              MessagesCols.state: MessageState.failed.value,
              MessagesCols.failureCode: p.notSent
                  ? InboxCodes.manualNotSent
                  : InboxCodes.manualNoWhatsapp,
              MessagesCols.failedAt: now,
            },
    );
  });

  Stream<List<MessageEntity>> watchPersonMessages(String contactId, int limit) => db
      .watch(InboxSql.personMessages, parameters: <Object?>[contactId, limit])
      .map((List<DbRow> rows) => rows.map(InboxModels.message).toList(growable: false));

  Stream<String?> watchPersonConversation(String contactId) => db
      .watch(InboxSql.personConversation, parameters: <Object?>[contactId])
      .map((List<DbRow> rows) => rows.isEmpty ? null : rows.first[CommonCols.id] as String?);

  Stream<List<InboundNotice>> watchUnnoticed() => db
      .watch(InboxSql.unnoticed)
      .map(
        (List<DbRow> rows) => <InboundNotice>[
          for (final DbRow r in rows)
            InboundNotice(
              messageId: r['id']! as String,
              conversationId: (r['conversation_id'] as String?) ?? '',
              from: (r['full_name'] as String?) ?? (r['address'] as String?) ?? '',
              text: (r['body'] as String?) ?? '',
              occurredAt:
                  InboxModels.date(r['occurred_at']) ??
                  DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
            ),
        ],
      );

  /// Device-only marks: each inbound message is told about once on this PC.
  Future<void> markNoticed(List<String> ids) => db.writeTransaction((DbTransaction tx) async {
    final String now = clock.now().toUtc().toIso8601String();
    for (final String id in ids) {
      await tx.executeLocal(
        'INSERT INTO ${Tables.inboxAlertMarks} (${CommonCols.id}, '
        '${InboxAlertMarksCols.messageId}, ${InboxAlertMarksCols.shownAt}) '
        'SELECT ?, ?, ? WHERE NOT EXISTS (SELECT 1 FROM ${Tables.inboxAlertMarks} '
        'WHERE ${CommonCols.id} = ?)',
        <Object?>[id, id, now, id],
      );
    }
  });
}
