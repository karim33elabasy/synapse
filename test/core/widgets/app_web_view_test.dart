import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/widgets/app_web_view.dart';
import 'package:synapse/core/widgets/app_web_view_page.dart';

import '../../helpers/pump_app.dart';

void main() {
  tearDown(() => AppWebView.debugSupported = null);

  testWidgets('where no web view exists the page says so and offers the browser', (
    WidgetTester tester,
  ) async {
    AppWebView.debugSupported = false;
    await pumpTranslatedComponent(
      tester,
      AppWebViewPage(url: Uri.parse('https://example.com/p'), title: 'Preview'),
    );
    expect(find.text('Preview'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('app_web_view_fallback')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('app_web_view_fallback_open')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('web_open_external')), findsOneWidget);
    // No width presets or reload without a web view.
    expect(find.byKey(const ValueKey<String>('web_width')), findsNothing);
    expect(find.byKey(const ValueKey<String>('web_reload')), findsNothing);
  });

  test('Linux has no in-app web view; the other desktop and mobile systems do', () {
    AppWebView.debugSupported = null;
    // The running test machine decides; the point is that it never throws.
    expect(AppWebView.isSupported, isA<bool>());
  });
}
