import 'package:synapse/features/conflicts/data/local_conflicts_datasource.dart';
import 'package:synapse/features/conflicts/domain/booking_conflict.dart';
import 'package:synapse/features/conflicts/domain/conflicts_repository.dart';

class ConflictsRepositoryImpl implements ConflictsRepository {
  const ConflictsRepositoryImpl(this.local);

  final LocalConflictsDatasource local;

  @override
  Stream<List<BookingConflict>> watchOpen(String branchId) => local.watchOpen(branchId);

  @override
  Stream<List<BookingConflict>> watchForAppointment(String appointmentId) =>
      local.watchForAppointment(appointmentId);

  @override
  Future<List<ConflictBooking>> bookings(List<String> appointmentIds) =>
      local.bookings(appointmentIds);

  @override
  Future<int> nextNumber(String doctorId, String branchId, String date, String periodId) =>
      local.nextNumber(doctorId, branchId, date, periodId);

  @override
  Future<int> giveNextNumber(String appointmentId) => local.giveNextNumber(appointmentId);

  @override
  Future<int?> moveToPeriod(String appointmentId, String periodId) =>
      local.moveToPeriod(appointmentId, periodId);

  @override
  Future<void> keepBoth(
    String appointmentId, {
    required String reasonCode,
    String? reasonText,
    String? approvalId,
  }) => local.keepBoth(
    appointmentId,
    reasonCode: reasonCode,
    reasonText: reasonText,
    approvalId: approvalId,
  );

  @override
  Future<List<PeriodTarget>> otherPeriods(
    String doctorId,
    String branchId,
    String date,
    String exceptPeriodId,
  ) => local.otherPeriods(doctorId, branchId, date, exceptPeriodId);
}
