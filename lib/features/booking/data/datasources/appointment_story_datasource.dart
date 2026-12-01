import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/booking/domain/entities/appointment_story.dart';

/// Puts one appointment's story together from this PC's tables (review A item 22): nothing goes to the server, so the
/// sheet opens instantly and offline. Live: a change to the appointment, its queue steps, visit or money redraws it.
class AppointmentStoryDatasource {
  const AppointmentStoryDatasource({required this.db});

  final AppDatabase db;

  static const String _trigger =
      'SELECT (SELECT updated_at FROM ${Tables.appointments} WHERE id = ?1) AS a, '
      '(SELECT COUNT(*) FROM ${Tables.queueMoves} WHERE appointment_id = ?1) AS m, '
      "(SELECT MAX(done_at) FROM ${Tables.flowTasks} WHERE kind = 'web_request' "
      "AND json_extract(data, '\$.appointment_id') = ?1) AS w, "
      '(SELECT MAX(updated_at) FROM ${Tables.queueTickets} WHERE appointment_id = ?1) AS t, '
      '(SELECT COUNT(*) FROM ${Tables.visits} WHERE appointment_id = ?1) AS v, '
      '(SELECT COUNT(*) FROM ${Tables.payments} WHERE appointment_id = ?1 OR invoice_id IN '
      '(SELECT id FROM ${Tables.invoices} WHERE appointment_id = ?1)) AS p';

  static const String _appointment =
      'SELECT a.*, d.name AS doctor_name, d.title AS doctor_title, i.name AS item_name, '
      'mb.display_name AS booked_by, mc.display_name AS confirmed_by '
      'FROM ${Tables.appointments} a '
      'LEFT JOIN ${Tables.doctors} d ON d.id = a.doctor_id '
      'LEFT JOIN ${Tables.catalogItems} i ON i.id = a.item_id '
      'LEFT JOIN ${Tables.members} mb ON mb.id = a.created_by '
      'LEFT JOIN ${Tables.members} mc ON mc.id = a.confirm_by '
      'WHERE a.id = ?';

  /// The `web_request` task of a website request (specs/024 FR-034a): who answered it and when.
  static const String _request =
      'SELECT t.outcome, t.outcome_note, t.done_at, m.display_name AS by_name FROM ${Tables.flowTasks} t '
      'LEFT JOIN ${Tables.members} m ON m.id = t.done_by '
      "WHERE t.kind = 'web_request' AND t.deleted_at IS NULL AND json_extract(t.data, '\$.appointment_id') = ? "
      'ORDER BY t.done_at DESC LIMIT 1';

  static const String _moves =
      'SELECT q.id, q.action, q.at, q.reason_code, q.reason_text, q.undoes, m.display_name AS by_name '
      'FROM ${Tables.queueMoves} q LEFT JOIN ${Tables.members} m ON m.id = q.moved_by '
      'WHERE q.appointment_id = ? ORDER BY q.at';

  static const String _tickets =
      'SELECT arrived_at, in_room_at, done_at FROM ${Tables.queueTickets} '
      'WHERE appointment_id = ? ORDER BY arrived_at';

  static const String _events =
      'SELECT e.event_type_key AS k, e.occurred_at AS at, e.data, m.display_name AS by_name '
      'FROM ${Tables.events} e LEFT JOIN ${Tables.members} m ON m.id = e.actor_member_id '
      "WHERE e.event_type_key IN ('appointment_rescheduled', 'appointment_cancelled', 'appointment_no_show', "
      "'appointment_confirm_call') AND json_extract(e.data, '\$.appointment_id') = ?";

  static const String _visits =
      'SELECT v.id, v.visited_at, m.display_name AS by_name FROM ${Tables.visits} v '
      'LEFT JOIN ${Tables.members} m ON m.id = v.created_by '
      'WHERE v.appointment_id = ? AND v.deleted_at IS NULL';

  static const String _items =
      'SELECT COALESCE(ci.name, vi.notes, \'\') AS name FROM ${Tables.visitItems} vi '
      'LEFT JOIN ${Tables.catalogItems} ci ON ci.id = vi.item_id '
      'WHERE vi.deleted_at IS NULL AND vi.visit_id IN '
      '(SELECT id FROM ${Tables.visits} WHERE appointment_id = ? AND deleted_at IS NULL)';

  static const String _invoiced =
      'SELECT COALESCE(SUM(i.total_minor), 0) AS total, MAX(i.currency) AS currency FROM ${Tables.invoices} i '
      'WHERE i.appointment_id = ? AND NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} x WHERE x.invoice_id = i.id)';

  static const String _money =
      'SELECT receipt_no, kind, amount_minor, paid_at FROM ${Tables.payments} '
      'WHERE appointment_id = ?1 OR invoice_id IN '
      '(SELECT i.id FROM ${Tables.invoices} i WHERE i.appointment_id = ?1) ORDER BY paid_at';

  Stream<AppointmentStory?> watch(String id) =>
      db.watch(_trigger, parameters: <Object?>[id]).asyncMap((_) => load(id));

  static DateTime? _t(Object? v) => v is String ? DateTime.tryParse(v)?.toUtc() : null;

  static int? _minutes(String? clock) {
    if (clock == null) {
      return null;
    }
    final List<String> p = clock.split(':');
    final int? h = int.tryParse(p.first);
    final int? m = p.length > 1 ? int.tryParse(p[1]) : 0;
    return h == null || m == null ? null : h * 60 + m;
  }

  Future<AppointmentStory?> load(String id) async {
    final DbRow? a = await db.getOptional(_appointment, <Object?>[id]);
    if (a == null) {
      return null;
    }
    final List<StoryStep> steps = <StoryStep>[];
    final String kind = (a['kind'] as String?) ?? 'new';
    final DateTime? created = _t(a['created_at']);
    // A row that held a place for a website request carries `hold_counts` (specs/024 FR-034a).
    final bool wasRequest = a['hold_counts'] != null;
    if (created != null && kind != 'walk_in') {
      steps.add(
        StoryStep(
          kind: wasRequest ? StoryStepKind.requested : StoryStepKind.booked,
          at: created,
          by: wasRequest ? null : a['booked_by'] as String?,
          detail: wasRequest ? null : a['source'] as String?,
        ),
      );
    }
    if (wasRequest) {
      final String? reason = a['cancel_reason_code'] as String?;
      final DbRow? t = await db.getOptional(_request, <Object?>[id]);
      final DateTime? answered = _t(t?['done_at']);
      if (reason == 'request_expired') {
        final DateTime? at = _t(a['updated_at']);
        if (at != null) {
          steps.add(StoryStep(kind: StoryStepKind.requestExpired, at: at));
        }
      } else if (answered != null && (t?['outcome'] == 'booked' || t?['outcome'] == 'declined')) {
        steps.add(
          StoryStep(
            kind: t!['outcome'] == 'booked'
                ? StoryStepKind.requestConfirmed
                : StoryStepKind.requestDeclined,
            at: answered,
            by: t['by_name'] as String?,
            detail: t['outcome'] == 'declined' ? t['outcome_note'] as String? : null,
          ),
        );
      }
    }
    final DateTime? confirmed = _t(a['confirm_at']);
    if (confirmed != null && a['confirm_state'] == 'confirmed') {
      steps.add(
        StoryStep(kind: StoryStepKind.confirmed, at: confirmed, by: a['confirmed_by'] as String?),
      );
    }
    for (final DbRow e in await db.getAll(_events, <Object?>[id])) {
      final DateTime? at = _t(e['at']);
      if (at == null) {
        continue;
      }
      String? reason;
      try {
        final Object? d = jsonDecode((e['data'] as String?) ?? '{}');
        if (d is Map) {
          reason = (d['reason_code'] ?? d['outcome']) as String?;
        }
      } on FormatException {
        reason = null;
      }
      final StoryStepKind? k = switch (e['k']) {
        'appointment_rescheduled' => StoryStepKind.rescheduled,
        'appointment_cancelled' => StoryStepKind.cancelled,
        'appointment_no_show' => StoryStepKind.noShow,
        'appointment_confirm_call' => StoryStepKind.confirmCall,
        _ => null,
      };
      if (k != null) {
        steps.add(StoryStep(kind: k, at: at, by: e['by_name'] as String?, detail: reason));
      }
    }
    final List<DbRow> tickets = await db.getAll(_tickets, <Object?>[id]);
    for (final DbRow t in tickets) {
      final DateTime? at = _t(t['arrived_at']);
      if (at != null) {
        steps.add(StoryStep(kind: StoryStepKind.arrived, at: at));
      }
    }
    final List<DbRow> moves = await db.getAll(_moves, <Object?>[id]);
    final Set<String> undone = <String>{
      for (final DbRow m in moves)
        if (m['action'] == 'step_undone' && m['undoes'] is String) m['undoes']! as String,
    };
    for (final DbRow m in moves) {
      final StoryStepKind? k = switch (m['action']) {
        'called' => StoryStepKind.called,
        'went_in' => StoryStepKind.wentIn,
        'done' => StoryStepKind.out,
        'not_here' => StoryStepKind.notHere,
        'left' => StoryStepKind.left,
        'doctor_changed' => StoryStepKind.doctorChanged,
        _ => null,
      };
      final DateTime? at = _t(m['at']);
      if (k != null && at != null) {
        steps.add(
          StoryStep(
            kind: k,
            at: at,
            by: m['by_name'] as String?,
            detail: (m['reason_text'] ?? m['reason_code']) as String?,
            undone: undone.contains(m['id']),
          ),
        );
      }
    }
    for (final DbRow v in await db.getAll(_visits, <Object?>[id])) {
      final DateTime? at = _t(v['visited_at']);
      if (at != null) {
        steps.add(
          StoryStep(kind: StoryStepKind.visitRecorded, at: at, by: v['by_name'] as String?),
        );
      }
    }
    if (!steps.any(
          (StoryStep s) =>
              s.kind == StoryStepKind.cancelled ||
              s.kind == StoryStepKind.requestDeclined ||
              s.kind == StoryStepKind.requestExpired,
        ) &&
        a['status'] == 'cancelled') {
      final DateTime? at = _t(a['updated_at']);
      if (at != null) {
        steps.add(
          StoryStep(
            kind: StoryStepKind.cancelled,
            at: at,
            detail: (a['cancel_reason_text'] ?? a['cancel_reason_code']) as String?,
          ),
        );
      }
    }
    steps.sort((StoryStep x, StoryStep y) => x.at.compareTo(y.at));

    int? waited;
    int? inside;
    if (tickets.isNotEmpty) {
      final DbRow t = tickets.last;
      final DateTime? arrived = _t(t['arrived_at']);
      final DateTime? inRoom = _t(t['in_room_at']);
      final DateTime? done = _t(t['done_at']);
      if (arrived != null && inRoom != null) {
        waited = inRoom.difference(arrived).inMinutes;
      }
      if (inRoom != null && done != null) {
        inside = done.difference(inRoom).inMinutes;
      }
    }
    final DbRow? inv = await db.getOptional(_invoiced, <Object?>[id]);
    final String title = ((a['doctor_title'] as String?) ?? '').trim();
    final String doctor = ((a['doctor_name'] as String?) ?? '').trim();
    return AppointmentStory(
      id: id,
      date: (a['date'] as String?) ?? '',
      status: (a['status'] as String?) ?? 'booked',
      source: (a['source'] as String?) ?? 'desk',
      kind: kind,
      startsMin: _minutes(a['starts'] as String?),
      bookingNo: (a['booking_no'] as num?)?.toInt(),
      doctorName: doctor.isEmpty ? null : (title.isEmpty ? doctor : '$title $doctor'),
      serviceName: a['item_name'] as String?,
      steps: steps,
      items: <String>[
        for (final DbRow r in await db.getAll(_items, <Object?>[id]))
          if (((r['name'] as String?) ?? '').trim().isNotEmpty) (r['name']! as String).trim(),
      ],
      currency: (inv?['currency'] as String?) ?? 'EGP',
      invoicedMinor: (inv?['total'] as num?)?.toInt() ?? 0,
      money: <StoryMoney>[
        for (final DbRow p in await db.getAll(_money, <Object?>[id]))
          StoryMoney(
            receiptNo: (p['receipt_no'] as String?) ?? '',
            kind: (p['kind'] as String?) ?? 'payment',
            amountMinor: (p['amount_minor'] as num?)?.toInt() ?? 0,
            at: _t(p['paid_at']) ?? DateTime.now().toUtc(),
          ),
      ],
      waitedMin: waited,
      insideMin: inside,
    );
  }
}
