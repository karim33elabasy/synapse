import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/domain/failures/cash_failures.dart';
import 'package:synapse/features/cash/domain/params/cash_params.dart';
import 'package:synapse/features/cash/domain/repo/cash_repo.dart';

Future<Either<Failure, T>> _needs<T>(
  CurrentMember? member,
  Permission permission,
  Future<Either<Failure, T>> Function() run,
) {
  if (member == null || !member.can(permission)) {
    return Future<Either<Failure, T>>.value(Left<Failure, T>(const CashNoPermissionFailure()));
  }
  return run();
}

class WatchOpenDayUsecase extends StreamUsecase<CashDayView?, NoParams> {
  const WatchOpenDayUsecase({required this.repo});
  final CashRepo repo;

  @override
  Stream<Either<Failure, CashDayView?>> call({required NoParams params}) => repo.watchOpenDay();
}

/// The recent cash days; `true` = every PC of the clinic (the owner), `false` = this PC's.
class WatchCashDaysUsecase extends StreamUsecase<List<CashDayView>, bool> {
  const WatchCashDaysUsecase({required this.repo});
  final CashRepo repo;

  @override
  Stream<Either<Failure, List<CashDayView>>> call({required bool params}) =>
      repo.watchDays(allPcs: params);
}

class LoadCashDayUsecase extends MainUsecase<CashDayView?, String> {
  const LoadCashDayUsecase({required this.repo});
  final CashRepo repo;

  @override
  Future<Either<Failure, CashDayView?>> call({required String params}) => repo.loadDay(params);
}

class BuildClosingReportUsecase extends MainUsecase<ClosingReport, String> {
  const BuildClosingReportUsecase({required this.repo});
  final CashRepo repo;

  @override
  Future<Either<Failure, ClosingReport>> call({required String params}) =>
      repo.closingReport(params);
}

class WatchCashAccountsUsecase extends StreamUsecase<List<CashAccount>, NoParams> {
  const WatchCashAccountsUsecase({required this.repo});
  final CashRepo repo;

  @override
  Stream<Either<Failure, List<CashAccount>>> call({required NoParams params}) =>
      repo.watchAccounts();
}

class WatchCashSettingsUsecase extends StreamUsecase<CashSettings, NoParams> {
  const WatchCashSettingsUsecase({required this.repo});
  final CashRepo repo;

  @override
  Stream<Either<Failure, CashSettings>> call({required NoParams params}) => repo.watchSettings();
}

class PreviousClosingUsecase extends MainUsecase<int?, NoParams> {
  const PreviousClosingUsecase({required this.repo});
  final CashRepo repo;

  @override
  Future<Either<Failure, int?>> call({required NoParams params}) => repo.previousClosing();
}

class OpenCashDayUsecase extends MainUsecase<String, CashActing<OpenDayParams>> {
  const OpenCashDayUsecase({required this.repo});
  final CashRepo repo;

  @override
  Future<Either<Failure, String>> call({required CashActing<OpenDayParams> params}) =>
      _needs(params.member, Permission.cashManage, () => repo.openDay(params.params));
}

class CloseCashDayUsecase extends MainUsecase<String, CashActing<CloseDayParams>> {
  const CloseCashDayUsecase({required this.repo});
  final CashRepo repo;

  @override
  Future<Either<Failure, String>> call({required CashActing<CloseDayParams> params}) =>
      _needs(params.member, Permission.cashManage, () => repo.closeDay(params.params));
}

/// The owner closes another PC's day.
class CloseOtherPcDayUsecase extends MainUsecase<String, CashActing<CloseDayParams>> {
  const CloseOtherPcDayUsecase({required this.repo});
  final CashRepo repo;

  @override
  Future<Either<Failure, String>> call({required CashActing<CloseDayParams> params}) =>
      _needs(params.member, Permission.cashOversee, () => repo.closeDay(params.params));
}

class TransferCashUsecase extends MainUsecase<String, CashActing<TransferParams>> {
  const TransferCashUsecase({required this.repo});
  final CashRepo repo;

  @override
  Future<Either<Failure, String>> call({required CashActing<TransferParams> params}) =>
      _needs(params.member, Permission.cashManage, () => repo.transfer(params.params));
}

class ReverseTransferUsecase extends MainUsecase<String, CashActing<ReverseTransferParams>> {
  const ReverseTransferUsecase({required this.repo});
  final CashRepo repo;

  @override
  Future<Either<Failure, String>> call({required CashActing<ReverseTransferParams> params}) =>
      _needs(params.member, Permission.cashOversee, () => repo.reverseTransfer(params.params));
}

class SaveCashAccountUsecase extends MainUsecase<String, CashActing<SaveAccountParams>> {
  const SaveCashAccountUsecase({required this.repo});
  final CashRepo repo;

  @override
  Future<Either<Failure, String>> call({required CashActing<SaveAccountParams> params}) =>
      _needs(params.member, Permission.settingsClinic, () => repo.saveAccount(params.params));
}

/// The owner's account totals for today (non-cash money by where it went). Online only.
class LoadAccountTotalsUsecase extends MainUsecase<List<AccountMoney>, CashActing<NoParams>> {
  const LoadAccountTotalsUsecase({required this.repo});
  final CashRepo repo;

  @override
  Future<Either<Failure, List<AccountMoney>>> call({required CashActing<NoParams> params}) =>
      _needs(params.member, Permission.cashOversee, repo.accountTotalsToday);
}
