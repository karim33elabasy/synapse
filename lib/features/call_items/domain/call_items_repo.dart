import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/call_items/domain/call_item.dart';

/// Patients to phone after a change, synced to every PC (local data only).
abstract class CallItemsRepo {
  /// The open call items of [branchId] whose day is [fromDate] (yyyy-MM-dd) or later, live.
  Stream<Either<Failure, List<CallItem>>> watchBranch(String branchId, String fromDate);

  /// Every call item of one doctor's day override (open or closed), live.
  Stream<Either<Failure, List<CallItem>>> watchDoctorDay(
    String branchId,
    String doctorId,
    String date,
  );

  /// Opens one call item per draft; an item already there for the same booking is opened again
  /// with the new change.
  Future<Either<Failure, Unit>> open(List<CallItemDraft> drafts);

  /// Keeps one phone call: who, when, what came of it.
  Future<Either<Failure, Unit>> record(CallItem item, CallTryOutcome outcome, {String? note});
}
