import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/features/instalments/data/instalments_datasource.dart';
import 'package:synapse/features/instalments/presentation/instalment_widgets.dart';
import 'package:synapse/features/instalments/presentation/instalments_factory.dart';

import '../../helpers/pump_app.dart';
import '../../helpers/test_database.dart';

/// QA2 F46: saving an instalment plan on a treatment plan keeps it Proposed unless "The patient agreed" is ticked.
void main() {
  Future<int> run(WidgetTester tester, {required bool tick}) async {
    final TestDatabase t = (await tester.runAsync(TestDatabase.open))!;
    addTearDown(() => t.dispose());
    await tester.runAsync(
      () => t.db.writeTransaction(
        (DbTransaction tx) => tx.executeLocal(
          'INSERT INTO organizations (id, name, currency) VALUES (?, ?, ?)',
          <Object?>['org', 'Clinic', 'EGP'],
        ),
      ),
    );
    int accepted = 0;
    final InstalmentsFactory f = InstalmentsFactory(
      data: InstalmentsDatasource(db: t.db, identity: const TemporaryIdentity(), clock: t.clock),
      currency: () async => 'EGP',
      today: () => DateTime.utc(2026, 11, 11),
      canSee: true,
      canEdit: true,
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
              child: Builder(
                builder: (BuildContext context) => TextButton(
                  key: const ValueKey<String>('go'),
                  onPressed: () => editInstalments(
                    context,
                    f,
                    contactId: 'c1',
                    planId: 'plan1',
                    planEstimateMinor: 600000,
                    onAgreed: () async => accepted++,
                  ),
                  child: const Text('go'),
                ),
              ),
            ),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router, size: const Size(1000, 2400), settle: false);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey<String>('go')));
    for (int i = 0; i < 8; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.tap(find.byKey(const ValueKey<String>('instalment_split')));
    await tester.pump(const Duration(milliseconds: 300));
    if (tick) {
      await tester.ensureVisible(find.text('The patient agreed to this plan'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('The patient agreed to this plan'));
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.tap(find.byKey(const ValueKey<String>('instalment_save')));
    for (int i = 0; i < 8; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 200));
    }
    final List<DbRow> saved = (await tester.runAsync(
      () => t.db.getAll('SELECT 1 FROM payment_schedules'),
    ))!;
    expect(saved.length, 1, reason: 'the plan is saved either way');
    return accepted;
  }

  testWidgets('saving does not accept the plan by itself', (WidgetTester tester) async {
    expect(await run(tester, tick: false), 0);
  });

  testWidgets('"The patient agreed" accepts it in the same step', (WidgetTester tester) async {
    expect(await run(tester, tick: true), 1);
  });
}
