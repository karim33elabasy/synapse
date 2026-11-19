import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/staff_tasks_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/booking/data/models/appointment_model.dart';
import 'package:synapse/features/call_items/domain/call_item.dart';

/// The queries of the call items and the rows they read.
abstract class CallItemsSql {
  /// The item with its booking (as it is now: the patient's name and phone). The item's own
  /// columns carry a `ci_` prefix so they never clash with the booking's.
  static const String _select =
      '''
SELECT ci.id AS ci_id, ci.branch_id AS ci_branch_id, ci.source_id AS ci_source_id,
       ci.doctor_id AS ci_doctor_id, ci.date AS ci_date, ci.change AS ci_change,
       ci.new_doctor_id AS ci_new_doctor_id, ci.new_date AS ci_new_date,
       ci.new_starts_min AS ci_new_starts_min, ci.was_date AS ci_was_date,
       ci.was_starts_min AS ci_was_starts_min, ci.status AS ci_status, ci.created_at AS ci_created_at,
       ci.absence_id AS ci_absence_id, ci.group_key AS ci_group_key, ci.outcome AS ci_outcome,
       ci.old_price_minor AS ci_old_price_minor, ci.new_price_minor AS ci_new_price_minor,
       c.phone2 AS ci_phone2,
       ad.name AS ci_doctor_name, nd.name AS ci_new_doctor_name,
       a.id, a.branch_id, a.doctor_id, a.contact_id, a.item_id, a.kind, a.source, a.date, a.starts,
       a.ends, a.status, a.cancel_reason_code, a.cancel_reason_text, a.confirm_state, a.notes,
       a.device_id, a.booking_mode, a.period_id, a.booking_no, a.is_extra,
       c.full_name AS patient_name, c.phone_e164 AS patient_phone,
       d.name AS doctor_name, i.name AS service_name, p.starts AS period_starts
FROM ${Tables.callItems} ci
JOIN ${Tables.appointments} a ON a.id = ci.appointment_id
LEFT JOIN ${Tables.doctorPeriods} p ON p.id = a.period_id
LEFT JOIN ${Tables.contacts} c ON c.id = a.contact_id
LEFT JOIN ${Tables.doctors} d ON d.id = a.doctor_id
LEFT JOIN ${Tables.catalogItems} i ON i.id = a.item_id
LEFT JOIN ${Tables.doctors} ad ON ad.id = ci.doctor_id
LEFT JOIN ${Tables.doctors} nd ON nd.id = ci.new_doctor_id
''';

  /// The open items of a branch from a day on.
  static const String openOfBranch =
      "$_select WHERE ci.deleted_at IS NULL AND ci.branch_id = ? AND ci.status = 'open' "
      'AND ci.date >= ? ORDER BY ci.created_at';

  /// The attempts of those items.
  static const String triesOfBranch =
      'SELECT call_item_id, outcome, called_at FROM ${Tables.reminderCalls} '
      'WHERE deleted_at IS NULL AND call_item_id IN (SELECT id FROM ${Tables.callItems} '
      "WHERE deleted_at IS NULL AND branch_id = ? AND status = 'open' AND date >= ?)";

  /// Every item of one doctor's day override: the closed ones (an earlier application, undone)
  /// first, so the open item of a booking comes last.
  static const String ofSource =
      '$_select WHERE ci.deleted_at IS NULL AND ci.source_id = ? '
      "ORDER BY ci.status = 'open', ci.created_at";

  static const String triesOfSource =
      'SELECT call_item_id, outcome, called_at FROM ${Tables.reminderCalls} '
      'WHERE deleted_at IS NULL AND call_item_id IN (SELECT id FROM ${Tables.callItems} '
      'WHERE source_id = ?)';

  /// The status and outcome of one item (null: no such item yet).
  static const String statusOf = 'SELECT status, outcome FROM ${Tables.callItems} WHERE id = ?';

  /// Every item of an absence (specs/011 US3), open or closed (`[absenceId]`).
  static const String ofAbsence =
      '$_select WHERE ci.deleted_at IS NULL AND ci.absence_id = ? ORDER BY ci.created_at';

  static const String triesOfAbsence =
      'SELECT call_item_id, outcome, called_at FROM ${Tables.reminderCalls} '
      'WHERE deleted_at IS NULL AND call_item_id IN (SELECT id FROM ${Tables.callItems} '
      'WHERE absence_id = ?)';

  /// The open items of one booking in an absence (`[absenceId, appointmentId]`).
  static const String openOfAbsenceBooking =
      'SELECT id FROM ${Tables.callItems} WHERE absence_id = ? AND appointment_id = ? '
      "AND status = 'open' AND deleted_at IS NULL";

  /// A built-in flag, when it has synced to this PC (`[flagId]`).
  static const String flag = 'SELECT id FROM ${Tables.patientFlags} WHERE id = ?';

  /// The patient's link to a flag, on or off (`[contactId, flagId]`).
  static const String flagLink =
      'SELECT id, deleted_at FROM ${Tables.contactFlags} WHERE contact_id = ? AND flag_id = ?';

  static const String openIdsOfSource =
      "SELECT id FROM ${Tables.callItems} WHERE source_id = ? AND status = 'open' "
      'AND deleted_at IS NULL';

  /// The items read from [rows] with their attempts from [tries].
  static List<CallItem> items(List<DbRow> rows, List<DbRow> tries, {required DateTime now}) {
    final Map<String, List<CallTry>> byItem = <String, List<CallTry>>{};
    for (final DbRow t in tries) {
      final String? id = t[ReminderCallsCols.callItemId] as String?;
      if (id == null) {
        continue;
      }
      byItem
          .putIfAbsent(id, () => <CallTry>[])
          .add(
            CallTry(
              outcome: (t[ReminderCallsCols.outcome] as String?) ?? '',
              at: DateTime.tryParse((t[ReminderCallsCols.calledAt] as String?) ?? '') ?? now,
            ),
          );
    }
    return <CallItem>[
      for (final DbRow r in rows)
        CallItem(
          id: r['ci_id']! as String,
          branchId: (r['ci_branch_id'] as String?) ?? '',
          appointment: AppointmentModel.fromRow(r),
          date: (r['ci_date'] as String?) ?? '',
          change: CallChange.fromWire(r['ci_change']),
          createdAt: DateTime.tryParse((r['ci_created_at'] as String?) ?? '') ?? now,
          sourceId: r['ci_source_id'] as String?,
          doctorId: r['ci_doctor_id'] as String?,
          newDoctorId: r['ci_new_doctor_id'] as String?,
          doctorName: r['ci_doctor_name'] as String?,
          newDoctorName: r['ci_new_doctor_name'] as String?,
          newDate: r['ci_new_date'] as String?,
          newStartsMin: (r['ci_new_starts_min'] as num?)?.toInt(),
          wasDate: r['ci_was_date'] as String?,
          wasStartsMin: (r['ci_was_starts_min'] as num?)?.toInt(),
          closed: r['ci_status'] == 'closed',
          tries: byItem[r['ci_id']] ?? const <CallTry>[],
          absenceId: r['ci_absence_id'] as String?,
          groupKey: r['ci_group_key'] as String?,
          outcome: CallItemOutcome.fromWire(r['ci_outcome']),
          oldPriceMinor: (r['ci_old_price_minor'] as num?)?.toInt(),
          newPriceMinor: (r['ci_new_price_minor'] as num?)?.toInt(),
          patientPhone2: r['ci_phone2'] as String?,
        ),
    ];
  }
}
