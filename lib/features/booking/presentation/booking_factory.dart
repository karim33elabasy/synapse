import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/approvals/presentation/ask_approval.dart';
import 'package:synapse/core/utils/patient_query.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/presentation/book_sheet.dart';
import 'package:synapse/features/booking/presentation/manager/book_cubit.dart';
import 'package:synapse/features/booking/presentation/manager/past_visit_cubit.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/presentation/patients_factory.dart';
import 'package:synapse/features/patients/presentation/widgets/register_patient_sheet.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/presentation/queue_factory.dart';
import 'package:synapse/features/queue/presentation/walk_in_sheet.dart';

/// What the booking screens need from the route: provided by the shell.
class BookingFactory {
  const BookingFactory({
    required this.createBookCubit,
    this.createPatientAppointmentsCubit,
    this.canBook = true,
    this.approvals,
    this.createPastVisitCubit,
    this.createAppointmentStoryCubit,
    this.canSeeMoney = false,
  });

  /// The appointment details sheet (review A item 22); null: rows are not tappable.
  final AppointmentStoryCubit Function()? createAppointmentStoryCubit;

  /// The member may see money (billing.collect or reports.view): the sheet's money block.
  final bool canSeeMoney;

  /// «تسجيل زيارة فاتت» (`visits.record_past`); null hides it.
  final PastVisitCubit Function()? createPastVisitCubit;

  final BookCubit Function() createBookCubit;
  final PatientAppointmentsCubit Function()? createPatientAppointmentsCubit;

  /// The member may book (`appointments.manage`).
  final bool canBook;

  /// Asks a manager to approve an extra booking; null when the route has no approvals.
  final ApprovalAsker? approvals;
}

/// Opens the Book sheet with the factories the shell provides. Does nothing without them.
Future<void> openBookSheet(
  BuildContext context, {
  PatientSummaryEntity? patient,
  String? doctorId,
  DateTime? day,
  AppointmentKind? kind,
  AppointmentSource source = AppointmentSource.phone,
  ValueChanged<String>? onBooked,
}) async {
  final BookingFactory? f = _read<BookingFactory>(context);
  if (f == null || !f.canBook) {
    return;
  }
  await showBookSheet(
    context,
    createCubit: f.createBookCubit,
    approvals: f.approvals,
    patient: patient,
    onNewPatient: newPatientCallback(
      context,
      source: switch (source) {
        AppointmentSource.phone => 'call',
        AppointmentSource.whatsapp => 'whatsapp',
        _ => 'walk_in',
      },
    ),
    doctorId: doctorId,
    day: day,
    kind: kind,
    onWalkIn: walkInOpener(context),
    source: source,
    onBooked: onBooked,
  );
}

/// Opens today's walk-in sheet for a doctor (a walk-in-only doctor takes no booking ahead), or null
/// when the route cannot add walk-ins. Uses [context], which outlives the Book sheet.
WalkInOpener? walkInOpener(BuildContext context) {
  final QueueFactory? q = _read<QueueFactory>(context);
  if (q == null || !q.canManage) {
    return null;
  }
  return ({required String doctorId, PatientSummaryEntity? patient}) async {
    if (!context.mounted) {
      return;
    }
    final TicketEntity? t = await showWalkInSheet(
      context,
      createCubit: q.createWalkInCubit,
      doctorId: doctorId,
      patient: patient,
      onNewPatient: newPatientCallback(context),
    );
    if (t != null && context.mounted) {
      AppToast.show(context, message: t.ticketNo, tone: AppTone.success);
    }
  };
}

/// Opens the quick register and returns the new patient, or null when the route has no
/// patients factory. The picker's search [query] prefills the name, or the phone when it is digits.
Future<PatientSummaryEntity?> Function(BuildContext context, {String? query})? newPatientCallback(
  BuildContext context, {
  String source = 'walk_in',
}) {
  final PatientsFactory? patients = _read<PatientsFactory>(context);
  if (patients == null) {
    return null;
  }
  return (BuildContext c, {String? query}) async {
    final PatientQuery q = PatientQuery.of(query ?? '');
    final RegisterSheetResult? r = await showRegisterPatientSheet(
      c,
      factory: patients,
      initialName: q.name,
      initialPhone: q.phone,
      source: source,
    );
    final PatientEntity? p = r?.patient;
    return p == null
        ? null
        : PatientSummaryEntity(
            id: p.id,
            code: p.code,
            fullName: p.fullName,
            phone: p.phone,
            updatedAt: p.updatedAt,
            birthDate: p.birthDate,
          );
  };
}

/// Reads [T] from the route, or null when the route does not provide it (tests of one screen).
T? readOptional<T>(BuildContext context) => _read<T>(context);

T? _read<T>(BuildContext context) {
  try {
    return RepositoryProvider.of<T>(context);
  } on ProviderNotFoundException {
    return null;
  } on FlutterError {
    // flutter_bloc reports a missing provider as a FlutterError.
    return null;
  }
}
