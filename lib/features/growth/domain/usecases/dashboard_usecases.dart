import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/features/growth/domain/entities/dashboard_tiles.dart';
import 'package:synapse/features/growth/domain/entities/flow_report_row.dart';
import 'package:synapse/features/growth/domain/entities/funnel_result.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/domain/repo/growth_repo.dart';

bool _growth(CurrentMember? m) =>
    (m?.can(Permission.reportsGrowth) ?? false) || (m?.can(Permission.reportsMoneyAds) ?? false);
bool _money(CurrentMember? m) => m?.can(Permission.reportsMoneyAds) ?? false;

Stream<Either<Failure, T>> _fail<T>(Failure f) =>
    Stream<Either<Failure, T>>.value(Left<Failure, T>(f));

const ValidationFailure _tooLong = ValidationFailure(
  field: 'period',
  messageKey: GrowthStrings.periodTooLong,
);

/// The dashboard's tiles (T021; reports.growth). Spend and ROAS are worked out only for reports.money_ads
/// (FR-003): for everyone else they are never computed, not merely hidden.
class WatchDashboardUsecase {
  const WatchDashboardUsecase({required this.repo, required this.member});

  final GrowthRepo repo;
  final CurrentMember? Function() member;

  Stream<Either<Failure, DashboardTiles>> call(GrowthPeriod period, {String? branchId}) {
    final CurrentMember? m = member();
    if (!_growth(m)) {
      return _fail<DashboardTiles>(const NotAllowedFailure());
    }
    if (!period.isValid) {
      return _fail<DashboardTiles>(_tooLong);
    }
    return repo.watchDashboard(period, branchId: branchId, money: _money(m));
  }
}

/// The funnel and the loss table (T026; reports.growth). The campaign filter is reports.money_ads only (FR-022).
class WatchFunnelUsecase {
  const WatchFunnelUsecase({required this.repo, required this.member});

  final GrowthRepo repo;
  final CurrentMember? Function() member;

  Stream<Either<Failure, FunnelResult>> call(
    GrowthPeriod period,
    FunnelFilter filter, {
    String? branchId,
  }) {
    final CurrentMember? m = member();
    if (!_growth(m) || (filter.campaignId != null && !_money(m))) {
      return _fail<FunnelResult>(const NotAllowedFailure());
    }
    if (!period.isValid) {
      return _fail<FunnelResult>(_tooLong);
    }
    return repo.watchFunnel(period, filter, branchId: branchId);
  }
}

/// The campaigns of a period for the funnel's filter (reports.money_ads).
class GetGrowthCampaignsUsecase {
  const GetGrowthCampaignsUsecase({required this.repo, required this.member});

  final GrowthRepo repo;
  final CurrentMember? Function() member;

  Future<Either<Failure, List<({String id, String name})>>> call(GrowthPeriod period) async {
    if (!_money(member())) {
      return const Left<Failure, List<({String id, String name})>>(NotAllowedFailure());
    }
    return repo.campaigns(period);
  }
}

/// The codes and names behind a tile's list (reports.growth).
class GetGrowthPeopleUsecase {
  const GetGrowthPeopleUsecase({required this.repo, required this.member});

  final GrowthRepo repo;
  final CurrentMember? Function() member;

  Future<Either<Failure, List<({String id, String? code, String name})>>> call(
    List<String> ids,
  ) async {
    if (!_growth(member())) {
      return const Left<Failure, List<({String id, String? code, String name})>>(
        NotAllowedFailure(),
      );
    }
    return repo.people(ids);
  }
}

/// The flows and messages page (T029; reports.growth). Message cost and the brought-back amount are worked out only
/// for reports.money_ads (FR-025, FR-026).
class WatchFlowsReportUsecase {
  const WatchFlowsReportUsecase({required this.repo, required this.member});

  final GrowthRepo repo;
  final CurrentMember? Function() member;

  Stream<Either<Failure, FlowsReport>> call(GrowthPeriod period, {String? branchId}) {
    final CurrentMember? m = member();
    if (!_growth(m)) {
      return _fail<FlowsReport>(const NotAllowedFailure());
    }
    if (!period.isValid) {
      return _fail<FlowsReport>(_tooLong);
    }
    return repo.watchFlowsReport(period, branchId: branchId, money: _money(m));
  }
}
