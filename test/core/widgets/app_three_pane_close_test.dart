import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/widgets/app_three_pane.dart';

import '../../helpers/pump_app.dart';

/// The Inbox frame with the person (chat details) overlay open; [open] tells whether it still is.
class _Host extends StatefulWidget {
  const _Host({required this.open});

  final ValueNotifier<bool> open;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: widget.open,
      builder: (BuildContext context, bool open, _) => AppThreePane(
        list: const SizedBox.expand(),
        thread: (BuildContext context, AppPaneLayout layout) => const SizedBox.expand(),
        person: const Center(child: Text('Person details', key: ValueKey<String>('person'))),
        showThread: true,
        personOpen: open,
        onClosePerson: () => widget.open.value = false,
      ),
    );
  }
}

void main() {
  for (final (Locale locale, String tooltip) in const <(Locale, String)>[
    (Locale('en'), 'Close'),
    (Locale('ar'), 'إغلاق'),
  ]) {
    for (final Size size in const <Size>[Size(1400, 800), Size(800, 700)]) {
      testWidgets('the X closes the chat details (${locale.languageCode}, ${size.width})', (
        WidgetTester tester,
      ) async {
        final ValueNotifier<bool> open = ValueNotifier<bool>(true);
        addTearDown(open.dispose);
        await pumpTranslatedComponent(
          tester,
          _Host(open: open),
          locale: locale,
          size: size,
        );
        expect(find.byKey(const ValueKey<String>('person')), findsOneWidget);

        final Finder x = find.byKey(AppThreePane.closePersonKey);
        expect(x, findsOneWidget);
        expect(find.byTooltip(tooltip), findsOneWidget);
        // A 44 px target at least (the 40 px button and its focus margin).
        final Size target = tester.getSize(x);
        expect(target.width, greaterThanOrEqualTo(44));
        expect(target.height, greaterThanOrEqualTo(44));

        await tester.tap(x);
        await tester.pumpAndSettle();
        expect(open.value, isFalse);
        expect(find.byKey(const ValueKey<String>('person')), findsNothing);
      });
    }
  }

  testWidgets('Esc closes the chat details as soon as they open', (WidgetTester tester) async {
    final ValueNotifier<bool> open = ValueNotifier<bool>(true);
    addTearDown(open.dispose);
    await pumpTranslatedComponent(tester, _Host(open: open), size: const Size(1400, 800));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(open.value, isFalse);
  });
}
