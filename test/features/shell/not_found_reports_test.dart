import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/features/shell/presentation/not_found_screen.dart';

import '../../helpers/pump_app.dart';

/// F54: an unknown report address offers "Open Reports" beside Back.
void main() {
  testWidgets('the not-found page of a report address opens the Reports hub', (
    WidgetTester tester,
  ) async {
    final GoRouter router = GoRouter(
      initialLocation: '/reports/nope',
      routes: <RouteBase>[
        GoRoute(
          path: '/reports/:id',
          builder: (_, _) => const Material(child: NotFoundScreen(inReports: true)),
        ),
        GoRoute(
          path: AppRoutes.reports,
          builder: (_, _) => const Material(child: Text('REPORTS HUB')),
        ),
        GoRoute(path: AppRoutes.patients, builder: (_, _) => const Text('PATIENTS')),
      ],
    );
    await pumpApp(tester, router: router);
    expect(find.byKey(const ValueKey<String>('not_found_back')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('not_found_reports')));
    await tester.pumpAndSettle();
    expect(find.text('REPORTS HUB'), findsOneWidget);
  });

  testWidgets('any other not-found page has only Back', (WidgetTester tester) async {
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => const Material(child: NotFoundScreen()),
        ),
      ],
    );
    await pumpApp(tester, router: router);
    expect(find.byKey(const ValueKey<String>('not_found_reports')), findsNothing);
    expect(find.byKey(const ValueKey<String>('not_found_back')), findsOneWidget);
  });

  test('every address under /reports counts as a Reports address', () {
    expect(NotFoundScreen.isReportsPath('/reports/no/such/page'), isTrue);
    expect(NotFoundScreen.isReportsPath('/reports'), isTrue);
    expect(NotFoundScreen.isReportsPath('/reportsx'), isFalse);
    expect(NotFoundScreen.isReportsPath('/patients'), isFalse);
  });
}
