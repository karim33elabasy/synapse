import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';

/// Why a service is left out of a bulk change.
enum BulkSkip {
  none,

  /// It has no price yet: there is nothing to raise or lower.
  unpriced,

  /// Lowering it would make the price zero or less.
  zero,

  /// It already costs the new price: nothing to write.
  same,
}

/// One service in a bulk change: what it costs now and what it would cost.
class BulkRow {
  const BulkRow({
    required this.service,
    required this.oldPrice,
    required this.newPrice,
    required this.skip,
  });

  final ServiceEntity service;
  final Money? oldPrice;

  /// Null when the row is skipped.
  final Money? newPrice;
  final BulkSkip skip;

  bool get applies => skip == BulkSkip.none && newPrice != null;
}

/// The preview of a percentage change across services (specs/003 T066). Percent may be from -90
/// to +300 and cannot be zero.
abstract class BulkChangePlan {
  static const double minPercent = -90;
  static const double maxPercent = 300;

  static Either<ValidationFailure, List<BulkRow>> build({
    required List<ServiceEntity> services,
    required double percent,
    required RoundingStep step,
  }) {
    if (percent == 0 || percent < minPercent || percent > maxPercent) {
      return const Left<ValidationFailure, List<BulkRow>>(
        ValidationFailure(field: 'percent', messageKey: 'catalog.validation.bulk_percent'),
      );
    }
    return Right<ValidationFailure, List<BulkRow>>(<BulkRow>[
      for (final ServiceEntity s in services) _row(s, percent, step),
    ]);
  }

  /// "Set all to…": every service gets [price] rounded by [step], unpriced ones included. A price
  /// already equal to the new one is listed but not changed. [price] must be above zero.
  static Either<ValidationFailure, List<BulkRow>> setAll({
    required List<ServiceEntity> services,
    required Money price,
    required RoundingStep step,
  }) {
    final Money rounded = price.percent(0, step);
    if (price.minor <= 0 || rounded.minor <= 0) {
      return const Left<ValidationFailure, List<BulkRow>>(
        ValidationFailure(field: 'price', messageKey: 'catalog.validation.price_positive'),
      );
    }
    return Right<ValidationFailure, List<BulkRow>>(<BulkRow>[
      for (final ServiceEntity s in services)
        BulkRow(
          service: s,
          oldPrice: s.clinicPrice,
          newPrice: rounded,
          skip: s.clinicPrice?.minor == rounded.minor ? BulkSkip.same : BulkSkip.none,
        ),
    ]);
  }

  static BulkRow _row(ServiceEntity s, double percent, RoundingStep step) {
    final Money? old = s.clinicPrice;
    if (old == null) {
      return BulkRow(service: s, oldPrice: null, newPrice: null, skip: BulkSkip.unpriced);
    }
    final Money next = old.percent(percent, step);
    if (next.minor <= 0) {
      return BulkRow(service: s, oldPrice: old, newPrice: null, skip: BulkSkip.zero);
    }
    return BulkRow(service: s, oldPrice: old, newPrice: next, skip: BulkSkip.none);
  }
}
