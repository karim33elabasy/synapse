import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/domain/entities/growth_settings.dart';

/// The Growth section's data (specs/019). Recent periods are worked out on this PC from synced rows; older ranges
/// come from the server's prepared months or, online, from `growth_earned` / `growth_report` (research R6).
abstract class GrowthRepo {
  /// The clinic's Growth settings; again whenever they change.
  Stream<Either<Failure, GrowthSettings>> watchSettings();

  /// The server's "Synapse earned you" for a period (online; reports.money_ads), as its JSON answer.
  Future<Either<Failure, Map<String, dynamic>>> earnedOnline(
    GrowthPeriod period, {
    String? branchId,
    bool withPeople = false,
  });

  /// The server's Growth report sections (`dashboard`, `funnel`, `flows`, `messages`) for a period (online).
  Future<Either<Failure, Map<String, dynamic>>> reportOnline(
    GrowthPeriod period, {
    required List<String> sections,
    String? branchId,
  });
}
