import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/desk/domain/do_now.dart';

/// `work_mode` of a doctor who enters the diagnosis and the services himself.
const String kWorkModeDoctorRecords = 'doctor_records';

/// What reception does with a "To pay" row.
enum ToPayStep {
  /// Reception enters the services and takes the money (one sheet).
  checkout,

  /// The doctor enters the services; reception waits.
  waitingDoctor,

  /// The services are in: reception takes the money.
  collect,
}

class ToPayRow {
  const ToPayRow({
    required this.visitId,
    required this.patientName,
    required this.balance,
    this.endedAt,
    this.contactId = '',
    this.doctorId = '',
    this.appointmentId,
    this.step = ToPayStep.collect,
    this.key = '',
  });

  final String visitId;
  final String patientName;

  /// What is owed now; 0 while nothing is billed yet.
  final num balance;
  final DateTime? endedAt;
  final String contactId;
  final String doctorId;
  final String? appointmentId;
  final ToPayStep step;

  /// Stable id of the row (the visit, or the appointment while nothing is recorded).
  final String key;
}

ToPayStep toPayStep(UnpaidVisit v, String workMode) {
  if (v.recorded) {
    // Billed: take the money. Services without an invoice: the checkout sheet bills them.
    return v.hasInvoice ? ToPayStep.collect : ToPayStep.checkout;
  }
  return workMode == kWorkModeDoctorRecords ? ToPayStep.waitingDoctor : ToPayStep.checkout;
}

/// Patients who left the room and still have to be settled (data-model "To pay").
/// [workModeOf] gives a doctor's `work_mode`; without it reception records everything.
List<ToPayRow> toPay(DeskSnapshot s, {String Function(String doctorId)? workModeOf}) => <ToPayRow>[
  for (final UnpaidVisit v in toPayVisits(s))
    ToPayRow(
      visitId: v.visitId,
      patientName: v.patientName,
      balance: v.hasInvoice ? v.balance : v.total,
      endedAt: v.endedAt,
      contactId: v.contactId,
      doctorId: v.doctorId,
      appointmentId: v.appointmentId,
      step: toPayStep(v, workModeOf?.call(v.doctorId) ?? 'reception_all'),
      key: v.key,
    ),
];
