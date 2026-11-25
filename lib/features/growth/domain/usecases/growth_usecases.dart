import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/features/growth/domain/entities/earned_row.dart';
import 'package:synapse/features/growth/domain/entities/earned_summary.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/domain/entities/growth_settings.dart';
import 'package:synapse/features/growth/domain/repo/growth_repo.dart';

/// The clinic's Growth settings (every member).
class WatchGrowthSettingsUsecase {
  const WatchGrowthSettingsUsecase({required this.repo});

  final GrowthRepo repo;

  Stream<Either<Failure, GrowthSettings>> call() => repo.watchSettings();
}

bool _money(CurrentMember? m) => m?.can(Permission.reportsMoneyAds) ?? false;

/// "Synapse earned you" for a period and since the start (T016; reports.money_ads only: everyone else gets
/// "not allowed" and their PC holds none of the money rows' months anyway).
class WatchEarnedUsecase {
  const WatchEarnedUsecase({required this.repo, required this.member});

  final GrowthRepo repo;
  final CurrentMember? Function() member;

  Stream<Either<Failure, EarnedCard>> call(GrowthPeriod period, {String? branchId}) {
    if (!_money(member())) {
      return Stream<Either<Failure, EarnedCard>>.value(
        const Left<Failure, EarnedCard>(NotAllowedFailure()),
      );
    }
    if (!period.isValid) {
      return Stream<Either<Failure, EarnedCard>>.value(
        const Left<Failure, EarnedCard>(
          ValidationFailure(field: 'period', messageKey: GrowthStrings.periodTooLong),
        ),
      );
    }
    return repo.watchEarned(period, branchId: branchId);
  }
}

/// The people behind a period's figure, with their counted payments, refunds and "also" (FR-016).
class GetEarnedPeopleUsecase {
  const GetEarnedPeopleUsecase({required this.repo, required this.member});

  final GrowthRepo repo;
  final CurrentMember? Function() member;

  Future<Either<Failure, List<EarnedPerson>>> call(GrowthPeriod period, {String? branchId}) async {
    if (!_money(member())) {
      return const Left<Failure, List<EarnedPerson>>(NotAllowedFailure());
    }
    return repo.earnedPeople(period, branchId: branchId);
  }
}

/// The months since the start with the three parts (FR-016).
class GetEarnedMonthsUsecase {
  const GetEarnedMonthsUsecase({required this.repo, required this.member});

  final GrowthRepo repo;
  final CurrentMember? Function() member;

  Stream<Either<Failure, List<EarnedMonth>>> call() {
    if (!_money(member())) {
      return Stream<Either<Failure, List<EarnedMonth>>>.value(
        const Left<Failure, List<EarnedMonth>>(NotAllowedFailure()),
      );
    }
    return repo.watchEarnedMonths();
  }
}

/// "Synapse earned you" from the server for a range the PC does not hold (reports.money_ads only; checked here and
/// again by the server).
class LoadEarnedOnlineUsecase {
  const LoadEarnedOnlineUsecase({required this.repo, required this.member});

  final GrowthRepo repo;
  final CurrentMember? Function() member;

  Future<Either<Failure, Map<String, dynamic>>> call(
    GrowthPeriod period, {
    String? branchId,
    bool withPeople = false,
  }) async {
    if (!(member()?.can(Permission.reportsMoneyAds) ?? false)) {
      return const Left<Failure, Map<String, dynamic>>(NotAllowedFailure());
    }
    if (!period.isValid) {
      return const Left<Failure, Map<String, dynamic>>(
        ValidationFailure(field: 'period', messageKey: GrowthStrings.periodTooLong),
      );
    }
    return repo.earnedOnline(period, branchId: branchId, withPeople: withPeople);
  }
}

/// The Growth report sections from the server (reports.growth; money keys only reach reports.money_ads).
class LoadGrowthReportOnlineUsecase {
  const LoadGrowthReportOnlineUsecase({required this.repo, required this.member});

  final GrowthRepo repo;
  final CurrentMember? Function() member;

  Future<Either<Failure, Map<String, dynamic>>> call(
    GrowthPeriod period, {
    required List<String> sections,
    String? branchId,
  }) async {
    if (!(member()?.can(Permission.reportsGrowth) ?? false)) {
      return const Left<Failure, Map<String, dynamic>>(NotAllowedFailure());
    }
    if (!period.isValid) {
      return const Left<Failure, Map<String, dynamic>>(
        ValidationFailure(field: 'period', messageKey: GrowthStrings.periodTooLong),
      );
    }
    return repo.reportOnline(period, sections: sections, branchId: branchId);
  }
}
