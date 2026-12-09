import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/vendors/domain/vendor_entities.dart';
import 'package:synapse/features/vendors/presentation/vendor_bill_sheet.dart';

import '../../helpers/pump_app.dart';

void main() {
  const ExpenseCategory supplies = ExpenseCategory(id: 'sup', nameAr: 'خامات', nameEn: 'Supplies');
  const ExpenseCategory lab = ExpenseCategory(
    id: 'lab',
    nameAr: 'معمل',
    nameEn: 'Lab work',
    scope: ExpenseScope.doctor,
  );

  Future<List<VendorBillDraft>> open(WidgetTester tester, Vendor vendor) async {
    final List<VendorBillDraft> saved = <VendorBillDraft>[];
    final VendorBillDeps deps = VendorBillDeps(
      currency: const CurrencyCode('EGP', 2),
      today: DateTime(2026, 12, 9),
      categories: const <ExpenseCategory>[supplies, lab],
      doctors: const <String, String>{'d1': 'Dr. Mona'},
      save: (VendorBillDraft d) async {
        saved.add(d);
        return null;
      },
    );
    await pumpTranslatedComponent(
      tester,
      Builder(
        builder: (BuildContext context) => TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => Material(
                child: VendorBillSheet(vendor: vendor, deps: deps),
              ),
            ),
          ),
          child: const Text('open'),
        ),
      ),
      size: const Size(900, 1200),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return saved;
  }

  testWidgets('a bill on account saves its amount to the piastre; no doctor for a supplies item', (
    WidgetTester tester,
  ) async {
    final List<VendorBillDraft> saved = await open(
      tester,
      const Vendor(id: 'v1', name: 'Nile Supplies'),
    );
    // Nothing typed yet: Save waits for the amount.
    await tester.tap(find.byKey(const ValueKey<String>('vendor_bill_save')));
    await tester.pump();
    expect(saved, isEmpty);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('vendor_bill_amount')),
        matching: find.byType(EditableText),
      ),
      '1250.50',
    );
    await tester.tap(find.byKey(const ValueKey<String>('vendor_bill_category_sup')));
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('vendor_bill_doctor')), findsNothing);

    await tester.tap(find.byKey(const ValueKey<String>('vendor_bill_save')));
    await tester.pumpAndSettle();
    expect(saved, hasLength(1));
    expect(saved.single.vendorId, 'v1');
    expect(saved.single.amountMinor, 125050);
    expect(saved.single.categoryId, 'sup');
    expect(saved.single.doctorId, isNull);
  });

  testWidgets('a lab bill may name the doctor it is charged to', (WidgetTester tester) async {
    await open(tester, const Vendor(id: 'v2', name: 'Smile Lab', kind: VendorKind.lab));
    await tester.tap(find.byKey(const ValueKey<String>('vendor_bill_category_lab')));
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('vendor_bill_doctor')), findsOneWidget);
    // Switching to an item not charged to doctors hides it again (owner finding 1).
    await tester.tap(find.byKey(const ValueKey<String>('vendor_bill_category_sup')));
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('vendor_bill_doctor')), findsNothing);
  });
}
