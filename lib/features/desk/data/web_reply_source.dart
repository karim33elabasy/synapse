import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';

/// What the WhatsApp reply to a website request needs, read from this PC (specs/031 C): the visit booked, the
/// clinic's name, whether the number refused WhatsApp, and the inbox conversation when the inbox is connected.
class WebReplyFacts {
  const WebReplyFacts({
    this.date,
    this.time,
    this.doctor,
    this.branch,
    this.branchAddress,
    this.clinic,
    this.refused = false,
    this.conversationId,
  });

  final String? date;
  final String? time;
  final String? doctor;
  final String? branch;
  final String? branchAddress;
  final String? clinic;

  /// The number's WhatsApp consent is "refused", or the person asked for no messages: offer a call instead.
  final bool refused;

  /// The person's WhatsApp conversation in the inbox (synced only where the inbox may be read).
  final String? conversationId;
}

class WebReplySource {
  const WebReplySource({required this.db});

  final AppDatabase db;

  /// The setting of this PC: `never` = do not offer the message after Confirm / Decline.
  static const String offerKey = 'web_reply_offer';

  Future<WebReplyFacts> facts({
    required String contactId,
    required String phone,
    String? appointmentId,
  }) async {
    final DbRow? a = appointmentId == null
        ? null
        : await db.getOptional(
            'SELECT a.date AS date, a.starts AS starts, d.name AS doctor, b.name AS branch, '
            'b.address AS address FROM ${Tables.appointments} a '
            'LEFT JOIN ${Tables.doctors} d ON d.id = a.doctor_id '
            'LEFT JOIN ${Tables.branches} b ON b.id = a.branch_id WHERE a.id = ?',
            <Object?>[appointmentId],
          );
    final DbRow? org = await db.getOptional('SELECT name FROM ${Tables.organizations} LIMIT 1');
    final DbRow? c = await db.getOptional(
      "SELECT COALESCE(c.do_not_message, 0) AS dnm, (SELECT s.status FROM ${Tables.channelConsents} s "
      "WHERE s.deleted_at IS NULL AND s.channel = 'whatsapp' AND s.address = ? "
      'ORDER BY s.changed_at DESC LIMIT 1) AS consent FROM ${Tables.contacts} c WHERE c.id = ?',
      <Object?>[phone, contactId],
    );
    final DbRow? conv = await db.getOptional(
      'SELECT cv.id AS id FROM ${Tables.conversations} cv '
      'JOIN ${Tables.channelIdentities} ci ON ci.id = cv.identity_id '
      "WHERE ci.channel = 'whatsapp' AND (cv.contact_id = ? OR ci.address = ?) "
      'ORDER BY cv.last_message_at DESC LIMIT 1',
      <Object?>[contactId, phone],
    );
    return WebReplyFacts(
      date: a?['date'] as String?,
      time: a?['starts'] as String?,
      doctor: a?['doctor'] as String?,
      branch: a?['branch'] as String?,
      branchAddress: a?['address'] as String?,
      clinic: org?['name'] as String?,
      refused: (c?['dnm'] as int? ?? 0) == 1 || c?['consent'] == 'refused',
      conversationId: conv?['id'] as String?,
    );
  }

  /// The message was opened to send: a line on the person's timeline (offline, uploads like any event).
  Future<void> logSent(
    String contactId, {
    required String kind,
    required String to,
    required String via,
  }) => db.writeTransaction(
    (DbTransaction tx) => tx.insertEvent(
      contactId: contactId,
      typeKey: 'whatsapp_reply_sent',
      data: <String, Object?>{'kind': kind, 'to': to, 'via': via},
    ),
  );
}
