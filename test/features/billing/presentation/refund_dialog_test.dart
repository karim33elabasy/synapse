import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/presentation/widgets/money_dialogs.dart';

import '../../../helpers/pump_app.dart';

PaymentMethodEntity _m(String id, PaymentMethodKind kind) => PaymentMethodEntity(
  id: id,
  code: id,
  kind: kind,
  nameAr: '',
  nameEn: id,
  needsReference: false,
  sort: 0,
  isActive: true,
);

/// QA2 F58 (a cash refund above the open day's drawer is blocked and says what the drawer holds, with another account
/// offered) and F57 (the sheet says a refund to the patient re-opens the invoice and the credit covers it).
void main() {
  Future<void> open(WidgetTester tester, {int? drawer, int credit = 0}) async {
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext context, _) => Scaffold(
            body: TextButton(
              key: const ValueKey<String>('open'),
              onPressed: () => showRefundDialog(
                context,
                currency: 'EGP',
                maxMinor: 30000,
                methods: <PaymentMethodEntity>[
                  _m('cash', PaymentMethodKind.cash),
                  _m('bank', PaymentMethodKind.card),
                ],
                defaultMethodId: 'cash',
                canGoToCredit: true,
                drawerMinor: drawer,
                creditMinor: credit,
              ),
              child: const Text('open'),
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
  }

  testWidgets(
    'cash above the drawer is blocked with the drawer amount; another account unblocks it',
    (WidgetTester tester) async {
      await open(tester, drawer: 10000);
      expect(find.byKey(const ValueKey<String>('refund_over_drawer')), findsOneWidget);
      expect(find.textContaining('100.00'), findsWidgets);
      expect(
        tester.widget<AppButton>(find.byKey(const ValueKey<String>('refund_confirm'))).onPressed,
        isNull,
      );
      await tester.tap(find.byKey(const ValueKey<String>('refund_other_account')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey<String>('refund_over_drawer')), findsNothing);
      expect(
        tester.widget<AppButton>(find.byKey(const ValueKey<String>('refund_confirm'))).onPressed,
        isNotNull,
      );
    },
  );

  testWidgets('a drawer that holds enough does not block', (WidgetTester tester) async {
    await open(tester, drawer: 50000);
    expect(find.byKey(const ValueKey<String>('refund_over_drawer')), findsNothing);
  });

  testWidgets('a refund that the patient credit will cover says so before confirming', (
    WidgetTester tester,
  ) async {
    await open(tester, credit: 170000);
    expect(find.byKey(const ValueKey<String>('refund_credit_note')), findsOneWidget);
  });
}
