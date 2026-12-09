import 'package:dartz/dartz.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_connection.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_filter.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_row.dart';
import 'package:synapse/features/ad_cash/domain/repo/ad_cash_repo.dart';
import 'package:synapse/features/ad_cash/domain/rules/figures.dart';
import 'package:synapse/features/ad_cash/domain/usecases/ad_cash_usecases.dart';
import 'package:synapse/features/ad_cash/presentation/ad_to_cash_screen.dart';
import 'package:synapse/features/ad_cash/presentation/manager/ad_cash_cubit.dart';

import '../../helpers/pump_app.dart';

class _Repo implements AdCashRepo {
  _Repo(this.connection);

  final AdConnection connection;
  final List<AdReportFilter> asked = <AdReportFilter>[];

  @override
  Stream<Either<Failure, AdConnection>> watchConnection() =>
      Stream<Either<Failure, AdConnection>>.value(Right<Failure, AdConnection>(connection));

  @override
  Stream<Either<Failure, AdReport>> watchReport(AdReportFilter filter) {
    asked.add(filter);
    return Stream<Either<Failure, AdReport>>.value(Right<Failure, AdReport>(_report(filter)));
  }
}

AdReport _report(AdReportFilter f) => AdFiguresRules.build(
  AdReportInput(
    filter: f,
    today: DateTime(2026, 11, 25),
    clinicCurrency: 'EGP',
    accountCurrencies: const <String>['EGP'],
    objects: const <AdObjectFact>[
      AdObjectFact(level: AdLevel.campaign, metaId: '1', name: 'New patients'),
      AdObjectFact(level: AdLevel.adset, metaId: '2', parentMetaId: '1', name: 'Cairo'),
      AdObjectFact(level: AdLevel.ad, metaId: '3', parentMetaId: '2', name: 'First visit offer'),
      AdObjectFact(
        level: AdLevel.ad,
        metaId: '4',
        parentMetaId: '2',
        name: 'Before and after',
        removed: true,
      ),
    ],
    spend: <AdSpendFact>[
      AdSpendFact(
        adId: '3',
        month: DateTime(2026, 10),
        currency: 'EGP',
        spendMinor: 310000,
        metaConversations: 12,
      ),
      AdSpendFact(adId: '4', month: DateTime(2026, 10), currency: 'EGP', spendMinor: 62000),
    ],
    adConversations: const <String, int>{'3': 10},
    bucketConversations: const <String, int>{'direct': 2},
    people: <AdPersonFact>[
      AdPersonFact(
        contactId: 'p1',
        name: 'Sample person P01',
        bucket: 'ad',
        adId: '3',
        firstTouch: DateTime(2026, 10, 2),
        booked: true,
        came: true,
        paid90Minor: 150000,
        paidTotalMinor: 150000,
      ),
      AdPersonFact(
        contactId: 'd1',
        name: 'Direct',
        bucket: 'direct',
        firstTouch: DateTime(2026, 10, 7),
      ),
    ],
  ),
);

/// Reports › From ad to cash on screen (specs/018 T028): key figures, the tree with marks and dashes, the buckets,
/// the people sheet opening a profile, the sample mark, no print or export; the empty state when not connected.
void main() {
  Future<_Repo> pump(
    WidgetTester tester,
    AdConnection c, {
    ValueChanged<String>? open,
    Locale locale = const Locale('en'),
    Size size = const Size(1366, 900),
  }) async {
    final _Repo repo = _Repo(c);
    await pumpTranslatedComponent(
      tester,
      BlocProvider<AdCashCubit>(
        create: (_) => AdCashCubit(
          today: DateTime(2026, 11, 25),
          watchReport: WatchAdReportUsecase(repo: repo),
          watchConnection: WatchAdConnectionUsecase(repo: repo),
        )..start(),
        child: AdToCashScreen(
          nowUtc: () => DateTime.utc(2026, 11, 25, 9),
          onOpenPerson: open ?? (_) {},
        ),
      ),
      size: size,
      locale: locale,
    );
    await tester.pumpAndSettle();
    return repo;
  }

  const AdConnection sample = AdConnection(
    mode: 'sample',
    state: 'connected',
    accountCurrencies: <String>['EGP'],
    accountZones: <String>['Africa/Cairo'],
  );

  testWidgets('figures, tree, marks, buckets and the people of an ad; last month by default', (
    WidgetTester tester,
  ) async {
    String? opened;
    final _Repo repo = await pump(
      tester,
      AdConnection(
        mode: sample.mode,
        state: sample.state,
        spendUpdatedAt: DateTime.utc(2026, 11, 25, 1),
        accountCurrencies: sample.accountCurrencies,
        accountZones: sample.accountZones,
      ),
      open: (String id) => opened = id,
    );
    expect(repo.asked.first, AdReportFilter(from: DateTime(2026, 10), to: DateTime(2026, 10, 31)));
    expect(find.text('Sample data'), findsOneWidget);
    expect(find.text('×0.5'), findsOneWidget); // ad A: 1,500 ÷ 3,100
    expect(find.text('×0.4'), findsWidgets); // the account: 1,500 ÷ 3,720
    expect(find.text('First visit offer'), findsOneWidget);
    expect(find.text('Removed at Meta'), findsOneWidget);
    expect(find.text('Direct message'), findsWidgets);
    expect(find.textContaining('Print'), findsNothing);
    expect(find.textContaining('Excel'), findsNothing);
    // The sample banner and the status lines push the tree below the fold: scroll to the button.
    await tester.ensureVisible(find.byKey(const ValueKey<String>('adcash_people_3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('adcash_people_3')));
    await tester.pumpAndSettle();
    expect(find.text('People of First visit offer'), findsOneWidget);
    await tester.tap(find.text('Sample person P01'));
    await tester.pumpAndSettle();
    expect(opened, 'p1');
  });

  testWidgets('not connected: the empty state, no figures', (WidgetTester tester) async {
    await pump(tester, const AdConnection());
    expect(find.text('Ads are not connected yet'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('adcash_tree')), findsNothing);
  });

  testWidgets('spend older than 36 hours: the warning banner', (WidgetTester tester) async {
    await pump(
      tester,
      AdConnection(
        mode: 'live',
        state: 'connected',
        spendUpdatedAt: DateTime.utc(2026, 11, 20),
        accountCurrencies: const <String>['EGP'],
        accountZones: const <String>['Africa/Cairo'],
      ),
    );
    expect(find.byKey(const ValueKey<String>('adcash_banner_old')), findsOneWidget);
  });

  testWidgets('Arabic at 800 wide: the narrow tree lays out without overflow', (
    WidgetTester tester,
  ) async {
    await pump(tester, sample, locale: const Locale('ar'), size: const Size(800, 900));
    expect(find.byKey(const ValueKey<String>('adcash_tree')), findsOneWidget);
    // A layout overflow fails the test by itself.
  });
}
