import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/call_items/domain/call_grouping.dart';
import 'package:synapse/features/call_items/domain/call_item.dart';
import 'package:synapse/features/call_items/presentation/call_item_text.dart';
import 'package:synapse/features/call_items/presentation/widgets/call_group_tile.dart';

import '../../helpers/pump_app.dart';

/// One patient's row on the call list (specs/011 US3, ui-contract "Call list"): the outcomes, the
/// count of no-answers then "Could not reach", Wrong number after a confirmation, and WhatsApp only
/// with the clinic's number.
void main() {
  CallGroup group({int noAnswers = 0}) => CallGrouping.group(<CallItem>[
    CallItem(
      id: 'i1',
      branchId: 'br-1',
      appointment: const AppointmentEntity(
        id: 'a1',
        branchId: 'br-1',
        doctorId: 'doc-mona',
        contactId: 'c-1',
        kind: AppointmentKind.newVisit,
        source: AppointmentSource.desk,
        date: '2026-11-24',
        status: AppointmentStatus.booked,
        startsMin: 600,
        patientName: 'Sara',
        patientPhone: '+201001234567',
      ),
      date: '2026-11-24',
      change: CallChange.substitute,
      createdAt: DateTime.utc(2026, 11, 20),
      doctorName: 'Dr Hany',
      newDoctorName: 'Dr Mona',
      absenceId: 'abs-1',
      groupKey: 'abs-1|c-1',
      oldPriceMinor: 30000,
      newPriceMinor: 35000,
      tries: <CallTry>[
        for (int i = 0; i < noAnswers; i++)
          CallTry(outcome: 'no_answer', at: DateTime.utc(2026, 11, 20, 8 + i)),
      ],
    ),
  ]).single;

  Future<void> pump(WidgetTester tester, CallGroup g, List<CallMark> marks, {bool wa = false}) =>
      pumpApp(
        tester,
        router: GoRouter(
          routes: <RouteBase>[
            GoRoute(
              path: '/',
              builder: (BuildContext context, GoRouterState state) => Padding(
                padding: const EdgeInsets.all(24),
                child: CallGroupTile(
                  group: g,
                  words: callWords(context),
                  whatsapp: wa,
                  onMark: marks.add,
                ),
              ),
            ),
          ],
        ),
      );

  const String k = 'abs-1|c-1';

  testWidgets('Told and No answer mark the call; no WhatsApp without the clinic number', (
    WidgetTester tester,
  ) async {
    final List<CallMark> marks = <CallMark>[];
    await pump(tester, group(), marks);
    expect(find.byKey(const ValueKey<String>('call_group_price_$k')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('call_group_script_$k')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('call_group_whatsapp_$k')), findsNothing);
    await tester.tap(find.byKey(const ValueKey<String>('call_group_no_answer_$k')));
    await tester.tap(find.byKey(const ValueKey<String>('call_group_told_$k')));
    expect(marks, <CallMark>[CallMark.noAnswer, CallMark.told]);
  });

  testWidgets('after three no-answers the row offers Could not reach; WhatsApp with the number', (
    WidgetTester tester,
  ) async {
    final List<CallMark> marks = <CallMark>[];
    await pump(tester, group(noAnswers: 3), marks, wa: true);
    expect(find.byKey(const ValueKey<String>('call_group_no_answer_$k')), findsNothing);
    expect(find.byKey(const ValueKey<String>('call_group_whatsapp_$k')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('call_group_unreached_$k')));
    expect(marks, <CallMark>[CallMark.couldNotReach]);
  });

  testWidgets('Wrong number asks first', (WidgetTester tester) async {
    final List<CallMark> marks = <CallMark>[];
    await pump(tester, group(), marks);
    await tester.tap(find.byKey(const ValueKey<String>('call_group_wrong_$k')));
    await tester.pumpAndSettle();
    expect(marks, isEmpty);
    await tester.tap(find.text('Yes, wrong number'));
    await tester.pumpAndSettle();
    expect(marks, <CallMark>[CallMark.wrongNumber]);
  });
}
