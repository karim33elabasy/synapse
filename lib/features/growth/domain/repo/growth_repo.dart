import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/growth/domain/entities/dashboard_tiles.dart';
import 'package:synapse/features/growth/domain/entities/earned_row.dart';
import 'package:synapse/features/growth/domain/entities/earned_summary.dart';
import 'package:synapse/features/growth/domain/entities/flow_report_row.dart';
import 'package:synapse/features/growth/domain/entities/funnel_result.dart';
import 'package:synapse/features/growth/domain/entities/growth_alert.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/domain/entities/growth_settings.dart';

/// The Growth section's data (specs/019). Recent periods are worked out on this PC from synced rows; older ranges
/// come from the server's prepared months or, online, from `growth_earned` / `growth_report` (research R6).
abstract class GrowthRepo {
  /// The clinic's Growth settings; again whenever they change.
  Stream<Either<Failure, GrowthSettings>> watchSettings();

  /// "Synapse earned you" for [period] and since the start (T016): this PC for recent periods, the server's months
  /// for older closed months, online otherwise (R6); again whenever its data changes.
  Stream<Either<Failure, EarnedCard>> watchEarned(GrowthPeriod period, {String? branchId});

  /// The people behind [period]'s figure with their counted payments, refunds and "also" (FR-016).
  Future<Either<Failure, List<EarnedPerson>>> earnedPeople(GrowthPeriod period, {String? branchId});

  /// The months since the start: the server's prepared months, then this PC's (FR-016).
  Stream<Either<Failure, List<EarnedMonth>>> watchEarnedMonths();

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

  /// The dashboard's tiles for [period] with the period before (T021, R11): this PC, the server for what it does
  /// not hold; spend and ROAS only when [money]. Again whenever its data changes.
  Stream<Either<Failure, DashboardTiles>> watchDashboard(
    GrowthPeriod period, {
    String? branchId,
    required bool money,
  });

  /// The funnel of [period]'s leads and the loss table (T026, R12), on this PC. Again whenever its data changes.
  Stream<Either<Failure, FunnelResult>> watchFunnel(
    GrowthPeriod period,
    FunnelFilter filter, {
    String? branchId,
  });

  /// The campaigns of 018's report for [period] (the funnel's campaign filter; reports.money_ads).
  Future<Either<Failure, List<({String id, String name})>>> campaigns(GrowthPeriod period);

  /// Codes and names of [ids] in the given order (the people behind a tile, FR-019).
  Future<Either<Failure, List<({String id, String? code, String name})>>> people(List<String> ids);

  /// The flows and messages page for [period] (T029, R14, R15): this PC within the 200 days it holds runs for, else
  /// the server (online); message cost and the brought-back amount only when [money]. Again whenever its data
  /// changes.
  Stream<Either<Failure, FlowsReport>> watchFlowsReport(
    GrowthPeriod period, {
    String? branchId,
    required bool money,
  });

  /// The alerts to show now (T034, R19): the server's open rows of the member's audiences ([money] for
  /// reports.money_ads, [growth] for reports.growth) not hidden, and the conditions this PC checks itself, marked
  /// "checked on this PC". Again whenever they change.
  Stream<Either<Failure, List<GrowthAlert>>> watchAlerts({
    required bool money,
    required bool growth,
  });

  /// Hides an alert for the clinic's hide_alert_days (7), or shows it again (undo); written offline.
  Future<Either<Failure, Unit>> hideAlert(String id, {required bool hide});
}
