import 'package:dartz/dartz.dart' show Either, Right, Unit, unit;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/inbox/presentation/widgets/manual_send_dialog.dart';

import '../../../helpers/pump_app.dart';

// Review A item 14: "Did the message go?" has three honest answers; "Couldn't send" says nothing
// about the number (it never marks it "no WhatsApp").
void main() {
  testWidgets('"Couldn\'t send" finishes the message as not sent, not as "no WhatsApp"', (
    WidgetTester tester,
  ) async {
    final List<({bool sent, bool notSent})> calls = <({bool sent, bool notSent})>[];
    Future<Either<Failure, Unit>> finish(
      String id, {
      required bool sent,
      bool notSent = false,
    }) async {
      calls.add((sent: sent, notSent: notSent));
      return const Right<Failure, Unit>(unit);
    }

    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext _, GoRouterState _) => Material(
            child: Builder(
              builder: (BuildContext context) => TextButton(
                onPressed: () => showManualDidSendDialog(context, messageId: 'm1', finish: finish),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router, settle: false);
    await tester.tap(find.text('open'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey<String>('manual_sent')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('manual_no_whatsapp')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('manual_not_sent')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(calls, <({bool sent, bool notSent})>[(sent: false, notSent: true)]);
  });
}
