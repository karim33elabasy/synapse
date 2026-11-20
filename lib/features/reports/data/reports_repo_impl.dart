import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/reports/data/local_reports_datasource.dart';
import 'package:synapse/features/reports/domain/report_source.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/domain/reports_repo.dart';
import 'package:synapse/features/reports/domain/specs/daily_summary.dart';

class ReportsRepoImpl with RepoExecutor implements ReportsRepo {
  const ReportsRepoImpl({required this.local});

  final LocalReportsDatasource local;

  /// Runs [work] now and again after each change; changes that arrive while it runs are folded
  /// into one more run, so a busy clinic never queues up reports.
  Stream<T> _rerun<T>(Future<T> Function() work) {
    late StreamController<T> out;
    StreamSubscription<void>? sub;
    bool running = false;
    bool again = false;
    Future<void> run() async {
      if (running) {
        again = true;
        return;
      }
      running = true;
      do {
        again = false;
        try {
          final T v = await work();
          if (!out.isClosed) {
            out.add(v);
          }
        } catch (e, trace) {
          if (!out.isClosed) {
            out.addError(e, trace);
          }
        }
      } while (again && !out.isClosed);
      running = false;
    }

    out = StreamController<T>(
      onListen: () {
        sub = local.changes().listen((_) => run(), onError: out.addError);
      },
      onCancel: () => sub?.cancel(),
    );
    return out.stream;
  }

  @override
  Stream<Either<Failure, ReportTable>> watchTable(ReportSpec<Object?> spec, ReportFilter filter) =>
      executeStream(() => _rerun(() => spec.run(local, filter)));

  @override
  Stream<Either<Failure, DailySummaryData>> watchSummary(ReportFilter filter) =>
      executeStream(() => _rerun(() => const DailySummarySpec().query(local, filter)));

  @override
  Future<Either<Failure, ReportOptions>> options() => execute(local.options);

  @override
  Stream<Either<Failure, List<DayClosed>>> watchDaysClosed(String sinceDay) =>
      executeStream(() => local.watchDaysClosed(sinceDay));

  @override
  Future<Either<Failure, Set<String>>> seenNotices() => execute(local.seenNotices);

  @override
  Future<Either<Failure, Unit>> markNoticesSeen(Set<String> keys) => execute(() async {
    await local.markNoticesSeen(keys);
    return unit;
  });
}
