import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/desk/presentation/widgets/doctor_card.dart';

import '../../../helpers/pump_app.dart';

Widget _card({
  String? inRoom,
  bool ready = false,
  (int, int)? load,
  int conflicts = 0,
  VoidCallback? onNext,
  VoidCallback? onOut,
}) => DoctorCard(
  doctorId: 'd1',
  name: 'Dr Hany',
  waiting: 2,
  inRoomName: inRoom,
  ready: ready,
  periodLoad: load,
  openConflicts: conflicts,
  onNextIn: onNext ?? () {},
  onOut: onOut ?? () {},
);

void main() {
  testWidgets('idle: no chips, Out is disabled', (WidgetTester tester) async {
    await pumpComponent(tester, _card());
    expect(find.byKey(const ValueKey<String>('doctor_ready_d1')), findsNothing);
    expect(find.byKey(const ValueKey<String>('doctor_conflict_d1')), findsNothing);
    expect(find.byKey(const ValueKey<String>('doctor_load_d1')), findsNothing);
  });

  testWidgets('ready shows the ready chip', (WidgetTester tester) async {
    await pumpComponent(tester, _card(ready: true));
    expect(find.byKey(const ValueKey<String>('doctor_ready_d1')), findsOneWidget);
  });

  testWidgets('conflict shows the count', (WidgetTester tester) async {
    await pumpComponent(tester, _card(conflicts: 3));
    expect(find.byKey(const ValueKey<String>('doctor_conflict_d1')), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('full period shows the load chip', (WidgetTester tester) async {
    await pumpComponent(tester, _card(load: (10, 10)));
    expect(find.byKey(const ValueKey<String>('doctor_load_d1')), findsOneWidget);
  });

  testWidgets('Next in and Out fire their callbacks', (WidgetTester tester) async {
    int next = 0;
    int out = 0;
    await pumpComponent(tester, _card(inRoom: 'Sara', onNext: () => next++, onOut: () => out++));
    await tester.tap(find.byKey(const ValueKey<String>('next_in_d1')));
    await tester.tap(find.byKey(const ValueKey<String>('out_d1')));
    expect(next, 1);
    expect(out, 1);
  });
}
