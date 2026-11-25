import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/growth/domain/entities/dashboard_tiles.dart';
import 'package:synapse/features/growth/domain/entities/earned_row.dart';
import 'package:synapse/features/growth/domain/entities/earned_summary.dart';
import 'package:synapse/features/growth/domain/entities/funnel_result.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/domain/entities/growth_settings.dart';
import 'package:synapse/features/growth/domain/repo/growth_repo.dart';
import 'package:synapse/features/growth/domain/usecases/dashboard_usecases.dart';
import 'package:synapse/features/growth/domain/usecases/growth_usecases.dart';
import 'package:synapse/features/growth/presentation/funnel_screen.dart';
import 'package:synapse/features/growth/presentation/growth_screen.dart';
import 'package:synapse/features/growth/presentation/manager/dashboard_cubit.dart';
import 'package:synapse/features/growth/presentation/manager/earned_cubit.dart';
import 'package:synapse/features/growth/presentation/manager/funnel_cubit.dart';
import 'package:synapse/features/growth/presentation/manager/growth_filter_cubit.dart';
import 'package:synapse/features/growth/presentation/widgets/dashboard_tiles_view.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_people_sheet.dart';

import '../../helpers/pump_app.dart';

/// The October figures of the sample sheet (specs/019 fixtures/expected_growth.json).
const EarnedSummary _october = EarnedSummary(
  parts: <EarnedPart, EarnedFigure>{
    EarnedPart.ads: EarnedFigure(amountMinor: 2550000, people: 18, stillCounting: true),
    EarnedPart.flowsNew: EarnedFigure(amountMinor: 50000, people: 1, stillCounting: true),
    EarnedPart.broughtBack: EarnedFigure(amountMinor: 400000, people: 3, stillCounting: true),
  },
  totalPeople: 22,
  spendAdsMinor: 1348550,
  messageCostMinor: 30000,
  messageUsdMicro: 6000000,
  messageRate: MessageRate.ofTheMonth,
);

/// October's tiles of the sample sheet (the people behind leads and recall as their ids).
DashboardTiles _tiles({required bool money}) => DashboardTiles(
  leads: const TileValue(current: 37, previous: 0),
  leadsBySource: const <LeadSource, int>{
    LeadSource.ad: 34,
    LeadSource.post: 1,
    LeadSource.direct: 2,
    LeadSource.unknown: 0,
  },
  leadIds: <String>[for (int i = 1; i <= 37; i++) 'L$i'],
  bookings: const TileValue(current: 30, previous: 0),
  bookingsNew: 26,
  bookingsExisting: 4,
  arrivals: const TileValue(current: 26, previous: 0),
  arrivalsNew: 22,
  arrivalsExisting: 4,
  revenueMinor: const TileValue(current: 3210000, previous: 0),
  spendMinor: money ? const TileValue(current: 1348550, previous: 0) : null,
  roasX1000: money ? const TileValue(current: 1817) : null,
  debtsMinor: 0,
  recallNotBooked: const TileValue(current: 5, previous: 0),
  recallIds: const <String>['E03', 'E04', 'E05', 'E06', 'E07'],
  lateShare: const TileValue.dash(TileDash.needsInternet),
);

class _Repo implements GrowthRepo {
  final List<GrowthPeriod> asked = <GrowthPeriod>[];
  bool? askedMoney;

  @override
  Stream<Either<Failure, DashboardTiles>> watchDashboard(
    GrowthPeriod period, {
    String? branchId,
    required bool money,
  }) {
    askedMoney = money;
    return Stream<Either<Failure, DashboardTiles>>.value(
      Right<Failure, DashboardTiles>(_tiles(money: money)),
    );
  }

  @override
  Future<Either<Failure, List<({String id, String? code, String name})>>> people(
    List<String> ids,
  ) async => Right<Failure, List<({String id, String? code, String name})>>(
    <({String id, String? code, String name})>[
      for (final String id in ids) (id: id, code: null, name: 'Person $id'),
    ],
  );

  @override
  Stream<Either<Failure, EarnedCard>> watchEarned(GrowthPeriod period, {String? branchId}) {
    asked.add(period);
    return Stream<Either<Failure, EarnedCard>>.value(
      Right<Failure, EarnedCard>(
        EarnedCard(
          period: _october,
          sinceStart: _october,
          startDate: DateTime(2026, 9),
          preparedAt: DateTime.utc(2026, 11, 25, 3, 10),
        ),
      ),
    );
  }

  @override
  Stream<Either<Failure, FunnelResult>> watchFunnel(
    GrowthPeriod period,
    FunnelFilter filter, {
    String? branchId,
  }) => Stream<Either<Failure, FunnelResult>>.value(
    const Right<Failure, FunnelResult>(
      FunnelResult(
        counts: <FunnelStep, int>{
          FunnelStep.lead: 37,
          FunnelStep.talked: 20,
          FunnelStep.ready: 12,
          FunnelStep.booked: 24,
          FunnelStep.arrived: 20,
          FunnelStep.paid: 19,
        },
        skipped: <FunnelStep, int>{FunnelStep.talked: 11, FunnelStep.ready: 16},
        medianMinutesToBooking: 60,
        loss: <LossReason, int>{LossReason.price: 2, LossReason.wentQuiet: 5},
        lossPeople: <LossReason, List<String>>{
          LossReason.price: <String>['P05', 'P07'],
          LossReason.wentQuiet: <String>['D02', 'P15', 'P21', 'P23', 'X02'],
        },
      ),
    ),
  );

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

CurrentMember _member(Set<Permission> p) =>
    CurrentMember(memberId: 'm', displayName: 'M', roleKey: RoleKey.owner, permissions: p);

/// T018 (specs/019 US1): the card on the Growth dashboard for `reports.money_ads`, never built for a member who only
/// holds `reports.growth` (FR-003, FR-004); "How is this counted?" opens its sheet.
void main() {
  final List<GrowthTile> opened = <GrowthTile>[];

  Future<_Repo> pump(
    WidgetTester tester, {
    required bool money,
    Locale locale = const Locale('en'),
    Size size = const Size(1366, 1000),
    bool dark = false,
  }) async {
    final _Repo repo = _Repo();
    final GrowthFilterCubit filters = GrowthFilterCubit(
      today: DateTime(2026, 11, 25),
      preset: GrowthPreset.lastMonth,
    );
    await pumpTranslatedComponent(
      tester,
      MultiBlocProvider(
        providers: <BlocProvider<dynamic>>[
          BlocProvider<GrowthFilterCubit>.value(value: filters),
          BlocProvider<DashboardCubit>(
            create: (_) => DashboardCubit(
              watchDashboard: WatchDashboardUsecase(
                repo: repo,
                member: () => _member(<Permission>{
                  Permission.reportsGrowth,
                  if (money) Permission.reportsMoneyAds,
                }),
              ),
              filters: filters,
            )..start(),
          ),
          if (money)
            BlocProvider<EarnedCubit>(
              create: (_) => EarnedCubit(
                watchEarned: WatchEarnedUsecase(
                  repo: repo,
                  member: () =>
                      _member(<Permission>{Permission.reportsGrowth, Permission.reportsMoneyAds}),
                ),
                filters: filters,
              )..start(),
            ),
        ],
        child: GrowthScreen(
          today: DateTime(2026, 11, 25),
          currency: 'EGP',
          showMoney: money,
          onOpenEarned: () {},
          onOpenTile: (GrowthTile t, DashboardTiles tiles, GrowthFilter f) {
            opened.add(t);
            if (t == GrowthTile.leads || t == GrowthTile.recall) {
              GrowthPeopleSheet.show(
                tester.element(find.byType(GrowthScreen)),
                title: t.name,
                people: repo.people(t == GrowthTile.leads ? tiles.leadIds : tiles.recallIds),
                onOpenPerson: (_) {},
              );
            }
          },
        ),
      ),
      locale: locale,
      size: size,
      dark: dark,
    );
    await tester.pumpAndSettle();
    return repo;
  }

  // The screen as the owner sees it (specs/020 US5): "Synapse earned you" is the one hero card.
  for (final ({String name, Locale locale, bool dark}) combo in fourCombos) {
    testWidgets('golden: Growth dashboard ${combo.name}', (WidgetTester tester) async {
      await pump(
        tester,
        money: true,
        locale: combo.locale,
        dark: combo.dark,
        size: const Size(1100, 900),
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('images/growth_screen_${combo.name}.png'),
      );
    });
  }

  // The screen at the two narrower PC widths (specs/020 T086).
  for (final ({String tag, Size size}) w in <({String tag, Size size})>[
    (tag: '1024', size: const Size(1024, 900)),
    (tag: '800', size: const Size(800, 1000)),
  ]) {
    for (final ({String name, Locale locale, bool dark}) combo in fourCombos) {
      testWidgets('golden: Growth dashboard ${w.tag} ${combo.name}', (WidgetTester tester) async {
        await pump(tester, money: true, locale: combo.locale, dark: combo.dark, size: w.size);
        expect(tester.takeException(), isNull);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('images/growth_screen_${w.tag}_${combo.name}.png'),
        );
      });
    }
  }

  // Display sizes 80% and 125% are the same screen at 1366 / 0.8 and 1366 / 1.25 logical pixels
  // (specs/020 T087): Arabic, both themes, nothing overflows.
  for (final double width in <double>[1366 / 0.8, 1366 / 1.25]) {
    for (final bool dark in <bool>[false, true]) {
      testWidgets('Growth dashboard in Arabic at ${width.round()} wide, dark: $dark', (
        WidgetTester tester,
      ) async {
        await pump(
          tester,
          money: true,
          locale: const Locale('ar'),
          dark: dark,
          size: Size(width, 1000),
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(GrowthScreen), findsOneWidget);
      });
    }
  }

  testWidgets(
    'the owner sees the card: October, since the start, the three parts and what was spent',
    (WidgetTester tester) async {
      final _Repo repo = await pump(tester, money: true);
      expect(
        <DateTime>[repo.asked.single.from, repo.asked.single.to],
        <DateTime>[DateTime(2026, 10), DateTime(2026, 10, 31)],
      );
      expect(find.byKey(const ValueKey<String>('growth_earned_card')), findsOneWidget);
      expect(find.text('30,000.00 EGP'), findsNWidgets(2));
      expect(find.text('22 people'), findsNWidgets(2));
      expect(find.text('25,500.00 EGP'), findsOneWidget);
      expect(find.text('500.00 EGP'), findsOneWidget);
      expect(find.text('4,000.00 EGP'), findsOneWidget);
      expect(find.textContaining('13,785.50 EGP'), findsOneWidget);
      expect(find.textContaining('16,214.50 EGP'), findsOneWidget);
      expect(find.textContaining('caused'), findsNothing);
      await tester.tap(find.byKey(const ValueKey<String>('growth_how_counted_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('growth_how_counted')), findsOneWidget);
    },
  );

  testWidgets('a reports.growth member: the tiles without any ad money, no card', (
    WidgetTester tester,
  ) async {
    final _Repo repo = await pump(tester, money: false);
    expect(repo.askedMoney, isFalse, reason: 'spend and ROAS are never worked out for them');
    expect(find.byKey(const ValueKey<String>('growth_filter_bar')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('growth_earned_card')), findsNothing);
    expect(find.byKey(const ValueKey<String>('growth_tile_leads')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('growth_tile_spend')), findsNothing);
    expect(find.byKey(const ValueKey<String>('growth_tile_roas')), findsNothing);
    expect(find.textContaining('13,485.50'), findsNothing);
    expect(find.textContaining('×1.8'), findsNothing);
  });

  testWidgets('the tiles show October; each list\'s count equals its tile (FR-019)', (
    WidgetTester tester,
  ) async {
    await pump(tester, money: true);
    expect(find.text('37'), findsOneWidget);
    expect(find.text('34 from ads · 1 boosted post · 2 direct · 0 unknown'), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
    expect(find.text('26 new · 4 existing'), findsOneWidget);
    expect(find.text('32,100.00 EGP'), findsOneWidget);
    expect(find.text('13,485.50 EGP'), findsOneWidget);
    expect(find.text('×1.8'), findsOneWidget);
    expect(find.text('This period needs the internet'), findsOneWidget);
    for (final (GrowthTile t, String count) in <(GrowthTile, String)>[
      (GrowthTile.leads, '37 people'),
      (GrowthTile.recall, '5 people'),
    ]) {
      final Finder open = find.byKey(ValueKey<String>('growth_tile_open_${t.name}'));
      await tester.ensureVisible(open);
      await tester.tap(open);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('growth_people_sheet')), findsOneWidget);
      expect(find.text(count), findsOneWidget);
      Navigator.of(tester.element(find.byKey(const ValueKey<String>('growth_people_sheet')))).pop();
      await tester.pumpAndSettle();
    }
    expect(opened, containsAll(<GrowthTile>[GrowthTile.leads, GrowthTile.recall]));
  });

  testWidgets('Arabic at 800 wide lays out without overflow', (WidgetTester tester) async {
    await pump(tester, money: true, locale: const Locale('ar'), size: const Size(800, 1200));
    expect(find.byKey(const ValueKey<String>('growth_earned_card')), findsOneWidget);
  });

  test('the use case refuses a member without reports.money_ads', () async {
    final WatchEarnedUsecase u = WatchEarnedUsecase(
      repo: _Repo(),
      member: () => _member(<Permission>{Permission.reportsGrowth}),
    );
    final Either<Failure, EarnedCard> r = await u(
      GrowthPeriod(from: DateTime(2026, 10), to: DateTime(2026, 10, 31)),
    ).first;
    expect(r, const Left<Failure, EarnedCard>(NotAllowedFailure()));
  });

  test('GrowthSettings and EarnedPerson keep their defaults', () {
    expect(const GrowthSettings().threshold('flow_window_days'), 120);
    expect(
      const EarnedPerson(
        contactId: 'c',
        name: 'N',
        parts: <EarnedPart, int>{EarnedPart.ads: 5},
        rows: <EarnedRow>[],
      ).totalMinor,
      5,
    );
  });

  testWidgets(
    'the funnel: six steps with skipped counts, the median, and loss rows opening their people',
    (WidgetTester tester) async {
      final _Repo repo = _Repo();
      final GrowthFilterCubit filters = GrowthFilterCubit(
        today: DateTime(2026, 11, 25),
        preset: GrowthPreset.lastMonth,
      );
      final List<int> openedPeople = <int>[];
      await pumpTranslatedComponent(
        tester,
        MultiBlocProvider(
          providers: <BlocProvider<dynamic>>[
            BlocProvider<GrowthFilterCubit>.value(value: filters),
            BlocProvider<FunnelCubit>(
              create: (_) => FunnelCubit(
                watchFunnel: WatchFunnelUsecase(
                  repo: repo,
                  member: () => _member(<Permission>{Permission.reportsGrowth}),
                ),
                filters: filters,
              )..start(),
            ),
          ],
          child: FunnelScreen(
            today: DateTime(2026, 11, 25),
            showCampaigns: false,
            onOpenPeople: (String title, List<String> ids) => openedPeople.add(ids.length),
          ),
        ),
        size: const Size(1366, 1200),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('growth_funnel')), findsOneWidget);
      expect(find.textContaining('11 skipped', findRichText: true), findsOneWidget);
      expect(find.textContaining('1 h', findRichText: true), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('growth_funnel_campaign')), findsNothing);
      await tester.tap(find.text('Went quiet'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Went quiet'));
      await tester.pumpAndSettle();
      expect(openedPeople, contains(5));
    },
  );
}
