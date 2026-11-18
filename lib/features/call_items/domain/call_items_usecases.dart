import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/call_items/domain/call_item.dart';
import 'package:synapse/features/call_items/domain/call_items_repo.dart';

class WatchBranchCallItemsUsecase
    extends StreamUsecase<List<CallItem>, ({String branchId, String fromDate})> {
  const WatchBranchCallItemsUsecase({required this.repo});

  final CallItemsRepo repo;

  @override
  Stream<Either<Failure, List<CallItem>>> call({
    required ({String branchId, String fromDate}) params,
  }) => repo.watchBranch(params.branchId, params.fromDate);
}

/// The call items of one doctor's day override (the call list after Apply).
class WatchDoctorDayCallItemsUsecase
    extends StreamUsecase<List<CallItem>, ({String branchId, String doctorId, String date})> {
  const WatchDoctorDayCallItemsUsecase({required this.repo});

  final CallItemsRepo repo;

  @override
  Stream<Either<Failure, List<CallItem>>> call({
    required ({String branchId, String doctorId, String date}) params,
  }) => repo.watchDoctorDay(params.branchId, params.doctorId, params.date);
}

/// After Apply: one call item per patient touched (appointments.manage).
class OpenCallItemsUsecase
    extends MainUsecase<Unit, ({CurrentMember? member, List<CallItemDraft> drafts})> {
  const OpenCallItemsUsecase({required this.repo});

  final CallItemsRepo repo;

  @override
  Future<Either<Failure, Unit>> call({
    required ({CurrentMember? member, List<CallItemDraft> drafts}) params,
  }) async {
    final CurrentMember? m = params.member;
    if (m == null || !m.can(Permission.appointmentsManage)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    if (params.drafts.isEmpty) {
      return const Right<Failure, Unit>(unit);
    }
    return repo.open(params.drafts);
  }
}

class RecordCallTryParams {
  const RecordCallTryParams({required this.item, required this.outcome, this.note});

  final CallItem item;
  final CallTryOutcome outcome;
  final String? note;
}

/// "Told" or "No answer". Once any PC said Told (or the change was undone), nothing more is kept.
class RecordCallTryUsecase extends MainUsecase<Unit, RecordCallTryParams> {
  const RecordCallTryUsecase({required this.repo});

  final CallItemsRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required RecordCallTryParams params}) async {
    if ((params.note ?? '').length > 500) {
      return const Left<Failure, Unit>(
        ValidationFailure(field: 'note', messageKey: 'errors.invalid_value'),
      );
    }
    if (params.item.told || params.item.closed) {
      return const Right<Failure, Unit>(unit);
    }
    return repo.record(params.item, params.outcome, note: params.note);
  }
}
