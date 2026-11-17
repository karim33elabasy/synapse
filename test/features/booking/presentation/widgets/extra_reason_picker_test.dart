import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/features/booking/presentation/widgets/extra_reason_picker.dart';

import '../../../../helpers/pump_app.dart';

void main() {
  group('extraReasonValid', () {
    test('a listed code is enough unless it is other', () {
      for (final String c in <String>['vip', 'emergency', 'doctor_asked', 'follow_up']) {
        expect(extraReasonValid(c, ''), isTrue, reason: c);
      }
    });

    test('other needs text', () {
      expect(extraReasonValid('other', ''), isFalse);
      expect(extraReasonValid('other', '   '), isFalse);
      expect(extraReasonValid('other', 'Sent by the director'), isTrue);
    });

    test('200 characters pass, 201 are refused', () {
      expect(extraReasonValid('other', 'a' * 200), isTrue);
      expect(extraReasonValid('other', 'a' * 201), isFalse);
      expect(extraReasonValid('vip', 'a' * 201), isFalse);
    });

    test('no code or an unknown one is refused', () {
      expect(extraReasonValid(null, 'x'), isFalse);
      expect(extraReasonValid('friend', 'x'), isFalse);
    });
  });

  group('showExtraReasonDialog', () {
    Future<void> open(WidgetTester tester, void Function(ExtraReason?) onResult) async {
      await pumpComponent(
        tester,
        Builder(
          builder: (BuildContext context) => TextButton(
            key: const ValueKey<String>('open'),
            onPressed: () async => onResult(await showExtraReasonDialog(context)),
            child: const Text('open'),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey<String>('open')));
      await tester.pumpAndSettle();
    }

    bool confirmEnabled(WidgetTester tester) =>
        tester
            .widget<AppButton>(find.byKey(const ValueKey<String>('extra_reason_confirm')))
            .onPressed !=
        null;

    testWidgets('confirm stays off until a code is chosen', (WidgetTester tester) async {
      ExtraReason? got;
      await open(tester, (ExtraReason? r) => got = r);
      expect(confirmEnabled(tester), isFalse);
      await tester.tap(find.byKey(const ValueKey<String>('extra_reason_vip')));
      await tester.pump();
      expect(confirmEnabled(tester), isTrue);
      await tester.tap(find.byKey(const ValueKey<String>('extra_reason_confirm')));
      await tester.pumpAndSettle();
      expect(got, (code: 'vip', text: null));
    });

    testWidgets('other needs the typed text', (WidgetTester tester) async {
      ExtraReason? got;
      await open(tester, (ExtraReason? r) => got = r);
      await tester.tap(find.byKey(const ValueKey<String>('extra_reason_other')));
      await tester.pump();
      expect(confirmEnabled(tester), isFalse);
      await tester.enterText(find.byKey(const ValueKey<String>('extra_reason_text')), 'Director');
      await tester.pump();
      expect(confirmEnabled(tester), isTrue);
      await tester.tap(find.byKey(const ValueKey<String>('extra_reason_confirm')));
      await tester.pumpAndSettle();
      expect(got, (code: 'other', text: 'Director'));
    });
  });
}
