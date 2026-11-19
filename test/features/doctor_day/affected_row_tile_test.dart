import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_decision.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/affected_row_tile.dart';

import '../../helpers/pump_app.dart';

/// The row of the absence screen (specs/011 US2): where it stands, its choice, the price change,
/// the box for "Same for all" and the choice button.
Future<void> _pump(WidgetTester tester, Widget tile) => pumpApp(
  tester,
  router: GoRouter(
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        builder: (BuildContext context, GoRouterState state) =>
            Padding(padding: const EdgeInsets.all(24), child: tile),
      ),
    ],
  ),
);

void main() {
  testWidgets('an undecided row can be selected and offers a choice', (WidgetTester tester) async {
    bool chose = false;
    bool? picked;
    await _pump(
      tester,
      AffectedRowTile(
        row: AffectedRow.fake(id: 'a1'),
        onSelect: (bool v) => picked = v,
        onChoose: () => chose = true,
      ),
    );
    final AppStatusChip state = tester.widget(
      find.byKey(const ValueKey<String>('affected_state_a1')),
    );
    expect(state.tone, AppTone.warning);
    await tester.tap(find.byKey(const ValueKey<String>('affected_select_a1')));
    expect(picked, isTrue);
    await tester.tap(find.byKey(const ValueKey<String>('affected_choose_a1')));
    expect(chose, isTrue);
  });

  testWidgets('a decided row shows its choice and the new price; it cannot be selected', (
    WidgetTester tester,
  ) async {
    const AbsenceDecision d = AbsenceDecision(
      id: 'd0',
      absenceId: 'abs-1',
      branchId: 'br-1',
      appointmentId: 'a2',
      contactId: 'c-1',
      kind: AbsenceChoiceKind.substitute,
      substituteDoctorId: 'mona',
      oldPriceMinor: 30000,
      newPriceMinor: 35000,
    );
    await _pump(
      tester,
      AffectedRowTile(
        row: AffectedRow.fake(id: 'a2').copyWith(decision: d),
        doctorNames: const <String, String>{'mona': 'Dr Mona'},
        onChoose: () {},
      ),
    );
    final AppStatusChip state = tester.widget(
      find.byKey(const ValueKey<String>('affected_state_a2')),
    );
    expect(state.tone, AppTone.primary);
    expect(find.byKey(const ValueKey<String>('affected_select_a2')), findsNothing);
    // State chip, price chip.
    expect(find.byType(AppStatusChip), findsNWidgets(2));
  });

  testWidgets('a told row offers no change', (WidgetTester tester) async {
    await _pump(
      tester,
      AffectedRowTile(
        row: AffectedRow.fake(id: 'a3').copyWith(decision: AbsenceDecision.fake(), told: true),
        onChoose: () {},
      ),
    );
    final AppStatusChip state = tester.widget(
      find.byKey(const ValueKey<String>('affected_state_a3')),
    );
    expect(state.tone, AppTone.success);
    expect(find.byKey(const ValueKey<String>('affected_choose_a3')), findsNothing);
  });
}
