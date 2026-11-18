import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/desk/presentation/widgets/call_dialog.dart';

import '../../../helpers/pump_app.dart';
import '../domain/desk_fixtures.dart';

void main() {
  Future<List<CallOutcome>> open(
    WidgetTester tester, {
    String? phone = '+201001234567',
    int? start = 600,
    bool canCancel = true,
    bool canChangeTime = true,
  }) async {
    final List<CallOutcome> got = <CallOutcome>[];
    await pumpComponent(
      tester,
      CallDialog(
        appointment: appt('a1', start: start, name: 'Mona', phone: phone),
        canCancel: canCancel,
        canChangeTime: canChangeTime,
        onOutcome: got.add,
      ),
      size: const Size(800, 700),
    );
    return got;
  }

  testWidgets('shows the number large and copies it on a tap', (WidgetTester tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (
      MethodCall call,
    ) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
      }
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await open(tester);
    expect(find.text('+201001234567'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('call_phone')));
    await tester.pump();
    expect(copied, '+201001234567');
  });

  testWidgets('each outcome button reports its outcome', (WidgetTester tester) async {
    final List<CallOutcome> got = await open(tester);
    for (final String key in <String>[
      'call_coming',
      'call_no_answer',
      'call_change',
      'call_cancel',
      'call_open_file',
    ]) {
      await tester.tap(find.byKey(ValueKey<String>(key)));
    }
    expect(got, <CallOutcome>[
      CallOutcome.coming,
      CallOutcome.noAnswer,
      CallOutcome.changeTime,
      CallOutcome.cancel,
      CallOutcome.openFile,
    ]);
  });

  testWidgets('no phone saved says so; a booking without a time cannot change time', (
    WidgetTester tester,
  ) async {
    await open(tester, phone: null, start: null);
    expect(find.byKey(const ValueKey<String>('call_no_phone')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('call_phone')), findsNothing);
    expect(find.byKey(const ValueKey<String>('call_change')), findsNothing);
    expect(find.byKey(const ValueKey<String>('call_cancel')), findsOneWidget);
  });

  testWidgets('buttons the member may not use are hidden', (WidgetTester tester) async {
    await open(tester, canCancel: false, canChangeTime: false);
    expect(find.byKey(const ValueKey<String>('call_change')), findsNothing);
    expect(find.byKey(const ValueKey<String>('call_cancel')), findsNothing);
    expect(find.byKey(const ValueKey<String>('call_coming')), findsOneWidget);
  });
}
