import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/ad_cash/data/local_ad_cash_datasource.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_connection.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_filter.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_row.dart';
import 'package:synapse/features/ad_cash/domain/repo/ad_cash_repo.dart';

class AdCashRepoImpl with RepoExecutor implements AdCashRepo {
  const AdCashRepoImpl({required this.local});

  final LocalAdCashDatasource local;

  @override
  Stream<Either<Failure, AdReport>> watchReport(AdReportFilter filter) =>
      executeStream(() => local.watchReport(filter));

  @override
  Stream<Either<Failure, AdConnection>> watchConnection() => executeStream(local.watchConnection);
}
