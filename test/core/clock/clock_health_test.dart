import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/clock/clock_app_strip.dart';
import 'package:synapse/core/clock/clock_health.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/failure_mapper.dart';
import 'package:synapse/core/licence/data/licence_write_guard.dart';
import 'package:synapse/core/licence/domain/trusted_clock.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/trusted_clock_service.dart';

import '../../helpers/pump_app.dart';

class _Store implements LicenceClockStore {
  ClockSnapshot snap = const ClockSnapshot();
  @override
  Future<ClockSnapshot> load() async => snap;
  @override
  Future<void> save(ClockSnapshot snapshot) async => snap = snapshot;
}

class _Pc implements ClockService {
  DateTime at = DateTime.utc(2026, 11, 27, 9);
  @override
  DateTime now() => at;
}

/// Review D item 23: one trusted clock for every stamp, and sensitive saves wait while the PC clock is wrong.
void main() {
  late _Pc pc;
  late TrustedClock trusted;
  late TrustedClockService service;
  late LicenceWriteGuard guard;
  late ClockHealth health;
  int rechecks = 0;

  setUp(() async {
    pc = _Pc();
    trusted = TrustedClock(pcNow: pc.now, store: _Store(), runElapsed: () => Duration.zero);
    await trusted.load();
    service = TrustedClockService(pc: pc)..attach(trusted);
    guard = LicenceWriteGuard();
    rechecks = 0;
    health = ClockHealth(clock: trusted, guard: guard, recheck: () async => rechecks++);
  });

  tearDown(() => health.dispose());

  test('records are stamped with the trusted time, not the raw PC clock', () async {
    await trusted.recordContact(DateTime.utc(2026, 11, 27, 11));
    expect(service.pcNow(), DateTime.utc(2026, 11, 27, 9));
    expect(service.now(), DateTime.utc(2026, 11, 27, 11));
    pc.at = DateTime.utc(2026, 11, 20);
    expect(
      service.now(),
      DateTime.utc(2026, 11, 27, 11),
      reason: 'a clock set back does not move stamps back',
    );
  });

  test('a wrong clock pauses money, cash, approvals and the queue; booking goes on', () async {
    await trusted.recordContact(pc.at.add(const Duration(minutes: 30)));
    expect(health.evaluate(), const ClockCheck(ClockStatus.behind, 30));
    for (final String t in <String>[
      Tables.payments,
      Tables.invoices,
      Tables.cashDays,
      Tables.cashDayClosings,
      Tables.approvals,
      Tables.queueTickets,
      Tables.expenses,
    ]) {
      expect(() => guard.check(t), throwsA(isA<ClockWrongException>()), reason: t);
    }
    expect(() => guard.check(Tables.appointments), returnsNormally);
    expect(() => guard.check(Tables.contacts), returnsNormally);
    expect(
      FailureMapper.map(const ClockWrongException(), StackTrace.empty),
      isA<ClockWrongFailure>(),
    );

    // Fixed and confirmed by the server: the saves come back.
    pc.at = pc.at.add(const Duration(minutes: 30));
    await trusted.recordContact(pc.at);
    expect(health.evaluate(), ClockCheck.fine);
    expect(() => guard.check(Tables.payments), returnsNormally);
  });

  test('"check again" asks the server and reads the state again', () async {
    await health.checkAgain();
    expect(rechecks, 1);
  });

  testWidgets('the banner says how far off the clock is and offers the time settings', (
    WidgetTester tester,
  ) async {
    await trusted.recordContact(pc.at.subtract(const Duration(minutes: 12)));
    health.evaluate();
    bool opened = false;
    await pumpTranslatedComponent(
      tester,
      ClockAppStrip(health: health, openSettings: () async => opened = true),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('clock_strip')), findsOneWidget);
    expect(find.textContaining('12'), findsWidgets);
    await tester.tap(find.text('Open time settings'));
    await tester.pumpAndSettle();
    expect(opened, isTrue);
    expect(rechecks, 1);
  });

  testWidgets('no banner while the clock is right', (WidgetTester tester) async {
    await pumpComponent(tester, ClockAppStrip(health: health, openSettings: () async {}));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('clock_strip')), findsNothing);
  });
}
