import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/domain/params/cash_params.dart';
import 'package:synapse/features/settings/presentation/widgets/cash_settings_section.dart';

import '../../helpers/pump_app.dart';

/// QA2 F12: the seeded generic destinations are marked "rename me" and can be renamed.
void main() {
  CashAccount acc(String en, {CashAccountKind kind = CashAccountKind.bank}) =>
      CashAccount(id: 'a', kind: kind, nameAr: '', nameEn: en, deviceId: null, isActive: true);

  test('the seed names are generic until the owner changes them', () {
    expect(acc('Bank account').isGenericSeed, isTrue);
    expect(acc('InstaPay / wallet').isGenericSeed, isTrue);
    expect(acc('Card machine (bank)').isGenericSeed, isTrue);
    expect(acc('CIB 1234').isGenericSeed, isFalse);
  });

  testWidgets('renaming opens with the current names and saves the same account', (
    WidgetTester tester,
  ) async {
    SaveAccountParams? saved;
    await pumpTranslatedComponent(
      tester,
      Builder(
        builder: (BuildContext context) => TextButton(
          onPressed: () async => saved = await showDialog<SaveAccountParams>(
            context: context,
            builder: (_) => CashAccountDialog(existing: acc('Bank account')),
          ),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Bank account'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey<String>('dest_name_en')), 'CIB 1234');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('dest_save')));
    await tester.pumpAndSettle();
    expect(saved?.id, 'a');
    expect(saved?.nameEn, 'CIB 1234');
  });
}
