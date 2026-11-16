import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/single_child_widget.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/domain/usecases/session_usecases.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/domain/entities/licence_contact.dart';
import 'package:synapse/core/licence/domain/entities/licence_result.dart';
import 'package:synapse/core/licence/domain/entities/licence_state.dart';
import 'package:synapse/core/licence/domain/entities/licence_strip.dart';
import 'package:synapse/core/licence/domain/entities/licence_view.dart';
import 'package:synapse/core/licence/domain/licence_strip_rule.dart';
import 'package:synapse/core/licence/domain/reminder_rule.dart';
import 'package:synapse/core/licence/domain/usecases/check_reminder.dart';
import 'package:synapse/core/licence/domain/usecases/mark_reminded.dart';
import 'package:synapse/core/licence/presentation/licence_cubit.dart';
import 'package:synapse/core/licence/presentation/widgets/grace_reminder_dialog.dart';
import 'package:synapse/core/strings/licence_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

import '../../helpers/fake_session_repo.dart';
import '../../helpers/pump_app.dart';

LicenceView _view({
  required LicenceState state,
  required LicenceStrip strip,
  DateTime? endsOn,
  DateTime? graceUntil,
  int? daysLeft,
}) {
  return LicenceView(
    rule: LicenceResult(
      state: state,
      endsOn: endsOn,
      graceUntil: graceUntil,
      daysLeft: daysLeft,
      canWrite: true,
      canPrint: true,
      canExport: true,
      pendingStatus: null,
      hasRow: true,
    ),
    offlineDays: 0,
    offlineReadOnly: false,
    clockLooksWrong: false,
    strip: strip,
    period: null,
    contact: LicenceContact.builtIn,
  );
}

final DateTime _today = DateTime.utc(2026, 11, 16);

LicenceView _ending(int days) => _view(
  state: LicenceState.active,
  strip: EndingSoonStrip(days, isTrial: false),
  endsOn: _today.add(Duration(days: days)),
  daysLeft: days,
);

LicenceView _grace() => _view(
  state: LicenceState.grace,
  strip: InGraceStrip(DateTime.utc(2026, 11, 20)),
  endsOn: DateTime.utc(2026, 11, 14),
  graceUntil: DateTime.utc(2026, 11, 20),
  daysLeft: 0,
);

class _Watch extends StreamUsecase<LicenceView, NoParams> {
  _Watch(this.view);
  final LicenceView view;
  @override
  Stream<Either<Failure, LicenceView>> call({required NoParams params}) =>
      Stream<Either<Failure, LicenceView>>.value(Right<Failure, LicenceView>(view));
}

class _Tick extends MainUsecase<Unit, NoParams> {
  @override
  Future<Either<Failure, Unit>> call({required NoParams params}) async =>
      const Right<Failure, Unit>(unit);
}

class _Check extends MainUsecase<bool, CheckReminderParams> {
  _Check(this.answer);
  final bool answer;
  int calls = 0;
  @override
  Future<Either<Failure, bool>> call({required CheckReminderParams params}) async {
    calls++;
    return Right<Failure, bool>(answer);
  }
}

class _Mark extends MainUsecase<Unit, MarkRemindedParams> {
  final List<MarkRemindedParams> marked = <MarkRemindedParams>[];
  @override
  Future<Either<Failure, Unit>> call({required MarkRemindedParams params}) async {
    marked.add(params);
    return const Right<Failure, Unit>(unit);
  }
}

class _Session extends SessionBloc {
  _Session()
    : super(watchSignedInMembersUsecase: WatchSignedInMembersUsecase(repo: FakeSessionRepo()));

  void unlock(CurrentMember m) => add(Unlocked(m));
}

const CurrentMember _owner = CurrentMember(
  memberId: 'm1',
  displayName: 'Owner',
  roleKey: RoleKey.owner,
  permissions: <Permission>{Permission.settingsClinic},
);

Future<void> _pumpDialog(WidgetTester tester, LicenceView v, Locale locale) async {
  final GoRouter router = GoRouter(
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(body: GraceReminderDialog(view: v)),
      ),
    ],
  );
  await pumpApp(tester, router: router, locale: locale, size: const Size(1280, 800));
}

void main() {
  group('ReminderRule.due', () {
    test('a manager is reminded when ending soon or in grace, once a day', () {
      expect(
        ReminderRule.due(_ending(5), canManageClinic: true, lastReminded: null, today: _today),
        isTrue,
      );
      expect(
        ReminderRule.due(_grace(), canManageClinic: true, lastReminded: null, today: _today),
        isTrue,
      );
      expect(
        ReminderRule.due(
          _grace(),
          canManageClinic: true,
          lastReminded: _today.subtract(const Duration(days: 1)),
          today: _today,
        ),
        isTrue,
      );
      expect(
        ReminderRule.due(_grace(), canManageClinic: true, lastReminded: _today, today: _today),
        isFalse,
      );
    });

    test('nobody else is reminded, and nothing is shown when the licence is fine', () {
      expect(
        ReminderRule.due(_grace(), canManageClinic: false, lastReminded: null, today: _today),
        isFalse,
      );
      expect(
        ReminderRule.due(
          _view(state: LicenceState.active, strip: const NoStrip(), daysLeft: 90),
          canManageClinic: true,
          lastReminded: null,
          today: _today,
        ),
        isFalse,
      );
    });

    test('a receptionist gets no strip at all', () {
      expect(LicenceStripRule.pick(_grace(), canManageClinic: false), isA<NoStrip>());
      expect(LicenceStripRule.pick(_ending(5), canManageClinic: false), isA<NoStrip>());
    });

    test('until: the end of the licence, or the end of the grace days', () {
      expect(ReminderRule.until(_ending(5)), _today.add(const Duration(days: 5)));
      expect(ReminderRule.until(_grace()), DateTime.utc(2026, 11, 20));
    });
  });

  group('reminder dialog', () {
    testWidgets('ending in 5 days (English)', (WidgetTester tester) async {
      await _pumpDialog(tester, _ending(5), const Locale('en'));
      expect(find.text(LicenceStrings.reminderTitle.tr()), findsOneWidget);
      expect(find.textContaining('Nov'), findsOneWidget);
      expect(find.textContaining('5 days'), findsOneWidget);
      expect(find.text(LicenceStrings.reminderLater.tr()), findsOneWidget);
      expect(find.text(LicenceStrings.reminderRenew.tr()), findsOneWidget);
    });

    testWidgets('ending today has no "left" line', (WidgetTester tester) async {
      await _pumpDialog(tester, _ending(0), const Locale('en'));
      expect(find.textContaining('left.'), findsNothing);
    });

    testWidgets('in grace (Arabic): Western digits', (WidgetTester tester) async {
      await _pumpDialog(tester, _grace(), const Locale('ar', 'EG'));
      expect(find.text(LicenceStrings.reminderTitle.tr()), findsOneWidget);
      expect(find.textContaining('2026'), findsOneWidget);
      expect(find.textContaining(RegExp('[٠-٩]')), findsNothing);
    });
  });

  group('after unlock', () {
    Future<(_Session, _Check, _Mark, LicenceCubit)> pumpListener(
      WidgetTester tester,
      bool due,
    ) async {
      final _Session session = _Session();
      final _Check check = _Check(due);
      final _Mark mark = _Mark();
      final LicenceCubit cubit = LicenceCubit(watch: _Watch(_grace()), tick: _Tick())..start();
      final GoRouter router = GoRouter(
        routes: <RouteBase>[
          GoRoute(
            path: '/',
            builder: (_, _) => GraceReminderListener(
              check: check,
              mark: mark,
              today: () => _today,
              child: const Scaffold(body: Text('home')),
            ),
          ),
        ],
      );
      await pumpApp(
        tester,
        router: router,
        size: const Size(1280, 800),
        providers: <SingleChildWidget>[
          BlocProvider<SessionBloc>.value(value: session),
          BlocProvider<LicenceCubit>.value(value: cubit),
        ],
        settle: false,
      );
      await tester.pump();
      return (session, check, mark, cubit);
    }

    testWidgets('shows once and "later" remembers the day without renewing', (
      WidgetTester tester,
    ) async {
      final (_Session s, _Check check, _Mark mark, LicenceCubit cubit) = await pumpListener(
        tester,
        true,
      );
      s.unlock(_owner);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(LicenceStrings.reminderTitle.tr()), findsOneWidget);
      await tester.tap(find.text(LicenceStrings.reminderLater.tr()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(LicenceStrings.reminderTitle.tr()), findsNothing);
      expect(mark.marked, <MarkRemindedParams>[MarkRemindedParams(memberId: 'm1', today: _today)]);
      expect(check.calls, 1);
      await tester.runAsync(() async {
        await cubit.close();
        await s.close();
      });
    });

    testWidgets('nothing shows when the check says not due', (WidgetTester tester) async {
      final (_Session s, _Check check, _Mark mark, LicenceCubit cubit) = await pumpListener(
        tester,
        false,
      );
      s.unlock(_owner);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(LicenceStrings.reminderTitle.tr()), findsNothing);
      expect(mark.marked, isEmpty);
      await tester.runAsync(() async {
        await cubit.close();
        await s.close();
      });
    });
  });
}
