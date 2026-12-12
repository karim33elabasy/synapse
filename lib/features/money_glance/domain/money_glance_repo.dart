import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/money_glance/domain/money_glance.dart';

/// A period (both days included) and one branch or every branch.
class GlanceRange {
  const GlanceRange({required this.fromDay, required this.toDay, this.branchId});

  final String fromDay;
  final String toDay;
  final String? branchId;
}

abstract class MoneyGlanceRepo {
  /// The owner's money view, worked out again after every change.
  Stream<Either<Failure, MoneyGlance>> watchGlance(GlanceRange range);

  /// The visits of the period that were never invoiced, live.
  Stream<Either<Failure, List<NotInvoicedVisit>>> watchNotInvoiced(GlanceRange range);
}

class WatchMoneyGlanceUsecase extends StreamUsecase<MoneyGlance, GlanceRange> {
  const WatchMoneyGlanceUsecase({required this.repo});

  final MoneyGlanceRepo repo;

  @override
  Stream<Either<Failure, MoneyGlance>> call({required GlanceRange params}) =>
      repo.watchGlance(params);
}

class WatchNotInvoicedUsecase extends StreamUsecase<List<NotInvoicedVisit>, GlanceRange> {
  const WatchNotInvoicedUsecase({required this.repo});

  final MoneyGlanceRepo repo;

  @override
  Stream<Either<Failure, List<NotInvoicedVisit>>> call({required GlanceRange params}) =>
      repo.watchNotInvoiced(params);
}
