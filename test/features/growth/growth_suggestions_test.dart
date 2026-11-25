import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dartz/dartz.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/growth/data/local_suggestions_datasource.dart';
import 'package:synapse/features/growth/data/local_weekly_datasource.dart';
import 'package:synapse/features/growth/domain/entities/growth_settings.dart';
import 'package:synapse/features/growth/domain/entities/suggestion.dart';
import 'package:synapse/features/growth/domain/entities/weekly_report.dart';
import 'package:synapse/features/growth/domain/repo/suggestions_repo.dart';
import 'package:synapse/features/growth/domain/rules/suggestion_rules.dart';
import 'package:synapse/features/growth/domain/usecases/suggestion_usecases.dart';
import 'package:synapse/features/growth/presentation/manager/growth_suggestions_cubit.dart';
import 'package:synapse/features/growth/presentation/manager/weekly_cubit.dart';
import 'package:synapse/features/growth/presentation/weekly_report_screen.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_suggestions_section.dart';

import '../../helpers/pump_app.dart';

/// T036, T037, T039, T040 (specs/019 US6, US7): the ten rules on this PC with the numbers of pgTAP group 3, the
/// order and marks, the suggestions on the dashboard (call tasks asked once, the ask line), the weekly report of
/// 7 Nov from its synced row (the sheet's figures, offline) and its suggestion buttons re-checking the rule.
final DateTime _now = DateTime.utc(2026, 11, 25, 10);
final Map<String, num> _t = GrowthSettings.defaults;

String _line(List<Suggestion> l) => l
    .map((Suggestion s) => '${s.rule.key}:${s.count}:${s.moneyAtStakeMinor}:${s.button.code}')
    .join(',');

List<Suggestion> _eval(SuggestionFacts f, {bool money = true, bool marked = false}) =>
    GrowthSuggestionRules.evaluate(
      f,
      now: _now,
      t: _t,
      money: money,
      testDigits: <String>{'2010000190014'},
      includeMarked: marked,
    );

const SuggestionFacts _avg = SuggestionFacts(arrivedPeople: 30, arrivedPaidMinor: 3630000);

SuggestionFacts _with({
  List<ReplyWaitFact> replies = const <ReplyWaitFact>[],
  List<String?> leads = const <String?>[],
  List<SuggestionFlowFact> flows = const <SuggestionFlowFact>[],
  int due = 0,
  int noShows = 0,
  List<SuggestionPersonFact> ready = const <SuggestionPersonFact>[],
  List<SuggestionPersonFact> recall = const <SuggestionPersonFact>[],
  List<SuggestionPersonFact> plans = const <SuggestionPersonFact>[],
  List<ServiceFact> services = const <ServiceFact>[],
  Map<String, int> spend = const <String, int>{},
  Map<String, int> bookings = const <String, int>{},
  List<StepFact> steps = const <StepFact>[],
  Map<String, int> balances = const <String, int>{},
  List<SuggestionMark> marks = const <SuggestionMark>[],
}) => SuggestionFacts(
  replies: replies,
  adLeadPhones: leads,
  flows: flows,
  due: due,
  noShows: noShows,
  ready: ready,
  recall: recall,
  plans: plans,
  services: services,
  adSpend: spend,
  adBookings: bookings,
  adNames: const <String, String>{
    '120000000000101': 'First visit offer',
    '120000000000102': 'Clinic tour video',
  },
  steps: steps,
  balances: balances,
  arrivedPeople: _avg.arrivedPeople,
  arrivedPaidMinor: _avg.arrivedPaidMinor,
  marks: marks,
);

SuggestionFlowFact _flow(String id, String state, String group, String event) => SuggestionFlowFact(
  id: id,
  name: id,
  state: state,
  group: group,
  updatedAt: DateTime.utc(2026, 11, 15),
  enteredBy: <String>{event},
);

List<SuggestionPersonFact> _people(int n, {String? phone}) => <SuggestionPersonFact>[
  for (int i = 0; i < n; i++) SuggestionPersonFact(contactId: 'p$i', phone: phone),
];

CurrentMember _member(Set<Permission> p) =>
    CurrentMember(memberId: 'm', displayName: 'M', roleKey: RoleKey.owner, permissions: p);

class _Repo implements SuggestionsRepo {
  _Repo(this.list, {this.week});

  List<Suggestion> list;
  final WeeklyReport? week;
  final List<SuggestionRule> calls = <SuggestionRule>[];

  @override
  Stream<Either<Failure, List<Suggestion>>> watchSuggestions({required bool money}) =>
      Stream<Either<Failure, List<Suggestion>>>.value(Right<Failure, List<Suggestion>>(list));

  @override
  Future<Either<Failure, List<Suggestion>>> suggestionsNow({required bool money}) async =>
      Right<Failure, List<Suggestion>>(list);

  @override
  Future<Either<Failure, Unit>> mark(
    SuggestionRule rule,
    String subjectKey, {
    required bool done,
  }) async => const Right<Failure, Unit>(unit);

  @override
  Future<Either<Failure, int>> makeCallTasks(SuggestionRule rule, {required bool money}) async {
    calls.add(rule);
    return const Right<Failure, int>(5);
  }

  @override
  Stream<Either<Failure, List<WeeklyReport>>> watchWeeklyReports() =>
      Stream<Either<Failure, List<WeeklyReport>>>.value(
        Right<Failure, List<WeeklyReport>>(<WeeklyReport>[?week]),
      );

  @override
  Stream<Either<Failure, WeeklyReport?>> watchWeeklyReport(DateTime weekStart) =>
      Stream<Either<Failure, WeeklyReport?>>.value(Right<Failure, WeeklyReport?>(week));
}

const Suggestion _recall = Suggestion(
  rule: SuggestionRule.recallNotBooked,
  count: 5,
  button: SuggestionButton.makeCallTasks,
  moneyAtStakeMinor: 605000,
  estimate: true,
  contactIds: <String>['a', 'b', 'c', 'd', 'e'],
);

void main() {
  group('rules (the server\'s numbers, pgTAP 3.31-3.66)', () {
    test('the estimate base, and nothing when no rule holds', () {
      expect(GrowthSuggestionRules.averagePaid(_avg), 121000);
      expect(_eval(_with()), isEmpty);
    });

    test('1 answer faster: the median wait over the limit', () {
      final DateTime asked = _now.subtract(const Duration(hours: 2));
      expect(
        _line(
          _eval(_with(replies: <ReplyWaitFact>[ReplyWaitFact(askedAt: asked, limitMinutes: 30)])),
        ),
        'answer_faster:1:121000:open_list',
      );
      expect(
        _eval(
          _with(
            replies: <ReplyWaitFact>[
              ReplyWaitFact(
                askedAt: asked,
                repliedAt: asked.add(const Duration(minutes: 10)),
                limitMinutes: 30,
              ),
            ],
          ),
        ),
        isEmpty,
      );
    });

    test('2 race and 3 reminders: the paused flow to turn on, else ask the Synapse team', () {
      final List<String?> leads = <String?>['1', '2', '3', '4', '5'];
      expect(
        _eval(
          _with(
            leads: leads,
            flows: <SuggestionFlowFact>[_flow('f1', 'active', 'new_leads', 'lead_created')],
          ),
        ),
        isEmpty,
      );
      final List<Suggestion> race = _eval(
        _with(
          leads: leads,
          flows: <SuggestionFlowFact>[_flow('f1', 'paused', 'new_leads', 'lead_created')],
        ),
      );
      expect(_line(race), 'turn_on_race:5:605000:turn_on_flow');
      expect(race.single.subjectKey, 'f1');
      // A test number is never a lead.
      expect(_eval(_with(leads: <String?>['1', '2', '3', '4', '+20 100 001 900 14'])), isEmpty);
      final List<Suggestion> rem = _eval(_with(due: 6, noShows: 1));
      expect(_line(rem), 'turn_on_reminders:1:121000:ask_team');
      expect(rem.single.numbers['rate_pct'], 17);
    });

    test(
      '4-6 call tasks: Ready (not a test number), recall at the minimum of 5, plans with their prices',
      () {
        expect(
          _line(
            _eval(
              _with(
                ready: <SuggestionPersonFact>[
                  ..._people(1),
                  ..._people(1, phone: '+2010000190014'),
                ],
              ),
            ),
          ),
          'call_ready:1:121000:make_call_tasks',
        );
        expect(_eval(_with(recall: _people(4))), isEmpty);
        expect(
          _line(_eval(_with(recall: _people(5)))),
          'recall_not_booked:5:605000:make_call_tasks',
        );
        expect(
          _line(
            _eval(
              _with(
                plans: const <SuggestionPersonFact>[
                  SuggestionPersonFact(contactId: 'e8', priceMinor: 150000),
                  SuggestionPersonFact(contactId: 'e9'),
                ],
              ),
            ),
          ),
          'plan_not_done:2:150000:make_call_tasks',
        );
      },
    );

    test('7 services, 8 weak ad (owner only), 9 messages, 10 balances', () {
      expect(
        _eval(
          _with(services: const <ServiceFact>[ServiceFact(itemId: 'i', recorded: 9, noNext: 1)]),
        ),
        isEmpty,
      );
      expect(
        _line(
          _eval(
            _with(services: const <ServiceFact>[ServiceFact(itemId: 'i', recorded: 10, noNext: 1)]),
          ),
        ),
        'service_no_next_step:1:121000:open_next_steps',
      );
      final Map<String, int> spend = <String, int>{
        '120000000000101': 10000,
        '120000000000102': 30000,
      };
      final Map<String, int> books = <String, int>{'120000000000101': 2};
      final Suggestion weak = _eval(_with(spend: spend, bookings: books)).single;
      expect(
        <Object?>[
          weak.subjectKey,
          weak.moneyAtStakeMinor,
          weak.numbers['multiple'],
          weak.numbers['best_ad_id'],
        ],
        <Object?>['120000000000102', 30000, 1.5, '120000000000101'],
      );
      expect(_eval(_with(spend: spend, bookings: books), money: false), isEmpty);
      expect(
        _line(
          _eval(
            _with(
              steps: const <StepFact>[
                StepFact(stepId: 's', sent: 50, read: 20, replied: 5, stopped: 5),
              ],
            ),
          ),
        ),
        'change_message:1:null:open_message',
      );
      expect(
        _line(_eval(_with(balances: const <String, int>{'e5': 70000, 'x': 0}))),
        'old_balances:1:70000:open_debts',
      );
    });

    test('ordered by money at stake then the rule order; a mark hides for 14 days', () {
      final SuggestionFacts f = _with(
        leads: <String?>['1', '2', '3', '4', '5'],
        balances: const <String, int>{'e5': 70000},
        steps: const <StepFact>[StepFact(stepId: 's', sent: 50, read: 20, replied: 5, stopped: 5)],
      );
      expect(_line(_eval(f)).split(',').map((String x) => x.split(':').first).toList(), <String>[
        'turn_on_race',
        'old_balances',
        'change_message',
      ]);
      final SuggestionFacts marked = _with(
        balances: const <String, int>{'e5': 70000},
        marks: <SuggestionMark>[
          SuggestionMark(
            rule: 'old_balances',
            until: _now.add(const Duration(days: 14)),
            createdAt: _now,
          ),
        ],
      );
      expect(_eval(marked), isEmpty);
      expect(_eval(marked, marked: true).single.marked, isTrue);
    });
  });

  // The review fixes (server 20270120100000_review_fixes, pgTAP 3.33b, 3.56b-c, 3.58b, 3.63b, 3.66b-e).
  group('review fixes', () {
    test('without reports.money_ads no suggestion carries money, in the rule order', () {
      final SuggestionFacts f = _with(
        replies: <ReplyWaitFact>[
          ReplyWaitFact(askedAt: _now.subtract(const Duration(hours: 2)), limitMinutes: 30),
        ],
        leads: <String?>['1', '2', '3', '4', '5'],
        due: 6,
        noShows: 1,
        ready: _people(1),
        recall: _people(5),
        plans: const <SuggestionPersonFact>[
          SuggestionPersonFact(contactId: 'e8', priceMinor: 150000),
        ],
        services: const <ServiceFact>[ServiceFact(itemId: 'i', recorded: 10, noNext: 1)],
        spend: const <String, int>{'120000000000101': 10000, '120000000000102': 30000},
        bookings: const <String, int>{'120000000000101': 2},
        steps: const <StepFact>[StepFact(stepId: 's', sent: 50, read: 20, replied: 5, stopped: 5)],
        balances: const <String, int>{'e5': 6700000},
      );
      // With money: ordered by money at stake (the balances first).
      expect(_eval(f).first.rule, SuggestionRule.oldBalances);
      final List<Suggestion> none = _eval(f, money: false);
      expect(none.map((Suggestion s) => s.rule).toList(), <SuggestionRule>[
        SuggestionRule.answerFaster,
        SuggestionRule.turnOnRace,
        SuggestionRule.turnOnReminders,
        SuggestionRule.callReady,
        SuggestionRule.recallNotBooked,
        SuggestionRule.planNotDone,
        SuggestionRule.serviceNoNextStep,
        SuggestionRule.changeMessage,
        SuggestionRule.oldBalances,
      ]);
      expect(none.every((Suggestion s) => s.moneyAtStakeMinor == null), isTrue);
    });

    test('a test number\'s question does not count for answer faster', () {
      final DateTime asked = _now.subtract(const Duration(hours: 2));
      expect(
        _eval(
          _with(
            replies: <ReplyWaitFact>[
              ReplyWaitFact(askedAt: asked, limitMinutes: 30, phone: '+2010000190014'),
            ],
          ),
        ),
        isEmpty,
      );
    });

    test('bookings of an ad that spent nothing are not in the cost per booking', () {
      final Suggestion weak = _eval(
        _with(
          spend: const <String, int>{'120000000000101': 10000, '120000000000102': 30000},
          bookings: const <String, int>{'120000000000101': 2, '120000000000103': 2},
        ),
      ).single;
      expect(
        <Object?>[
          weak.moneyAtStakeMinor,
          weak.numbers['multiple'],
          weak.numbers['cost_per_booking_minor'],
        ],
        <Object?>[30000, 1.5, 20000],
      );
    });

    test('services: the visit\'s clinic day, test numbers left out', () {
      // 2026-11-19 22:30 UTC is 00:30 on 20 Nov in Cairo.
      const double visit = 2440587.5 + 1795127400 / 86400; // 2026-11-19T22:30:00Z
      DbRow row(String cid, {String? phone, String? booked, int after = 0, int run = 0}) =>
          <String, Object?>{
            'item_id': 'i',
            'cid': cid,
            'phone': phone,
            'n': 5,
            'last_jd': visit,
            'last_booked_day': booked,
            'booked_after': after,
            'live_run': run,
            'name': 'Sample service',
          };
      final List<ServiceFact> s = LocalSuggestionsDatasource.servicesFrom(
        <DbRow>[
          // Booked for the visit's own clinic day (a later UTC day): no next step.
          row('a', booked: '2026-11-20'),
          // Booked for the next clinic day: a next step.
          row('b', booked: '2026-11-21'),
          // A live run: a next step.
          row('c', run: 1),
          // A test number: not counted at all.
          row('t', phone: '+2010000190014'),
        ],
        'Africa/Cairo',
        <String>{'2010000190014'},
      );
      expect(
        <Object?>[s.single.itemId, s.single.name, s.single.recorded, s.single.noNext],
        <Object?>['i', 'Sample service', 15, 1],
      );
    });
  });

  group('dashboard', () {
    Future<_Repo> pump(WidgetTester tester, {bool manage = true}) async {
      final _Repo repo = _Repo(<Suggestion>[
        _recall,
        const Suggestion(
          rule: SuggestionRule.turnOnRace,
          count: 5,
          button: SuggestionButton.turnOnFlow,
          subjectKey: 'f1',
        ),
      ]);
      CurrentMember m() =>
          _member(<Permission>{Permission.reportsGrowth, Permission.reportsMoneyAds});
      await pumpTranslatedComponent(
        tester,
        BlocProvider<GrowthSuggestionsCubit>(
          create: (_) => GrowthSuggestionsCubit(
            watch: WatchSuggestionsUsecase(repo: repo, member: m),
            markUsecase: MarkSuggestionUsecase(repo: repo, member: m),
            makeCalls: MakeSuggestionCallsUsecase(repo: repo, member: m),
          )..start(),
          child: SingleChildScrollView(
            child: GrowthSuggestionsSection(
              currency: 'EGP',
              onOpen: (_) {},
              canManageFlows: manage,
            ),
          ),
        ),
        size: const Size(1366, 800),
      );
      await tester.pumpAndSettle();
      return repo;
    }

    testWidgets('"Make call tasks" asks once with the count, then makes them', (
      WidgetTester tester,
    ) async {
      final _Repo repo = await pump(tester);
      expect(find.text('5 people in recall have not booked'), findsOneWidget);
      await tester.tap(find.text('Make call tasks'));
      await tester.pumpAndSettle();
      expect(find.text('Make 5 call tasks for reception?'), findsOneWidget);
      expect(repo.calls, isEmpty);
      await tester.tap(find.text('Make tasks'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(repo.calls, <SuggestionRule>[SuggestionRule.recallNotBooked]);
      expect(find.text('5 call tasks made'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('without automation.manage "Turn on" says whom to ask', (
      WidgetTester tester,
    ) async {
      await pump(tester, manage: false);
      expect(find.text('Ask the Synapse team to turn it on'), findsOneWidget);
      expect(find.text('Turn on'), findsNothing);
    });
  });

  group('weekly report of 7 Nov (T040)', () {
    final Map<String, Object?> sheet =
        (jsonDecode(File('specs/019-reports/fixtures/expected_growth.json').readAsStringSync())
                as Map<String, Object?>)['weekly_2026_11_07']!
            as Map<String, Object?>;
    final Map<String, Object?> e = sheet['earned']! as Map<String, Object?>;
    Map<String, Object?> cmp(String k) => sheet[k]! as Map<String, Object?>;
    // The synced row as M9 prepares it (figures in the server's shape), with one late entry (Q24).
    final WeeklyReport week = LocalWeeklyDatasource.fromRow(<String, Object?>{
      'id': 'w',
      'week_start': '2026-11-07',
      'state': 'ready',
      'prepared_at': '2026-11-14T03:10:00Z',
      'late_entries': 1,
      'figures': jsonEncode(<String, Object?>{
        'earned': <String, Object?>{
          'this': e['this'],
          'before': e['before'],
          'parts_this': e['parts_this'],
          'parts_before': e['parts_before'],
        },
        'earned_since_start': <String, Object?>{'amount_minor': sheet['earned_since_start_minor']},
        'leads': cmp('leads'),
        'bookings': cmp('bookings'),
        'arrivals': cmp('arrivals'),
        'revenue_minor': cmp('revenue_minor'),
        'spend_minor': cmp('spend_minor'),
        'message_cost_minor': cmp('message_cost_minor'),
        'ads_connected': true,
      }),
      'alerts': '[]',
      'suggestions': jsonEncode(<Object?>[
        <String, Object?>{
          'rule': 'recall_not_booked',
          'count': 5,
          'money_minor': 605000,
          'estimate': true,
          'subject': '',
          'button': 'make_call_tasks',
          'numbers': <String, Object?>{'days': 14},
        },
      ]),
    })!;

    test('the synced row reads back with the sheet\'s figures', () {
      expect(
        <Object?>[
          week.earned.thisWeek,
          week.earned.before,
          week.earnedPart('flows_new').thisWeek,
          week.earnedPart('brought_back').thisWeek,
          week.sinceStartMinor,
          week.figure('leads').thisWeek,
          week.figure('bookings').before,
          week.figure('revenue_minor').thisWeek,
          week.figure('spend_minor').before,
          week.figure('message_cost_minor').thisWeek,
          week.suggestions.single.rule,
        ],
        <Object?>[
          250000,
          -50000,
          100000,
          150000,
          3200000,
          2,
          3,
          250000,
          37050,
          10000,
          SuggestionRule.recallNotBooked,
        ],
      );
    });

    testWidgets(
      'opens offline with its late entry; a button re-checks its rule: "No longer needed"',
      (WidgetTester tester) async {
        final _Repo repo = _Repo(<Suggestion>[], week: week);
        CurrentMember m() =>
            _member(<Permission>{Permission.reportsGrowth, Permission.reportsMoneyAds});
        await pumpTranslatedComponent(
          tester,
          BlocProvider<WeeklyReportCubit>(
            create: (_) => WeeklyReportCubit(
              weekStart: DateTime(2026, 11, 7),
              watch: WatchWeeklyReportUsecase(repo: repo, member: m),
              recheck: RecheckSuggestionUsecase(repo: repo, member: m),
              makeCalls: MakeSuggestionCallsUsecase(repo: repo, member: m),
            )..start(),
            child: WeeklyReportScreen(
              weekStart: DateTime(2026, 11, 7),
              currency: 'EGP',
              onOpen: (_) {},
            ),
          ),
          size: const Size(1366, 1400),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey<String>('growth_weekly_late')), findsWidgets);
        expect(find.byKey(const ValueKey<String>('growth_weekly_earned')), findsOneWidget);
        await tester.tap(find.text('Make call tasks'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('No longer needed'), findsOneWidget);
        expect(repo.calls, isEmpty);
        await tester.pump(const Duration(seconds: 5));
      },
    );

    test('weekly reports are for reports.money_ads only', () async {
      final _Repo repo = _Repo(<Suggestion>[], week: week);
      final Either<Failure, List<WeeklyReport>> r = await WatchWeeklyReportsUsecase(
        repo: repo,
        member: () => _member(<Permission>{Permission.reportsGrowth}),
      )().first;
      expect(r.fold((Failure f) => f, (_) => null), const NotAllowedFailure());
    });
  });

  test('a stream keeps the dashboard up to date', () async {
    final _Repo repo = _Repo(<Suggestion>[_recall]);
    final List<Suggestion> first = (await WatchSuggestionsUsecase(
      repo: repo,
      member: () => _member(<Permission>{Permission.reportsGrowth}),
    )().first).getOrElse(() => <Suggestion>[]);
    expect(first, <Suggestion>[_recall]);
    unawaited(Future<void>.value());
  });
}
