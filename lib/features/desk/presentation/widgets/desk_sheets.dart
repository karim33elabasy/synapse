import 'package:flutter/widgets.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/booking/presentation/booking_factory.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/presentation/patients_factory.dart';
import 'package:synapse/features/patients/presentation/widgets/edit_patient_sheet.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/presentation/queue_factory.dart';
import 'package:synapse/features/queue/presentation/walk_in_sheet.dart';

/// F2: a walk-in. Reuses the queue's walk-in sheet (patient, doctor, visit kind).
Future<TicketEntity?> showDeskWalkIn(BuildContext context, {String? doctorId}) async {
  final QueueFactory? f = readOptional<QueueFactory>(context);
  if (f == null || !f.canManage) {
    return null;
  }
  return showWalkInSheet(
    context,
    createCubit: f.createWalkInCubit,
    doctorId: doctorId,
    onNewPatient: newPatientCallback(context),
  );
}

/// F3: a phone booking. The Book sheet takes name + phone (quick register creates a contact that
/// needs completion), the doctor and the day, and shows the doctor's policy view.
Future<void> showPhoneBooking(BuildContext context, {String? doctorId}) =>
    openBookSheet(context, doctorId: doctorId);

/// Opens first when [Arrived] is pressed on a contact that still needs completion.
/// Saving the details clears the flag (the update path does it). Returns true when saved.
Future<bool> showCompleteOnArrival(
  BuildContext context, {
  required PatientEntity patient,
  required ClockService clock,
}) async {
  final PatientsFactory? factory = readOptional<PatientsFactory>(context);
  if (factory == null) {
    return false;
  }
  final EditSheetResult? r = await showEditPatientSheet(
    context,
    factory: factory,
    clock: clock,
    patient: patient,
  );
  return r != null;
}
