import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/patients/data/datasources/contact_roots_sql.dart';
import 'package:synapse/features/patients/domain/entities/person_card.dart';
import 'package:synapse/features/patients/domain/entities/person_stage.dart';

/// The 360° card (specs/031 section 7), read from this PC only: works offline. What a PC does not hold (money for
/// roles without it, messages without the inbox, ad touches without the inbox or ads report) is simply absent.
/// Notes, tasks and calls logged from the card are written here and upload like any other row.
class PersonCardDatasource {
  const PersonCardDatasource({required this.db, required this.clock});

  final AppDatabase db;
  final ClockService clock;

  static const String _ids = ContactRoot.ids;

  /// Marks a call task typed by staff on the card (upload only; the server stores none).
  static const String personTaskKey = 'person';

  static String _source(String col) =>
      "(SELECT json_object('channel', t.channel, 'headline', t.headline, 'url', t.source_url, "
      "'kind', t.source_type, 'at', t.touched_at) FROM ${Tables.adTouches} t WHERE t.id = c.$col)";

  static final String cardSql =
      'SELECT c.id, c.code, c.full_name, c.phone_e164, c.stage, c.lifecycle, c.stage_reason, c.temperature, '
      'c.do_not_message, c.source, c.created_at, '
      '(SELECT o.currency FROM ${Tables.organizations} o WHERE o.id = c.org_id) AS currency, '
      '(SELECT m.display_name FROM ${Tables.members} m WHERE m.id = c.owner_member_id) AS owner_name, '
      '${_source('first_touch_id')} AS first_touch, ${_source('last_touch_id')} AS last_touch, '
      '(SELECT MAX(v.visited_at) FROM ${Tables.visits} v WHERE v.deleted_at IS NULL '
      'AND v.contact_id IN ($_ids)) AS last_visit, '
      "(SELECT json_object('id', a.id, 'date', a.date, 'starts', a.starts, 'confirm', a.confirm_state, "
      "'status', a.status) FROM ${Tables.appointments} a WHERE a.deleted_at IS NULL "
      "AND a.status IN ('requested', 'booked', 'confirmed') AND a.date >= ? AND a.contact_id IN ($_ids) "
      'ORDER BY a.date, a.starts LIMIT 1) AS next_booking, '
      "(SELECT COUNT(*) FROM ${Tables.appointments} a WHERE a.deleted_at IS NULL AND a.status = 'no_show' "
      'AND a.contact_id IN ($_ids)) AS no_shows, '
      "EXISTS (SELECT 1 FROM ${Tables.flowTasks} f WHERE f.kind = 'web_request' AND f.status = 'open' "
      'AND f.contact_id IN ($_ids)) AS open_request, '
      "(SELECT COUNT(*) FROM ${Tables.flowTasks} f WHERE f.kind = 'call' AND f.status = 'open' "
      'AND f.contact_id IN ($_ids)) AS open_calls, '
      "(SELECT p.title FROM ${Tables.treatmentPlans} p WHERE p.deleted_at IS NULL AND p.status = 'proposed' "
      'AND p.contact_id IN ($_ids) ORDER BY p.proposed_at DESC LIMIT 1) AS plan_awaiting, '
      '(SELECT COUNT(*) FROM ${Tables.treatmentPlanItems} i JOIN ${Tables.treatmentPlans} p ON p.id = i.plan_id '
      "WHERE i.deleted_at IS NULL AND p.deleted_at IS NULL AND p.status = 'accepted' AND i.status = 'planned' "
      'AND p.contact_id IN ($_ids)) AS plan_steps_left, '
      '(SELECT COALESCE(SUM(i.total_minor), 0) FROM ${Tables.invoices} i WHERE i.contact_id IN ($_ids) '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} x WHERE x.invoice_id = i.id)) '
      '- (SELECT COALESCE(SUM(p.amount_minor), 0) FROM ${Tables.payments} p WHERE p.contact_id IN ($_ids)) '
      'AS owed, '
      "(SELECT group_concat(COALESCE(NULLIF(g.name_ar, ''), g.name_en) || '|' || COALESCE(NULLIF(g.name_en, ''), "
      "g.name_ar), char(10)) FROM ${Tables.contactTags} ct JOIN ${Tables.tags} g ON g.id = ct.tag_id "
      'WHERE g.deleted_at IS NULL AND g.archived_at IS NULL AND (ct.expires_at IS NULL OR ct.expires_at > ?) '
      'AND ct.contact_id IN ($_ids)) AS tags, '
      "(SELECT s.status FROM ${Tables.channelConsents} s WHERE s.deleted_at IS NULL AND s.channel = 'whatsapp' "
      'AND s.address = c.phone_e164 ORDER BY s.changed_at DESC LIMIT 1) AS wa_consent, '
      '(SELECT cv.id FROM ${Tables.conversations} cv WHERE cv.contact_id IN ($_ids) '
      'ORDER BY cv.last_message_at DESC LIMIT 1) AS conversation_id, '
      "(SELECT json_extract(e.data, '\$.text') FROM ${Tables.events} e WHERE e.event_type_key = 'note_added' "
      'AND e.contact_id IN ($_ids) ORDER BY e.occurred_at DESC LIMIT 1) AS last_note '
      'FROM ${Tables.contacts} c WHERE c.id = ?';

  List<Object?> _params(String id) {
    final DateTime now = clock.now();
    final String today = _iso(ClinicTime.at(now, ClinicTime.clinicZone).date);
    // Order of the `?` in [cardSql]: visits, (today) appointments, no-shows, request, calls, plan, steps,
    // invoices, payments, (now) tags, conversation, note, the contact.
    return <Object?>[
      id,
      today,
      id,
      id,
      id,
      id,
      id,
      id,
      id,
      id,
      now.toUtc().toIso8601String(),
      id,
      id,
      id,
      id,
    ];
  }

  static String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Stream<PersonCardData?> watch(String contactId) {
    return db
        .watch(cardSql, parameters: _params(contactId))
        .map((List<DbRow> rows) => rows.isEmpty ? null : cardOf(rows.first));
  }

  Future<PersonCardData?> read(String contactId) async {
    final DbRow? r = await db.getOptional(cardSql, _params(contactId));
    return r == null ? null : cardOf(r);
  }

  static int _int(Object? v) => v is int ? v : (v is num ? v.toInt() : 0);

  static String? _text(Object? v) {
    final String s = v is String ? v.trim() : '';
    return s.isEmpty ? null : s;
  }

  static Map<String, Object?> _json(Object? v) {
    if (v is! String || v.isEmpty) {
      return const <String, Object?>{};
    }
    try {
      final Object? d = jsonDecode(v);
      return d is Map
          ? d.map((Object? k, Object? e) => MapEntry<String, Object?>('$k', e))
          : const {};
    } on FormatException {
      return const <String, Object?>{};
    }
  }

  static PersonSource _sourceOf(Object? json, {String? fallbackChannel}) {
    final Map<String, Object?> j = _json(json);
    return PersonSource(
      channel: _text(j['channel']) ?? fallbackChannel,
      headline: _text(j['headline']),
      url: _text(j['url']),
      kind: _text(j['kind']),
      at: DateTime.tryParse(j['at'] as String? ?? ''),
    );
  }

  /// Maps the card row (public for tests).
  static PersonCardData cardOf(DbRow r) {
    final Map<String, Object?> nb = _json(r['next_booking']);
    final DateTime? nbDate = DateTime.tryParse('${nb['date'] ?? ''}');
    final String? source = _text(r['source']);
    return PersonCardData(
      id: r['id']! as String,
      code: r['code'] as String? ?? '',
      name: r['full_name'] as String? ?? '',
      phone: r['phone_e164'] as String? ?? '',
      stage: PersonStage.fromRow(stage: r['stage'], lifecycle: r['lifecycle']),
      stageReason: _text(r['stage_reason']),
      temperature: _text(r['temperature']),
      doNotMessage: _int(r['do_not_message']) == 1,
      ownerName: _text(r['owner_name']),
      firstSource: _sourceOf(r['first_touch'], fallbackChannel: source),
      lastSource: _sourceOf(r['last_touch']),
      since: DateTime.tryParse(r['created_at'] as String? ?? ''),
      lastVisit: DateTime.tryParse(r['last_visit'] as String? ?? ''),
      nextBooking: nb.isEmpty || nbDate == null
          ? null
          : PersonNextBooking(
              id: '${nb['id']}',
              date: DateTime.utc(nbDate.year, nbDate.month, nbDate.day),
              starts: _text(nb['starts']),
              confirmed: nb['confirm'] == 'confirmed' || nb['status'] == 'confirmed',
              isRequest: nb['status'] == 'requested',
            ),
      noShows: _int(r['no_shows']),
      openRequest: _int(r['open_request']) == 1,
      openCalls: _int(r['open_calls']),
      planAwaiting: _text(r['plan_awaiting']),
      planStepsLeft: _int(r['plan_steps_left']),
      owedMinor: _int(r['owed']),
      tags: (_text(r['tags']) ?? '').split('\n').where((String t) => t.isNotEmpty).toList(),
      whatsappConsent: _text(r['wa_consent']),
      conversationId: _text(r['conversation_id']),
      lastNote: _text(r['last_note']),
      currency: _text(r['currency']) ?? 'EGP',
    );
  }

  //══════════════════════════════════════════════
  // WRITES (offline, upload like any row)
  //══════════════════════════════════════════════

  /// A note on the person's timeline (`note_added`).
  Future<void> addNote(String contactId, String text) => db.writeTransaction(
    (DbTransaction tx) => tx.insertEvent(
      contactId: contactId,
      typeKey: 'note_added',
      data: <String, Object?>{'text': text.trim()},
    ),
  );

  /// What came of a phone call made from the card (`call_logged`): `reached`, `no_answer`, `booked`,
  /// `not_interested`, `wrong_number`, with a note. (Open call tasks are closed on the Desk, where the outcome is
  /// recorded by who may reply.)
  Future<void> logCall(String contactId, {required String outcome, String? note}) =>
      db.writeTransaction((DbTransaction tx) {
        final String n = (note ?? '').trim();
        return tx.insertEvent(
          contactId: contactId,
          typeKey: 'call_logged',
          data: <String, Object?>{'outcome': outcome, if (n.isNotEmpty) 'note': n},
        );
      });

  /// A call task about the person, due on [due] (shows on the Desk's list of calls).
  Future<void> addTask(
    String contactId, {
    required String title,
    required DateTime due,
    String? note,
  }) => db.writeTransaction((DbTransaction tx) async {
    final String t = title.trim();
    final String cut = t.length > 120 ? t.substring(0, 120) : t;
    final String n = (note ?? '').trim();
    await tx.insert(Tables.flowTasks, <String, Object?>{
      'contact_id': contactId,
      'kind': 'call',
      'status': 'open',
      // The server's merge_row takes a call task made on a PC through `_growth_merge_task`; `person` is the
      // key of a task typed by staff on the person's card (migration 20270560030000); it is stored without.
      'suggestion_key': personTaskKey,
      'title_ar': cut,
      'title_en': cut,
      'note': n.isEmpty ? null : n,
      'due_at': due.toUtc().toIso8601String(),
    });
  });
}
