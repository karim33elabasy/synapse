import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_connection.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_filter.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_row.dart';
import 'package:synapse/features/ad_cash/domain/repo/ad_cash_repo.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/domain/entities/roas_card.dart';
import 'package:synapse/features/growth/domain/rules/roas_rules.dart';

/// The plain ROAS card of a period (specs/023 US4; reports.money_ads only, everyone else gets "not allowed"). Works
/// on this PC from 018's report; follows the connection (connected, disconnected) and the report's data.
class WatchRoasCardUsecase {
  const WatchRoasCardUsecase({required this.adCash, required this.member});

  final AdCashRepo adCash;
  final CurrentMember? Function() member;

  Stream<Either<Failure, RoasCard>> call(GrowthPeriod period) {
    if (!(member()?.can(Permission.reportsMoneyAds) ?? false)) {
      return Stream<Either<Failure, RoasCard>>.value(
        const Left<Failure, RoasCard>(NotAllowedFailure()),
      );
    }
    if (!period.isValid) {
      return Stream<Either<Failure, RoasCard>>.value(
        const Left<Failure, RoasCard>(
          ValidationFailure(field: 'period', messageKey: GrowthStrings.periodTooLong),
        ),
      );
    }
    StreamSubscription<Either<Failure, AdConnection>>? conn;
    StreamSubscription<Either<Failure, AdReport>>? rep;
    late final StreamController<Either<Failure, RoasCard>> out;
    out = StreamController<Either<Failure, RoasCard>>(
      onListen: () {
        conn = adCash.watchConnection().distinct().listen((Either<Failure, AdConnection> c) {
          unawaited(rep?.cancel());
          rep = null;
          c.fold((Failure f) => out.add(Left<Failure, RoasCard>(f)), (AdConnection x) {
            if (!x.isConnected) {
              out.add(Right<Failure, RoasCard>(RoasRules.card(connection: x)));
              return;
            }
            rep = adCash
                .watchReport(AdReportFilter(from: period.from, to: period.to))
                .listen(
                  (Either<Failure, AdReport> r) =>
                      out.add(r.map((AdReport a) => RoasRules.card(connection: x, report: a))),
                  onError: out.addError,
                );
          });
        }, onError: out.addError);
      },
      onCancel: () async {
        await rep?.cancel();
        await conn?.cancel();
      },
    );
    return out.stream;
  }
}
