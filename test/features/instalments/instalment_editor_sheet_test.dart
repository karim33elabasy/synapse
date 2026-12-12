import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/features/instalments/domain/instalments.dart';
import 'package:synapse/features/instalments/presentation/instalment_editor_sheet.dart';

import '../../helpers/pump_app.dart';

void main() {
  testWidgets(
    'splits an invoice total equally, refuses rows that do not add up, saves to the piastre',
    (WidgetTester tester) async {
      final List<(int, List<Instalment>)> saved = <(int, List<Instalment>)>[];
      await pumpTranslatedComponent(
        tester,
        Builder(
          builder: (BuildContext context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Material(
                  child: InstalmentEditorSheet(
                    currency: const CurrencyCode('EGP', 2),
                    today: DateTime(2026, 12, 9),
                    totalMinor: 1000050, // 10,000.50 (the invoice total)
                    invoiceLabel: 'Invoice AA-I000001',
                    save:
                        ({
                          required int totalMinor,
                          required List<Instalment> rows,
                          String? note,
                        }) async {
                          saved.add((totalMinor, rows));
                          return true;
                        },
                  ),
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
        size: const Size(1000, 2400),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      // Opened with the default split: 6 monthly rows that add up, whole pounds, the last takes the rest.
      expect(find.byKey(const ValueKey<String>('instalment_total_fixed')), findsOneWidget);
      for (int i = 1; i <= 6; i++) {
        expect(find.byKey(ValueKey<String>('instalment_row_amount_$i')), findsOneWidget);
      }
      expect(find.byKey(const ValueKey<String>('instalment_row_amount_0')), findsNothing);

      // A down payment of 2,000.00, then split again: a down-payment row appears.
      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey<String>('instalment_down')),
          matching: find.byType(EditableText),
        ),
        '2000',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey<String>('instalment_split')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('instalment_row_amount_0')), findsOneWidget);

      // Change one row: the sum no longer matches and Save does nothing.
      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey<String>('instalment_row_amount_2')),
          matching: find.byType(EditableText),
        ),
        '1',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey<String>('instalment_save')));
      await tester.pump();
      expect(saved, isEmpty);

      // Split again: the rows add up and Save sends them.
      await tester.tap(find.byKey(const ValueKey<String>('instalment_split')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('instalment_save')));
      await tester.pumpAndSettle();
      expect(saved, hasLength(1));
      final (int total, List<Instalment> rows) = saved.single;
      expect(total, 1000050);
      expect(InstalmentSplit.sum(rows), 1000050);
      expect(rows.first, Instalment(seq: 0, dueOn: DateTime.utc(2026, 12, 9), amountMinor: 200000));
      // 8,000.50 / 6 → 1,333.00 each, the last 1,335.50.
      expect(rows.sublist(1, 6).every((Instalment r) => r.amountMinor == 133300), isTrue);
      expect(rows.last.amountMinor, 133550);
      expect(rows[1].dueOn, DateTime.utc(2027, 1, 9));
    },
  );
}
