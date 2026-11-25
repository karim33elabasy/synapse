import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/growth/domain/entities/growth_alert.dart';
import 'package:synapse/features/growth/domain/entities/growth_settings.dart';
import 'package:synapse/features/growth/domain/repo/growth_repo.dart';
import 'package:synapse/features/growth/domain/rules/alert_rules.dart';
import 'package:synapse/features/growth/domain/rules/dashboard_rules.dart';
import 'package:synapse/features/growth/domain/usecases/dashboard_usecases.dart';
import 'package:synapse/features/growth/presentation/manager/growth_alerts_cubit.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_alerts_strip.dart';

import '../../helpers/pump_app.dart';

/// T034 (specs/019 US5): the PC's two alert conditions (the same numbers as the second sample clinic of
/// `supabase/seed/growth_sample/sample_alerts.sql` and pgTAP group 3), which alerts a member sees, and the strip.
final DateTime _day = DateTime(2026, 11, 24);

GrowthAlert _server(
  GrowthAlertKind k, {
  bool money = false,
  DateTime? hiddenUntil,
  DateTime? closedAt,
}) => GrowthAlert(
  id: k.name,
  kind: k,
  moneyAds: money,
  subjectKey: money ? '120000000000108' : 'clinic',
  subjectLabel: money ? 'Before and after' : null,
  reason: money ? 'no_lead' : null,
  numbers: money
      ? const <String, Object?>{'days': 3, 'spend_minor': 6000}
      : const <String, Object?>{'conversations': 20, 'late': 6, 'share_pct': 30},
  openedDay: _day,
  hiddenUntil: hiddenUntil,
  closedAt: closedAt,
);

class _Repo implements GrowthRepo {
  _Repo(this.alerts);

  final List<GrowthAlert> alerts;
  final List<(String, bool)> hidden = <(String, bool)>[];
  bool? askedMoney;

  @override
  Stream<Either<Failure, List<GrowthAlert>>> watchAlerts({
    required bool money,
    required bool growth,
  }) {
    askedMoney = money;
    return Stream<Either<Failure, List<GrowthAlert>>>.value(
      Right<Failure, List<GrowthAlert>>(<GrowthAlert>[
        for (final GrowthAlert a in alerts)
          if (a.moneyAds ? money : growth) a,
      ]),
    );
  }

  @override
  Future<Either<Failure, Unit>> hideAlert(String id, {required bool hide}) async {
    hidden.add((id, hide));
    return const Right<Failure, Unit>(unit);
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

CurrentMember _member(Set<Permission> p) =>
    CurrentMember(memberId: 'm', displayName: 'M', roleKey: RoleKey.owner, permissions: p);

void main() {
  final Map<String, num> t = GrowthSettings.defaults;

  group('rules', () {
    test('late messages: 6 of 20 past the 60-minute limit opens the alert; 3 of 20 does not', () {
      List<ReplyFact> replies(int late) => <ReplyFact>[
        for (int i = 1; i <= 20; i++)
          ReplyFact(
            askedAt: DateTime.utc(2026, 11, 24, 10, i),
            repliedAt: DateTime.utc(
              2026,
              11,
              24,
              10,
              i,
            ).add(Duration(minutes: i > 20 - late ? 180 : 20)),
            limitMinutes: 60,
          ),
      ];
      final GrowthAlert? a = GrowthAlertRules.lateMessages(
        replies(6),
        _day,
        DateTime.utc(2026, 11, 25, 10),
        t,
        minuteOfDay: (DateTime u) => (u.hour + 2) * 60 + u.minute,
      );
      expect(
        <Object?>[a?.checkedHere, a?.numbers['late'], a?.numbers['share_pct']],
        <Object?>[true, 6, 30],
      );
      expect(
        GrowthAlertRules.lateMessages(
          replies(3),
          _day,
          DateTime.utc(2026, 11, 25, 10),
          t,
          minuteOfDay: (DateTime u) => (u.hour + 2) * 60 + u.minute,
        ),
        isNull,
      );
    });

    test(
      'rising no-shows: 6 of 24 against 8 of 100 opens; silent with under 4 weeks of history',
      () {
        final List<DueAppointmentFact> appts = <DueAppointmentFact>[
          for (int i = 1; i <= 100; i++)
            DueAppointmentFact(
              date: DateTime(2026, 9, 16 + (i - 1) * 56 ~/ 100),
              noShow: i % 12 == 0 && i <= 96,
            ),
          for (int i = 101; i <= 124; i++)
            DueAppointmentFact(
              date: DateTime(2026, 11, 11 + (i - 101) * 14 ~/ 24),
              noShow: i % 4 == 0,
            ),
        ];
        final GrowthAlert? a = GrowthAlertRules.noShows(appts, _day, t);
        expect(
          <Object?>[
            a?.numbers['no_shows'],
            a?.numbers['due'],
            a?.numbers['rate_pct'],
            a?.numbers['base_rate_pct'],
          ],
          <Object?>[6, 24, 25, 8],
        );
        expect(
          GrowthAlertRules.noShows(
            appts.where((DueAppointmentFact x) => x.date.isAfter(DateTime(2026, 10, 20))).toList(),
            _day,
            t,
          ),
          isNull,
        );
      },
    );

    test("the server's row wins over the PC's; audiences and hidden alerts are respected", () {
      final GrowthAlert pc = GrowthAlertRules.lateMessages(
        <ReplyFact>[
          ReplyFact(
            askedAt: DateTime.utc(2026, 11, 24, 10),
            repliedAt: DateTime.utc(2026, 11, 24, 15),
            limitMinutes: 60,
          ),
        ],
        _day,
        DateTime.utc(2026, 11, 25, 10),
        t,
        minuteOfDay: (DateTime u) => 12 * 60,
      )!;
      final DateTime now = DateTime.utc(2026, 11, 25, 10);
      List<GrowthAlertKind> kinds(List<GrowthAlert> s, {bool money = true}) => <GrowthAlertKind>[
        for (final GrowthAlert a in GrowthAlertRules.shown(
          s,
          <GrowthAlert>[pc],
          now,
          _day,
          money: money,
          growth: true,
        ))
          a.kind,
      ];
      expect(kinds(const <GrowthAlert>[]), <GrowthAlertKind>[GrowthAlertKind.lateMessages]);
      expect(
        GrowthAlertRules.shown(
          <GrowthAlert>[_server(GrowthAlertKind.lateMessages)],
          <GrowthAlert>[pc],
          now,
          _day,
          money: true,
          growth: true,
        ).single.checkedHere,
        isFalse,
      );
      expect(
        kinds(<GrowthAlert>[_server(GrowthAlertKind.adNoResult, money: true)], money: false),
        <GrowthAlertKind>[GrowthAlertKind.lateMessages],
      );
      expect(
        kinds(<GrowthAlert>[
          _server(GrowthAlertKind.lateMessages, hiddenUntil: now.add(const Duration(days: 7))),
        ]),
        isEmpty,
      );
    });
  });

  Future<_Repo> pump(WidgetTester tester, {required bool money, List<String>? opened}) async {
    final _Repo repo = _Repo(<GrowthAlert>[
      _server(GrowthAlertKind.adNoResult, money: true),
      _server(GrowthAlertKind.lateMessages),
    ]);
    CurrentMember m() =>
        _member(<Permission>{Permission.reportsGrowth, if (money) Permission.reportsMoneyAds});
    await pumpTranslatedComponent(
      tester,
      BlocProvider<GrowthAlertsCubit>(
        create: (_) => GrowthAlertsCubit(
          watch: WatchGrowthAlertsUsecase(repo: repo, member: m),
          hideAlert: HideGrowthAlertUsecase(repo: repo, member: m),
        )..start(),
        child: SingleChildScrollView(
          child: GrowthAlertsStrip(currency: 'EGP', onOpen: (String r) => opened?.add(r)),
        ),
      ),
      size: const Size(1366, 800),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  testWidgets('the owner sees both alerts with their buttons, opens one and hides one', (
    WidgetTester tester,
  ) async {
    final List<String> opened = <String>[];
    final _Repo repo = await pump(tester, money: true, opened: opened);
    expect(find.text('Ad «Before and after» spent 3 days with no lead'), findsOneWidget);
    expect(
      find.text('6 of 20 people waited longer than the reply limit yesterday'),
      findsOneWidget,
    );
    await tester.tap(find.text('Open the Inbox'));
    expect(opened, <String>['/inbox']);
    await tester.tap(find.byKey(const ValueKey<String>('growth_alert_hide_lateMessages')));
    await tester.pumpAndSettle();
    expect(repo.hidden, <(String, bool)>[('lateMessages', true)]);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a reports.growth member never sees an ad alert', (WidgetTester tester) async {
    final _Repo repo = await pump(tester, money: false);
    expect(repo.askedMoney, isFalse);
    expect(find.textContaining('Before and after'), findsNothing);
    expect(find.textContaining('waited longer'), findsOneWidget);
  });
}
