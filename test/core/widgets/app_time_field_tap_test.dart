import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/widgets/app_time_field.dart';

import '../../helpers/pump_app.dart';

/// F22 (the tap-up selection collapse is not reproduced by flutter_test; this pins the behaviour): a click on a prefilled time field selects the text, so typing replaces «9:00 ص» instead of
/// landing in front of it («9 am9:00 ص»).
void main() {
  for (final PointerDeviceKind kind in <PointerDeviceKind>[
    PointerDeviceKind.mouse,
    PointerDeviceKind.touch,
  ]) {
    testWidgets('after a ${kind.name} tap, typing replaces the prefilled time', (
      WidgetTester tester,
    ) async {
      int? got;
      await pumpTranslatedComponent(
        tester,
        Material(
          child: Center(
            child: SizedBox(
              width: 300,
              child: AppTimeField(value: 9 * 60, label: 'Starts', onChanged: (int? m) => got = m),
            ),
          ),
        ),
      );
      final Finder editable = find.byType(EditableText);
      final String shown = tester.widget<EditableText>(editable).controller.text;
      expect(shown, isNotEmpty);
      // A person's click takes a moment: a frame passes between pressing and releasing.
      final TestGesture g = await tester.startGesture(tester.getCenter(editable), kind: kind);
      await tester.pump(const Duration(milliseconds: 80));
      await g.up();
      await tester.pump(const Duration(milliseconds: 300));
      final EditableTextState state = tester.state<EditableTextState>(editable);
      final TextEditingValue v = state.textEditingValue;
      expect(
        v.selection.start == 0 && v.selection.end == shown.length,
        isTrue,
        reason: 'the whole prefilled text is selected after the tap, was ${v.selection}',
      );
      // Type "5" the way a keyboard does: replace the selection.
      final String next = v.text.replaceRange(v.selection.start, v.selection.end, '5');
      tester.testTextInput.updateEditingValue(
        TextEditingValue(text: next, selection: const TextSelection.collapsed(offset: 1)),
      );
      await tester.pump();
      expect(tester.widget<EditableText>(editable).controller.text, '5');
      expect(got == null || got != 9 * 60, isTrue);
    });
  }
}
