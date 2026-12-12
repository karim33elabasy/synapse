import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/money_glance/data/local_money_glance_datasource.dart';
import 'package:synapse/features/money_glance/domain/money_glance.dart';
import 'package:synapse/features/money_glance/domain/money_glance_repo.dart';

class MoneyGlanceRepoImpl with RepoExecutor implements MoneyGlanceRepo {
  const MoneyGlanceRepoImpl({required this.local});

  final LocalMoneyGlanceDatasource local;

  /// Runs [work] now and after each change; changes during a run fold into one more run.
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
        sub = local.watchChanges().listen((_) => run(), onError: out.addError);
      },
      onCancel: () => sub?.cancel(),
    );
    return out.stream;
  }

  @override
  Stream<Either<Failure, MoneyGlance>> watchGlance(GlanceRange r) =>
      executeStream(() => _rerun(() => local.glance(r.fromDay, r.toDay, branchId: r.branchId)));

  @override
  Stream<Either<Failure, List<NotInvoicedVisit>>> watchNotInvoiced(GlanceRange r) => executeStream(
    () => _rerun(() => local.notInvoiced(r.fromDay, r.toDay, branchId: r.branchId)),
  );
}
