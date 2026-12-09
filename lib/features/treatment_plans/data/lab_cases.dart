import 'package:equatable/equatable.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';

/// A plan step that is at the lab, or back and waiting for its try-in (specs/031 F-08).
class LabCase extends Equatable {
  const LabCase({
    required this.stepId,
    required this.contactId,
    required this.patientName,
    required this.name,
    this.site,
    this.labName,
    this.sentOn,
    this.dueOn,
    this.receivedOn,
    this.tryInOn,
  });

  final String stepId;
  final String contactId;
  final String patientName;
  final String name;
  final String? site;
  final String? labName;
  final DateTime? sentOn;
  final DateTime? dueOn;
  final DateTime? receivedOn;
  final DateTime? tryInOn;

  /// Not back and its due day has passed.
  bool lateOn(DateTime today) =>
      receivedOn == null &&
      dueOn != null &&
      dueOn!.isBefore(DateTime.utc(today.year, today.month, today.day));

  @override
  List<Object?> get props => <Object?>[
    stepId,
    contactId,
    patientName,
    name,
    site,
    labName,
    sentOn,
    dueOn,
    receivedOn,
    tryInOn,
  ];
}

/// The lab cases on this PC: sent and not back, or back with a try-in still to come; the latest due first.
abstract class LabCases {
  static String sql({required bool byDoctor}) =>
      "SELECT i.id, p.contact_id, c.full_name, COALESCE(ci.name, i.label, '') AS name, i.site, i.lab_name, "
      'i.lab_sent_on, i.lab_due_on, i.lab_received_on, i.lab_try_in_on '
      'FROM ${Tables.treatmentPlanItems} i JOIN ${Tables.treatmentPlans} p ON p.id = i.plan_id '
      'JOIN ${Tables.contacts} c ON c.id = p.contact_id '
      'LEFT JOIN ${Tables.catalogItems} ci ON ci.id = i.item_id '
      "WHERE i.deleted_at IS NULL AND p.deleted_at IS NULL AND i.status = 'planned' "
      "AND p.status IN ('proposed', 'accepted') AND i.lab_sent_on IS NOT NULL "
      'AND (i.lab_received_on IS NULL OR (i.lab_try_in_on IS NOT NULL AND i.lab_try_in_on >= ?)) '
      "${byDoctor ? 'AND p.doctor_id = ? ' : ''}"
      "ORDER BY COALESCE(i.lab_due_on, i.lab_try_in_on, '9999-12-31'), c.full_name LIMIT 50";

  static DateTime? _d(Object? v) => v is String ? DateTime.tryParse(v) : null;

  static LabCase of(DbRow r) => LabCase(
    stepId: r['id']! as String,
    contactId: r['contact_id']! as String,
    patientName: r['full_name'] as String? ?? '',
    name: r['name'] as String? ?? '',
    site: r['site'] as String?,
    labName: r['lab_name'] as String?,
    sentOn: _d(r['lab_sent_on']),
    dueOn: _d(r['lab_due_on']),
    receivedOn: _d(r['lab_received_on']),
    tryInOn: _d(r['lab_try_in_on']),
  );

  /// [today] is the clinic day `YYYY-MM-DD`; [doctorId] limits to that doctor's plans.
  static Stream<List<LabCase>> watch(AppDatabase db, {required String today, String? doctorId}) =>
      db
          .watch(sql(byDoctor: doctorId != null), parameters: <Object?>[today, ?doctorId])
          .map((List<DbRow> rows) => rows.map(of).toList(growable: false));
}
