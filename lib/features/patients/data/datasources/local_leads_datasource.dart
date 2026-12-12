import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/cols/growth_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/phone_util.dart';
import 'package:synapse/features/inbox/domain/entities/ad_touch_entity.dart';
import 'package:synapse/features/patients/data/datasources/leads_sql.dart';
import 'package:synapse/features/patients/domain/entities/came_from.dart';
import 'package:synapse/features/patients/domain/entities/lead_match.dart';
import 'package:synapse/features/patients/domain/entities/ready_list.dart';
import 'package:synapse/features/tags/data/tags_sql.dart';

/// Leads on this PC, and the link of a lead to the patient it became.
///
/// A link is a row of the upload-only `lead_links` table: it waits in the upload queue with every
/// other change (offline too) and the connector sends it as `link_lead`, after the patient it names.
/// The server then moves the lead's conversations, ad touches, journeys and tags to the patient and
/// marks the lead merged; sync brings that back.
class LocalLeadsDatasource {
  const LocalLeadsDatasource({required this.db, required this.clock});

  final AppDatabase db;
  final ClockService clock;

  /// Writes the link inside [tx] (the registration's own transaction, or a link of its own).
  static Future<void> queueLink(
    DbTransaction tx, {
    required String leadId,
    required String patientId,
  }) async {
    final DbRow? lead = await tx.getOptional(
      'SELECT ${ContactsCols.lifecycle} AS l, ${ContactsCols.mergedIntoId} AS m '
      'FROM ${Tables.contacts} WHERE ${CommonCols.id} = ? AND ${CommonCols.deletedAt} IS NULL',
      <Object?>[leadId],
    );
    final DbRow? patient = await tx.getOptional(
      'SELECT ${CommonCols.id} FROM ${Tables.contacts} WHERE ${CommonCols.id} = ? '
      'AND ${CommonCols.deletedAt} IS NULL',
      <Object?>[patientId],
    );
    if (lead == null || patient == null) {
      throw const NotFoundException();
    }
    if (lead['l'] == 'merged' || lead['m'] != null) {
      // Already joined to someone: nothing to send.
      return;
    }
    final DbRow? already = await tx.getOptional(
      'SELECT 1 FROM ${Tables.leadLinks} WHERE ${LeadLinksCols.leadId} = ?',
      <Object?>[leadId],
    );
    if (already != null) {
      return;
    }
    await tx.insert(Tables.leadLinks, <String, Object?>{
      LeadLinksCols.leadId: leadId,
      LeadLinksCols.patientId: patientId,
    });
  }

  static LeadMatch _lead(DbRow r) => LeadMatch(
    id: r['id']! as String,
    name: (r['name'] as String?) ?? '',
    phone: (r['phone'] as String?) ?? '',
    wroteAt: _time(r['wrote_at']),
  );

  /// `datetime()` text is UTC without a zone mark.
  static DateTime? _time(Object? v) {
    if (v is! String || v.isEmpty) {
      return null;
    }
    final bool zoned = v.endsWith('Z') || RegExp(r'[+-]\d\d(:?\d\d)?$').hasMatch(v);
    return DateTime.tryParse(zoned ? v : '${v.replaceFirst(' ', 'T')}Z');
  }

  Future<LeadMatch?> leadOnPhone(String phoneInput) async {
    final PhoneNumber? phone = PhoneUtil.parse(phoneInput);
    if (phone == null) {
      return null;
    }
    final DbRow? r = await db.getOptional(LeadsSql.onPhone, <Object?>[phone.e164]);
    return r == null ? null : _lead(r);
  }

  Future<List<LeadMatch>> recentLeads(int days) async {
    final DateTime since = clock.now().toUtc().subtract(Duration(days: days));
    final String s = since.toIso8601String().substring(0, 19).replaceFirst('T', ' ');
    final List<DbRow> rows = await db.getAll(LeadsSql.recent, <Object?>[s]);
    return rows.map(_lead).toList(growable: false);
  }

  /// Queues the link; true when the PC is online now (it goes at once).
  Future<bool> linkLead({required String leadId, required String patientId}) async {
    await db.writeTransaction(
      (DbTransaction tx) => queueLink(tx, leadId: leadId, patientId: patientId),
    );
    return isOnline();
  }

  Future<bool> isOnline() async => (await db.watchConnection().first).connected;

  Stream<bool> watchLinkWaiting(String contactId) => db
      .watch(LeadsSql.waiting, parameters: <Object?>[contactId, contactId])
      .map((List<DbRow> r) => r.isNotEmpty && ((r.first['n'] as num?) ?? 0) > 0);

  Stream<int> watchLeadCount() => db
      .watch(LeadsSql.count)
      .map((List<DbRow> r) => r.isEmpty ? 0 : ((r.first['n'] as num?) ?? 0).toInt());

  /// How many people each ready list holds (specs/016 T041).
  Stream<Map<ReadyList, int>> watchReadyCounts() {
    final SqlPart q = LeadsSql.readyCounts(clock.now());
    return db.watch(q.sql, parameters: q.params).map((List<DbRow> r) {
      final DbRow? row = r.isEmpty ? null : r.first;
      return <ReadyList, int>{
        for (int i = 0; i < ReadyList.values.length; i++)
          ReadyList.values[i]: ((row?['r$i'] as num?) ?? 0).toInt(),
      };
    });
  }

  Stream<CameFrom?> watchCameFrom(
    String contactId,
  ) => db.watch(LeadsSql.cameFrom, parameters: <Object?>[contactId]).map((List<DbRow> rows) {
    if (rows.isEmpty) {
      return null;
    }
    final DbRow r = rows.first;
    // A touch of the website form (specs/024): the page and, when the link had one, the campaign.
    if (r['channel'] == 'form') {
      final String headline = ((r['headline'] as String?) ?? '').trim();
      final bool pageOnly = headline.startsWith('page:');
      return CameFrom(
        kind: CameFromKind.form,
        at: DateTime.tryParse((r['touched_at'] as String?) ?? ''),
        page: AdTouchEntity.formPageOf(headline, (r['source_url'] as String?) ?? ''),
        campaign: pageOnly || headline.isEmpty ? null : headline,
      );
    }
    if (r['ad_id'] is String) {
      return CameFrom(
        kind: CameFromKind.ad,
        headline: r['headline'] as String?,
        at: DateTime.tryParse((r['touched_at'] as String?) ?? ''),
      );
    }
    // A first touch is only ever an ad; this member cannot read its details (no Inbox).
    if (r['touch_id'] is String && r['headline'] == null && r['touched_at'] == null) {
      return const CameFrom(kind: CameFromKind.ad);
    }
    final Object? source = r['source'];
    // What reception asked at the desk ("How did you hear about us?") is shown as it was answered.
    if (source is String && const <String>{'referral', 'ad', 'website', 'other'}.contains(source)) {
      return CameFrom(kind: CameFromKind.heard, heard: source);
    }
    return CameFrom(kind: source == 'whatsapp' ? CameFromKind.directMessage : CameFromKind.walkIn);
  });
}
