import 'package:synapse/core/db/appointment_states.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/patients/data/datasources/contact_roots_sql.dart';

/// The booking queries (specs/004 T029).
abstract class BookingSql {
  static const String _select =
      '''
SELECT a.id, a.branch_id, a.doctor_id, a.contact_id, a.item_id, a.kind, a.source, a.date, a.starts,
       a.ends, a.status, a.cancel_reason_code, a.cancel_reason_text, a.confirm_state, a.notes,
       a.device_id, a.booking_mode, a.period_id, a.booking_no, a.policy_snapshot, a.is_extra,
       a.extra_reason_code, a.extra_reason_text, a.extra_by, a.extra_approved_by, a.extra_approval_id,
       a.covered_for_doctor_id, cf.name AS covered_for_name, a.hold_counts, a.hold_expires_at,
       c.full_name AS patient_name, c.phone_e164 AS patient_phone,
       d.name AS doctor_name, i.name AS service_name
FROM ${Tables.appointments} a
LEFT JOIN ${Tables.contacts} c ON c.id = a.contact_id
LEFT JOIN ${Tables.doctors} d ON d.id = a.doctor_id
LEFT JOIN ${Tables.doctors} cf ON cf.id = a.covered_for_doctor_id
LEFT JOIN ${Tables.catalogItems} i ON i.id = a.item_id
''';

  /// Bookings by id; [marks] is `?,?,…`.
  static String byIds(String marks) => '$_select WHERE a.id IN ($marks)';

  /// One branch's day, by doctor and time.
  static const String day =
      '$_select WHERE a.branch_id = ? AND a.date = ? AND a.deleted_at IS NULL '
      'ORDER BY d.name, a.starts';

  /// One doctor's appointments on one day (every branch: a doctor is in one place at a time).
  static const String doctorDay =
      '$_select WHERE a.doctor_id = ? AND a.date = ? AND a.deleted_at IS NULL ORDER BY a.starts';

  /// One doctor's appointments between two days, inclusive.
  static const String doctorRange =
      '$_select WHERE a.doctor_id = ? AND a.date >= ? AND a.date <= ? AND a.deleted_at IS NULL '
      'ORDER BY a.date, a.starts';

  /// One patient's appointments, newest first.
  static const String patient =
      '$_select WHERE a.contact_id IN (${ContactRoot.ids}) AND a.deleted_at IS NULL ORDER BY a.date DESC, a.starts DESC';

  /// A branch's appointments from a day on (the confirm list and its next working day).
  static const String branchFrom =
      '$_select WHERE a.branch_id = ? AND a.date > ? AND a.date <= ? AND a.deleted_at IS NULL '
      'ORDER BY a.date, a.starts';

  /// One period's bookings of one doctor on one day. A period belongs to its doctor, so a booking a
  /// substitute covers stays in it (specs/011 R5).
  static const String periodAppts =
      '$_select WHERE COALESCE(a.covered_for_doctor_id, a.doctor_id) = ? AND a.branch_id = ? AND a.date = ? AND a.period_id = ? '
      'AND a.deleted_at IS NULL ORDER BY a.booking_no, a.starts';

  /// One doctor's bookings in a branch on one day, with or without a period (the load of every
  /// period), covered ones included.
  static const String doctorBranchDay =
      '$_select WHERE COALESCE(a.covered_for_doctor_id, a.doctor_id) = ? AND a.branch_id = ? AND a.date = ? AND a.deleted_at IS NULL '
      'ORDER BY a.booking_no, a.starts';

  static const String schedules =
      'SELECT id, doctor_id, kind, valid_from, valid_to, label FROM ${Tables.doctorSchedules} '
      'WHERE doctor_id = ? AND deleted_at IS NULL';

  /// A doctor's name and title, for the words of a refusal (`[doctorId]`).
  static const String doctorName = 'SELECT name, title FROM ${Tables.doctors} WHERE id = ?';

  static const String periods =
      'SELECT id, schedule_id, doctor_id, branch_id, weekday, starts, ends, room, label, policy '
      'FROM ${Tables.doctorPeriods} WHERE doctor_id = ? AND deleted_at IS NULL';

  /// The patient's last recorded visit with a doctor that was not itself a follow-up, with the doctor's
  /// follow-up grant (specs/visit-flow §3). Root-aware (review A item 15): a merged twin's visits
  /// count, so a follow-up is not charged as a new visit after a merge. The same for the three below.
  static const String lastVisit =
      'SELECT v.id AS id, v.visited_at AS at, v.follow_up_until AS until, v.follow_up_fee AS fee '
      'FROM ${Tables.visits} v LEFT JOIN ${Tables.appointments} a ON a.id = v.appointment_id '
      "WHERE v.contact_id IN (${ContactRoot.ids}) AND v.doctor_id = ? AND v.deleted_at IS NULL AND (a.id IS NULL OR (a.kind <> 'follow_up' AND a.follow_up_of IS NULL)) "
      'ORDER BY v.visited_at DESC LIMIT 1';

  /// The last finished appointment that was not a follow-up (when no visit was recorded).
  static const String lastDone =
      'SELECT MAX(date) AS d FROM ${Tables.appointments} '
      "WHERE contact_id IN (${ContactRoot.ids}) AND doctor_id = ? AND status = 'done' AND kind <> 'follow_up' AND follow_up_of IS NULL AND deleted_at IS NULL";

  /// The grant of the visit a follow-up comes from (the doctor's "follow-up until … free or paid").
  static const String grantOf =
      'SELECT visited_at AS at, follow_up_fee AS fee FROM ${Tables.visits} WHERE id = ?';

  /// Other follow-ups of the same patient and doctor from a day up to the day of this one (not this one).
  static const String followUpsBefore =
      'SELECT COUNT(*) AS n FROM ${Tables.appointments} '
      "WHERE contact_id IN (${ContactRoot.ids}) AND doctor_id = ? AND (kind = 'follow_up' OR follow_up_of IS NOT NULL) "
      'AND status NOT IN (${ApptStates.notLive}) '
      'AND deleted_at IS NULL AND date >= ? AND date <= ? AND id <> ?';

  /// Follow-ups booked with the doctor since a day (they use up the free follow-ups of that visit).
  static const String followUpsSince =
      'SELECT COUNT(*) AS n FROM ${Tables.appointments} '
      "WHERE contact_id IN (${ContactRoot.ids}) AND doctor_id = ? AND (kind = 'follow_up' OR follow_up_of IS NOT NULL) "
      'AND status NOT IN (${ApptStates.notLive}) '
      'AND deleted_at IS NULL AND date >= ?';

  /// The follow-up levels for a doctor: the doctor's own rule, the specialty's and the clinic's.
  static const String followUpLevels =
      'SELECT d.follow_up AS doctor, dep.follow_up AS specialty, '
      '(SELECT settings FROM ${Tables.organizations} LIMIT 1) AS clinic '
      'FROM ${Tables.doctors} d '
      'LEFT JOIN ${Tables.departments} dep ON dep.id = d.department_id WHERE d.id = ?';
}
