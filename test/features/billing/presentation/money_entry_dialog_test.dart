import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/single_child_widget.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/rules/money_rules.dart';
import 'package:synapse/features/billing/presentation/billing_factory.dart';
import 'package:synapse/features/billing/presentation/widgets/money_dialogs.dart';

import '../../../helpers/pump_app.dart';

/// QA fix B (F20, F12): the collect sheet says why before the amount is typed (cash with the day closed, a method
/// with no destination account), offers to open the day, and the owner is warned while others are blocked.
PaymentMethodEntity _method(String id, PaymentMethodKind kind, {String? dest}) =>
    PaymentMethodEntity(
      id: id,
      code: id,
      kind: kind,
      nameAr: '',
      nameEn: '',
      needsReference: false,
      sort: 0,
      isActive: true,
      destAccountId: dest,
    );

BillingFactory _factory({
  required bool Function() dayOpen,
  bool owner = false,
  VoidCallback? opened,
}) {
  return BillingFactory(
    createRecordVisitCubit: (_, _) => throw UnimplementedError(),
    createPatientMoneyCubit: (_, _) => throw UnimplementedError(),
    loadMoneySettings: () => throw UnimplementedError(),
    loadCurrency: () async => 'EGP',
    loadBookedItem: (_) async => null,
    printReceipt: (_, {copy = false}) async => true,
    printSlip: (_) async => true,
    isCashDayOpen: () async => dayOpen(),
    openCashDay: (_) async {
      opened?.call();
      return true;
    },
    isOwner: owner,
  );
}

Future<void> _open(WidgetTester tester, BillingFactory f, List<PaymentMethodEntity> methods) async {
  final GoRouter router = GoRouter(
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        builder: (BuildContext context, _) => Scaffold(
          body: Center(
            child: TextButton(
              key: const ValueKey<String>('open'),
              onPressed: () => showMoneyEntryDialog(
                context,
                title: 'Collect',
                currency: 'EGP',
                methods: methods,
                open: const <OpenInvoice>[],
                creditMinor: 0,
                initialMinor: 10000,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ],
  );
  await pumpApp(
    tester,
    router: router,
    settle: false,
    providers: <SingleChildWidget>[RepositoryProvider<BillingFactory>.value(value: f)],
  );
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.byKey(const ValueKey<String>('open')));
  for (int i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

void main() {
  testWidgets(
    'cash with the day closed: the reason shows, Save is off, "open the day" then Save works',
    (WidgetTester tester) async {
      bool open = false;
      await _open(
        tester,
        _factory(dayOpen: () => open, opened: () => open = true),
        <PaymentMethodEntity>[_method('cash', PaymentMethodKind.cash)],
      );
      expect(find.byKey(const ValueKey<String>('entry_day_closed')), findsOneWidget);
      final AppButton save = tester.widget<AppButton>(
        find.byKey(const ValueKey<String>('entry_confirm')),
      );
      expect(save.onPressed, isNull);
      await tester.tap(find.byKey(const ValueKey<String>('entry_open_day')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey<String>('entry_day_closed')), findsNothing);
      final AppButton again = tester.widget<AppButton>(
        find.byKey(const ValueKey<String>('entry_confirm')),
      );
      expect(again.onPressed, isNotNull);
    },
  );

  testWidgets('a method with no destination: the owner is warned, anyone else is blocked', (
    WidgetTester tester,
  ) async {
    final List<PaymentMethodEntity> m = <PaymentMethodEntity>[
      _method('card', PaymentMethodKind.card),
    ];
    await _open(tester, _factory(dayOpen: () => true), m);
    expect(find.byKey(const ValueKey<String>('entry_no_destination')), findsOneWidget);
    expect(
      tester.widget<AppButton>(find.byKey(const ValueKey<String>('entry_confirm'))).onPressed,
      isNull,
    );
  });

  testWidgets('the owner can still take it (a warning only)', (WidgetTester tester) async {
    await _open(tester, _factory(dayOpen: () => true, owner: true), <PaymentMethodEntity>[
      _method('card', PaymentMethodKind.card),
    ]);
    expect(find.byKey(const ValueKey<String>('entry_no_destination')), findsOneWidget);
    expect(
      tester.widget<AppButton>(find.byKey(const ValueKey<String>('entry_confirm'))).onPressed,
      isNotNull,
    );
  });

  testWidgets('a method with a destination shows no warning', (WidgetTester tester) async {
    await _open(tester, _factory(dayOpen: () => true), <PaymentMethodEntity>[
      _method('card', PaymentMethodKind.card, dest: 'acc1'),
    ]);
    expect(find.byKey(const ValueKey<String>('entry_no_destination')), findsNothing);
  });
}
