import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/features/instalments/data/instalments_datasource.dart';
import 'package:synapse/features/instalments/presentation/instalment_widgets.dart';
import 'package:synapse/features/instalments/presentation/instalments_factory.dart';

import '../../helpers/pump_app.dart';
import '../../helpers/test_database.dart';

/// QA2 F48: a plan with no invoice leaves the balance at "nothing owed", and the money card says what the plan asks for
/// (the same figure as Reports > Instalments due).
void main() {
  testWidgets('the money card says how much is due on the instalment plan', (
    WidgetTester tester,
  ) async {
    final TestDatabase t = (await tester.runAsync(TestDatabase.open))!;
    addTearDown(() => t.dispose());
    await tester.runAsync(
      () => t.db.writeTransaction((DbTransaction tx) async {
        await tx.executeLocal(
          'INSERT INTO organizations (id, name, currency) VALUES (?, ?, ?)',
          <Object?>['org', 'Clinic', 'EGP'],
        );
        await tx.insert('payment_schedules', <String, Object?>{
          'contact_id': 'c1',
          'branch_id': 'b',
          'treatment_plan_id': 'plan1',
          'total_minor': 400000,
          'currency': 'EGP',
          'status': 'active',
          'instalments': jsonEncode(<Map<String, Object?>>[
            <String, Object?>{'seq': 0, 'due_on': '2026-11-10', 'amount_minor': 200000},
            <String, Object?>{'seq': 1, 'due_on': '2026-12-10', 'amount_minor': 200000},
          ]),
        });
      }),
    );
    final InstalmentsFactory f = InstalmentsFactory(
      data: InstalmentsDatasource(db: t.db, identity: const TemporaryIdentity(), clock: t.clock),
      currency: () async => 'EGP',
      today: () => DateTime.utc(2026, 11, 11),
      canSee: true,
      canEdit: false,
      canCollect: false,
      collect:
          (
            BuildContext c, {
            required String contactId,
            String? invoiceId,
            int? amountMinor,
            String? scheduleId,
            int? scheduleSeq,
            DateTime? dueOn,
          }) async => false,
      openInvoices: (_) async => const <SplittableInvoice>[],
    );
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: RepositoryProvider<InstalmentsFactory>.value(
              value: f,
              child: InstalmentPlanDueLine(contactId: 'c1', currency: CurrencyCode.of('EGP')),
            ),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router, settle: false);
    for (int i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const ValueKey<String>('money_plan_due')), findsOneWidget);
    expect(find.textContaining('2,000.00'), findsOneWidget);
  });
}
