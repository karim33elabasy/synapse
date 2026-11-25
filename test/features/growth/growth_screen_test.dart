import 'package:dartz/dartz.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/growth/domain/entities/earned_row.dart';
import 'package:synapse/features/growth/domain/entities/earned_summary.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/domain/entities/growth_settings.dart';
import 'package:synapse/features/growth/domain/repo/growth_repo.dart';
import 'package:synapse/features/growth/domain/usecases/growth_usecases.dart';
import 'package:synapse/features/growth/presentation/growth_screen.dart';
import 'package:synapse/features/growth/presentation/manager/earned_cubit.dart';
import 'package:synapse/features/growth/presentation/manager/growth_filter_cubit.dart';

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

class _Repo implements GrowthRepo {
  final List<GrowthPeriod> asked = <GrowthPeriod>[];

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
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

CurrentMember _member(Set<Permission> p) =>
    CurrentMember(memberId: 'm', displayName: 'M', roleKey: RoleKey.owner, permissions: p);

/// T018 (specs/019 US1): the card on the Growth dashboard for `reports.money_ads`, never built for a member who only
/// holds `reports.growth` (FR-003, FR-004); "How is this counted?" opens its sheet.
void main() {
  Future<_Repo> pump(
    WidgetTester tester, {
    required bool money,
    Locale locale = const Locale('en'),
    Size size = const Size(1366, 1000),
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
        ),
      ),
      locale: locale,
      size: size,
    );
    await tester.pumpAndSettle();
    return repo;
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

  testWidgets('a reports.growth member without money: no card, no money', (
    WidgetTester tester,
  ) async {
    await pump(tester, money: false);
    expect(find.byKey(const ValueKey<String>('growth_filter_bar')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('growth_earned_card')), findsNothing);
    expect(find.textContaining('EGP'), findsNothing);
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
}
