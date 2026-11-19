import 'package:dartz/dartz.dart';
import 'package:synapse/core/documents/logo_cache.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/cash/data/datasources/account_money_remote.dart';
import 'package:synapse/features/cash/data/datasources/local_cash_datasource.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/domain/params/cash_params.dart';
import 'package:synapse/features/cash/domain/repo/cash_repo.dart';
import 'package:synapse/features/cash/domain/rules/cash_rules.dart';

class CashRepoImpl with RepoExecutor implements CashRepo {
  const CashRepoImpl({required this.datasource, this.logo, this.accountMoney});

  final LocalCashDatasource datasource;

  /// The server's account totals; null in tests (then "needs the internet").
  final AccountMoneyRemote? accountMoney;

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

  @override
  Future<Either<Failure, List<AccountMoney>>> accountTotalsToday() => execute(() async {
    final AccountMoneyRemote? remote = accountMoney;
    if (remote == null) {
      throw const NeedsInternetException();
    }
    final CashSettings s = await datasource.settings();
    final String day = WorkingDate.of(datasource.clock.now().toLocal(), s.dayChangeHour);
    final Map<String, int> totals = await remote.totalsOn(
      memberId: datasource.identity.memberId,
      orgId: datasource.identity.orgId,
      day: day,
    );
    final List<CashAccount> accounts = await datasource.watchAccounts().first;
    final List<AccountMoney> out = <AccountMoney>[
      for (final CashAccount a in accounts)
        if (totals.containsKey(a.id)) AccountMoney(account: a, totalMinor: totals[a.id]!),
    ]..sort((AccountMoney x, AccountMoney y) => y.totalMinor.compareTo(x.totalMinor));
    return out;
  });
}
