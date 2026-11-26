import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_connection.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_filter.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_row.dart';
import 'package:synapse/features/ad_cash/domain/repo/ad_cash_repo.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/domain/entities/roas_card.dart';
import 'package:synapse/features/growth/domain/rules/roas_rules.dart';
import 'package:synapse/features/growth/domain/usecases/roas_usecases.dart';
import 'package:synapse/features/growth/presentation/widgets/roas_card.dart';

import '../../helpers/pump_app.dart';

const AdConnection _connected = AdConnection(
  mode: 'live',
  state: 'connected',
  accountCurrencies: <String>['EGP'],
);

AdReportRow _campaign(String name, int spend, int paid, int? roas) => AdReportRow(
  level: AdLevel.campaign,
  metaId: name,
  name: name,
  figures: AdFigures(
    spendMinor: spend,
    spendClinicMinor: spend,
    paid90Minor: paid,
    roasX1000: roas,
  ),
);

AdReport _report({
  int spend = 1348550,
  int? spendClinic = 1348550,
  int paid = 2450000,
  int? roas = 1817,
}) => AdReport(
  campaigns: <AdReportRow>[
    _campaign('Braces October', 400000, 300000, 750),
    _campaign('Whitening offer', 500000, 1700000, 3400),
    _campaign('Implants', 448550, 450000, 1003),
    _campaign('Old campaign', 0, 0, null),
    _campaign('Kids check-up', 0, 50000, null),
  ],
  account: AdFigures(
    spendMinor: spend,
    spendClinicMinor: spendClinic,
    paid90Minor: paid,
    roasX1000: roas,
  ),
  buckets: const <AdBucket, AdFigures>{},
  knownAd: 18,
  direct: 2,
  unknown: 0,
  returningPeople: 1,
  stillCounting: true,
  mayChange: false,
);

class _Repo implements AdCashRepo {
  final StreamController<Either<Failure, AdConnection>> conn =
      StreamController<Either<Failure, AdConnection>>();
  final List<AdReportFilter> asked = <AdReportFilter>[];

  @override
  Stream<Either<Failure, AdConnection>> watchConnection() => conn.stream;

  @override
  Stream<Either<Failure, AdReport>> watchReport(AdReportFilter filter) {
    asked.add(filter);
    return Stream<Either<Failure, AdReport>>.value(Right<Failure, AdReport>(_report()));
  }
}

CurrentMember _member({required bool money}) => CurrentMember(
  memberId: 'm1',
  displayName: 'Owner',
  roleKey: RoleKey.owner,
  permissions: <Permission>{if (money) Permission.reportsMoneyAds, Permission.reportsGrowth},
);

/// The plain ROAS card (specs/023 US4): figures straight from 018's report, the campaigns best first, the states, and
/// the card itself in light/dark × Arabic/English.
void main() {
  group('RoasRules', () {
    test('not connected', () {
      expect(RoasRules.card(connection: const AdConnection()).state, RoasState.notConnected);
    });

    test(
      'ready: the account figures, campaigns by return (a dash last), the quiet ones left out',
      () {
        final RoasCard c = RoasRules.card(connection: _connected, report: _report());
        expect(c.state, RoasState.ready);
        expect(c.spendMinor, 1348550);
        expect(c.revenueMinor, 2450000);
        expect(c.roasX1000, 1817);
        expect(c.campaigns.map((RoasCampaign x) => x.name), <String>[
          'Whitening offer',
          'Implants',
          'Braces October',
          'Kids check-up',
        ]);
        expect(c.moreCampaigns, 0);
        expect(c.stillCounting, isTrue);
      },
    );

    test('no spend, and no rate', () {
      expect(
        RoasRules.card(
          connection: _connected,
          report: _report(spend: 0, spendClinic: 0, roas: null),
        ).state,
        RoasState.noSpend,
      );
      final RoasCard r = RoasRules.card(
        connection: _connected,
        report: _report(spendClinic: null, roas: null),
      );
      expect(r.state, RoasState.noRate);
      expect(r.roasX1000, isNull);
    });

    test('one unit back in hundredths, half away from zero', () {
      expect(RoasRules.backPerUnitHundredths(1817), 182);
      expect(RoasRules.backPerUnitHundredths(3405), 341);
      expect(RoasRules.backPerUnitHundredths(750), 75);
      expect(RoasCardView.backPerUnit(1817), '1.82');
      expect(RoasCardView.backPerUnit(750), '0.75');
    });
  });

  group('WatchRoasCardUsecase', () {
    final GrowthPeriod october = GrowthPeriod(from: DateTime(2026, 10), to: DateTime(2026, 10, 31));

    test('only reports.money_ads', () async {
      final WatchRoasCardUsecase u = WatchRoasCardUsecase(
        adCash: _Repo(),
        member: () => _member(money: false),
      );
      expect(await u(october).first, const Left<Failure, RoasCard>(NotAllowedFailure()));
    });

    test(
      'follows the connection: not connected, then the period\'s report once connected',
      () async {
        final _Repo repo = _Repo();
        final WatchRoasCardUsecase u = WatchRoasCardUsecase(
          adCash: repo,
          member: () => _member(money: true),
        );
        final List<RoasState> seen = <RoasState>[];
        final StreamSubscription<Either<Failure, RoasCard>> sub = u(october).listen(
          (Either<Failure, RoasCard> r) =>
              seen.add(r.getOrElse(() => const RoasCard.notConnected()).state),
        );
        repo.conn.add(const Right<Failure, AdConnection>(AdConnection()));
        await pumpEventQueue();
        repo.conn.add(const Right<Failure, AdConnection>(_connected));
        await pumpEventQueue();
        expect(seen, <RoasState>[RoasState.notConnected, RoasState.ready]);
        expect(
          repo.asked.single,
          AdReportFilter(from: DateTime(2026, 10), to: DateTime(2026, 10, 31)),
        );
        await sub.cancel();
      },
    );
  });

  for (final ({String name, Locale locale, bool dark}) combo in fourCombos) {
    Future<void> shot(WidgetTester tester, RoasCard card, String file, Size size) async {
      await pumpTranslatedComponent(
        tester,
        Builder(
          builder: (BuildContext context) => Container(
            color: context.colors.canvas,
            padding: const EdgeInsets.all(AppSizes.s16),
            alignment: AlignmentDirectional.topStart,
            child: SizedBox(
              width: size.width - 2 * AppSizes.s16,
              child: RoasCardView(
                card: card,
                periodLabel: 'October 2026',
                currency: 'EGP',
                onOpenDetail: () {},
              ),
            ),
          ),
        ),
        locale: combo.locale,
        dark: combo.dark,
        size: size,
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('images/growth_roas_${file}_${combo.name}.png'),
      );
    }

    testWidgets('golden: ROAS card ${combo.name}', (WidgetTester tester) async {
      await shot(
        tester,
        RoasRules.card(connection: _connected, report: _report()),
        'ready',
        const Size(760, 560),
      );
      expect(find.byKey(const ValueKey<String>('growth_roas_sentence')), findsOneWidget);
    });

    testWidgets('golden: ROAS card not connected ${combo.name}', (WidgetTester tester) async {
      await shot(tester, const RoasCard.notConnected(), 'not_connected', const Size(760, 340));
      expect(find.byKey(const ValueKey<String>('growth_roas_not_connected')), findsOneWidget);
    });
  }

  testWidgets('the sentence names the clinic currency in words', (WidgetTester tester) async {
    await pumpTranslatedComponent(
      tester,
      SizedBox(
        width: 720,
        child: RoasCardView(
          card: RoasRules.card(connection: _connected, report: _report()),
          periodLabel: 'October 2026',
          currency: 'EGP',
        ),
      ),
    );
    expect(find.text('Every 1 EGP you spent on ads brought you back 1.82 EGP.'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('growth_roas_open')), findsNothing);
  });
}
