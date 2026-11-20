import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/reports/domain/report_source.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/domain/specs/daily_summary.dart';

/// A branch's day with every drawer closed (the owner's notice, research R9).
class DayClosed extends Equatable {
  const DayClosed({required this.branchId, required this.day, required this.branch});

  final String branchId;

  /// `yyyy-MM-dd`.
  final String day;
  final ReportLabel branch;

  String get key => '$branchId@$day';

  @override
  List<Object?> get props => <Object?>[branchId, day, branch];
}

/// Reports read the PC's synced data (specs/015 R8). Live: a change to the rows a report reads
/// works it out again.
abstract class ReportsRepo {
  /// [spec]'s table for [filter], live.
  Stream<Either<Failure, ReportTable>> watchTable(ReportSpec<Object?> spec, ReportFilter filter);

  /// The day's summary (with last week's same day), live.
  Stream<Either<Failure, DailySummaryData>> watchSummary(ReportFilter filter);

  Future<Either<Failure, ReportOptions>> options();

  /// Branch days from [sinceDay] on whose drawers are all closed, live.
  Stream<Either<Failure, List<DayClosed>>> watchDaysClosed(String sinceDay);

  /// The notices already shown on this PC (branch@day keys).
  Future<Either<Failure, Set<String>>> seenNotices();

  Future<Either<Failure, Unit>> markNoticesSeen(Set<String> keys);
}

class ReportParams extends Equatable {
  const ReportParams(this.spec, this.filter);

  final ReportSpec<Object?> spec;
  final ReportFilter filter;

  @override
  List<Object?> get props => <Object?>[spec.id, filter];
}

class WatchReportUsecase extends StreamUsecase<ReportTable, ReportParams> {
  const WatchReportUsecase({required this.repo});

  final ReportsRepo repo;

  @override
  Stream<Either<Failure, ReportTable>> call({required ReportParams params}) =>
      repo.watchTable(params.spec, params.filter);
}

class WatchDailySummaryUsecase extends StreamUsecase<DailySummaryData, ReportFilter> {
  const WatchDailySummaryUsecase({required this.repo});

  final ReportsRepo repo;

  @override
  Stream<Either<Failure, DailySummaryData>> call({required ReportFilter params}) =>
      repo.watchSummary(params);
}

class LoadReportOptionsUsecase extends MainUsecase<ReportOptions, NoParams> {
  const LoadReportOptionsUsecase({required this.repo});

  final ReportsRepo repo;

  @override
  Future<Either<Failure, ReportOptions>> call({required NoParams params}) => repo.options();
}

class WatchDaysClosedUsecase extends StreamUsecase<List<DayClosed>, String> {
  const WatchDaysClosedUsecase({required this.repo});

  final ReportsRepo repo;

  @override
  Stream<Either<Failure, List<DayClosed>>> call({required String params}) =>
      repo.watchDaysClosed(params);
}

class SeenNoticesUsecase extends MainUsecase<Set<String>, NoParams> {
  const SeenNoticesUsecase({required this.repo});

  final ReportsRepo repo;

  @override
  Future<Either<Failure, Set<String>>> call({required NoParams params}) => repo.seenNotices();
}

class MarkNoticesSeenUsecase extends MainUsecase<Unit, Set<String>> {
  const MarkNoticesSeenUsecase({required this.repo});

  final ReportsRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required Set<String> params}) => repo.markNoticesSeen(params);
}
