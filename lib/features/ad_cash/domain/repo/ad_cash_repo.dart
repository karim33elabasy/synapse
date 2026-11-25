import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_connection.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_filter.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_row.dart';

/// Reports › From ad to cash, worked out on this PC from synced data (offline, specs/018 FR-026).
abstract class AdCashRepo {
  /// The report of a period; again whenever its data changes.
  Stream<Either<Failure, AdReport>> watchReport(AdReportFilter filter);

  /// The ad connection (state, last spend update, currencies and zones); again whenever it changes.
  Stream<Either<Failure, AdConnection>> watchConnection();
}
