import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/rules/money_rules.dart';
import 'package:synapse/features/billing/presentation/billing_factory.dart';
import 'package:synapse/features/billing/presentation/widgets/money_dialogs.dart';

import '../../../helpers/pump_app.dart';

/// QA2 F73: the collect sheet's "open the day" shortcut ran with the DIALOG's context, which sits on the root
/// navigator outside the shell's providers, so reading the cash factory failed and nothing happened. The factory
/// here is provided only INSIDE the page (like the shell), and the open-day callback reads it from the context it
/// is given, exactly as the real `showOpenDayDialog` does.
void main() {
  testWidgets('"open the day" in the collect sheet reaches the cash factory and opens the day', (
    WidgetTester tester,
  ) async {
    bool day = false;
    bool sawProviders = false;
    final BillingFactory f = BillingFactory(
      createRecordVisitCubit: (_, _) => throw UnimplementedError(),
      createPatientMoneyCubit: (_, _) => throw UnimplementedError(),
      loadMoneySettings: () => throw UnimplementedError(),
      loadCurrency: () async => 'EGP',
      loadBookedItem: (_) async => null,
      printReceipt: (_, {copy = false}) async => true,
      printSlip: (_) async => true,
      isCashDayOpen: () async => day,
      openCashDay: (BuildContext ctx) async {
        sawProviders = readBillingFactory(ctx) != null;
        day = sawProviders;
        return day;
      },
    );
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext context, _) => RepositoryProvider<BillingFactory>.value(
            value: f,
            child: Builder(
              builder: (BuildContext inner) => Scaffold(
                body: TextButton(
                  key: const ValueKey<String>('open'),
                  onPressed: () => showMoneyEntryDialog(
                    inner,
                    title: 'Collect',
                    currency: 'EGP',
                    methods: <PaymentMethodEntity>[
                      const PaymentMethodEntity(
                        id: 'cash',
                        code: 'cash',
                        kind: PaymentMethodKind.cash,
                        nameAr: '',
                        nameEn: '',
                        needsReference: false,
                        sort: 0,
                        isActive: true,
                      ),
                    ],
                    open: const <OpenInvoice>[],
                    creditMinor: 0,
                    initialMinor: 10000,
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router, settle: false);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey<String>('open')));
    for (int i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(find.byKey(const ValueKey<String>('entry_day_closed')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('entry_open_day')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      sawProviders,
      isTrue,
      reason: 'the shortcut must run with a context under the providers',
    );
    expect(find.byKey(const ValueKey<String>('entry_day_closed')), findsNothing);
  });
}
