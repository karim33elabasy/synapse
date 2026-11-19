import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/call_items/data/local_call_items_datasource.dart';
import 'package:synapse/features/call_items/domain/call_grouping.dart';
import 'package:synapse/features/call_items/domain/call_item.dart';
import 'package:synapse/features/call_items/domain/call_items_repo.dart';

class CallItemsRepoImpl with RepoExecutor implements CallItemsRepo {
  const CallItemsRepoImpl({required this.datasource});

  final LocalCallItemsDatasource datasource;

  @override
  Stream<Either<Failure, List<CallItem>>> watchBranch(String branchId, String fromDate) =>
      executeStream<List<CallItem>>(() => datasource.watchBranch(branchId, fromDate));

  @override
  Stream<Either<Failure, List<CallItem>>> watchDoctorDay(
    String branchId,
    String doctorId,
    String date,
  ) => executeStream<List<CallItem>>(() => datasource.watchDoctorDay(branchId, doctorId, date));

  @override
  Future<Either<Failure, Unit>> open(List<CallItemDraft> drafts) => execute<Unit>(() async {
    await datasource.open(drafts);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> record(CallItem item, CallTryOutcome outcome, {String? note}) =>
      execute<Unit>(() async {
        await datasource.record(item, outcome, note: note);
        return unit;
      });

  @override
  Stream<Either<Failure, List<CallItem>>> watchAbsence(String absenceId) =>
      executeStream<List<CallItem>>(() => datasource.watchAbsence(absenceId));

  @override
  Future<Either<Failure, Unit>> markGroup(CallGroup group, CallMark mark, {String? note}) =>
      execute<Unit>(() async {
        await datasource.markGroup(group, mark, note: note);
        return unit;
      });
}
