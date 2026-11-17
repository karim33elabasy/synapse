import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/rules/period_capacity.dart';
import 'package:synapse/features/booking/presentation/widgets/period_list.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';

import '../../../../helpers/pump_app.dart';

const PeriodEntity _p = PeriodEntity(
  id: 'p1',
  scheduleId: 's1',
  doctorId: 'd1',
  branchId: 'b1',
  weekday: 1,
  startsMin: 540,
  endsMin: 720,
);

void main() {
  Future<int> pumpWith(WidgetTester tester, BookDecision? d) async {
    int taps = 0;
    await pumpComponent(
      tester,
      PeriodList(
        periods: const <PeriodDay>[PeriodDay(period: _p, appointments: <AppointmentEntity>[])],
        max: 2,
        selectedId: 'p1',
        decision: d,
        onChoose: (_) {},
        onAddExtra: () => taps++,
        clock: (int m) => '$m',
      ),
    );
    return taps;
  }

  const ValueKey<String> add = ValueKey<String>('book_add_extra');
  const ValueKey<String> ask = ValueKey<String>('book_ask_approval');

  testWidgets('fullCanOverbook offers Add extra', (WidgetTester tester) async {
    await pumpWith(tester, BookDecision.fullCanOverbook);
    expect(find.byKey(add), findsOneWidget);
    expect(find.byKey(ask), findsNothing);
  });

  testWidgets('fullNeedsApproval offers Ask approval and it is tappable', (
    WidgetTester tester,
  ) async {
    await pumpWith(tester, BookDecision.fullNeedsApproval);
    expect(find.byKey(ask), findsOneWidget);
    expect(find.byKey(add), findsNothing);
    expect(tester.widget<AppButton>(find.byKey(ask)).onPressed, isNotNull);
  });

  testWidgets('fullOverbookOff and overMaxReached offer no action', (WidgetTester tester) async {
    for (final BookDecision d in <BookDecision>[
      BookDecision.fullOverbookOff,
      BookDecision.overMaxReached,
    ]) {
      await pumpWith(tester, d);
      expect(find.byKey(add), findsNothing, reason: d.name);
      expect(find.byKey(ask), findsNothing, reason: d.name);
    }
  });

  testWidgets('ok shows nothing extra', (WidgetTester tester) async {
    await pumpWith(tester, BookDecision.ok);
    expect(find.byKey(add), findsNothing);
    expect(find.byKey(ask), findsNothing);
  });
}
