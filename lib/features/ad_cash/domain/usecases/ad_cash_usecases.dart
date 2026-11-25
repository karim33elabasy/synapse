import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_connection.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_filter.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_row.dart';
import 'package:synapse/features/ad_cash/domain/repo/ad_cash_repo.dart';

/// The owner's report of a period (reports.money_ads; the route checks the permission, the PC only holds the
/// spend rows when the role has it).
class WatchAdReportUsecase extends StreamUsecase<AdReport, AdReportFilter> {
  const WatchAdReportUsecase({required this.repo});

  final AdCashRepo repo;

  @override
  Stream<Either<Failure, AdReport>> call({required AdReportFilter params}) =>
      repo.watchReport(params);
}

class WatchAdConnectionUsecase extends StreamUsecase<AdConnection, NoParams> {
  const WatchAdConnectionUsecase({required this.repo});

  final AdCashRepo repo;

  @override
  Stream<Either<Failure, AdConnection>> call({required NoParams params}) => repo.watchConnection();
}
