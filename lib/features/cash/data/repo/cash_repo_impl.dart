import 'package:dartz/dartz.dart';
import 'package:synapse/core/documents/logo_cache.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/cash/data/datasources/local_cash_datasource.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/domain/params/cash_params.dart';
import 'package:synapse/features/cash/domain/repo/cash_repo.dart';

class CashRepoImpl with RepoExecutor implements CashRepo {
  const CashRepoImpl({required this.datasource, this.logo});

  final LocalCashDatasource datasource;

  /// The clinic logo cached on this PC; closing reports print it. Null in tests.
  final LogoCache? logo;

  @override
  Stream<Either<Failure, CashDayView?>> watchOpenDay() => executeStream(datasource.watchOpenDay);

  @override
  Stream<Either<Failure, List<CashDayView>>> watchDays({required bool allPcs}) =>
      executeStream(() => datasource.watchDays(allPcs: allPcs));

  @override
  Stream<Either<Failure, List<CashDayView>>> watchOpenDays() =>
      executeStream(datasource.watchOpenDays);

  @override
  Future<Either<Failure, CashDayView?>> loadDay(String dayId) =>
      execute(() => datasource.loadView(dayId));

  @override
  Future<Either<Failure, ClosingReport>> closingReport(String dayId) =>
      execute(() async => (await datasource.closingReport(dayId)).withLogo(await logo?.bytes()));

  @override
  Stream<Either<Failure, List<CashAccount>>> watchAccounts() =>
      executeStream(datasource.watchAccounts);

  @override
  Stream<Either<Failure, CashSettings>> watchSettings() => executeStream(datasource.watchSettings);

  @override
  Future<Either<Failure, CashSettings>> settings() => execute(datasource.settings);

  @override
  Future<Either<Failure, int?>> previousClosing() => execute(datasource.previousClosing);

  @override
  Future<Either<Failure, String>> openDay(OpenDayParams params) =>
      execute(() => datasource.openDay(params));

  @override
  Future<Either<Failure, String>> closeDay(CloseDayParams params) =>
      execute(() => datasource.closeDay(params));

  @override
  Future<Either<Failure, String>> transfer(TransferParams params) =>
      execute(() => datasource.transfer(params));

  @override
  Future<Either<Failure, String>> reverseTransfer(ReverseTransferParams params) =>
      execute(() => datasource.reverseTransfer(params));

  @override
  Future<Either<Failure, String>> saveAccount(SaveAccountParams params) =>
      execute(() => datasource.saveAccount(params));
}
