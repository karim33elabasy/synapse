import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/sync/domain/entities/sync_status_entity.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_sync_status.dart';

import '../helpers/pump_app.dart';

String _t(Locale l, String en, String ar) => l.languageCode == 'ar' ? ar : en;

String _label(Locale l, SyncState s) => switch (s) {
  SyncState.upToDate => _t(l, 'Up to date', 'كله متحدّث'),
  SyncState.waiting => _t(l, '3 changes waiting', '3 تعديلات مستنية'),
  SyncState.offline => _t(l, 'Working offline', 'شغّالين من غير نت'),
  SyncState.needsAttention => _t(l, 'Needs attention', 'محتاج انتباه'),
};

/// Goldens for the sync status chip and panel in light/dark x Arabic/English.
void main() {
  for (final ({String name, Locale locale, bool dark}) combo in fourCombos) {
    final Locale l = combo.locale;
    testWidgets('sync status chips ${combo.name}', (WidgetTester tester) async {
      await pumpComponent(
        tester,
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSizes.s12,
          children: <Widget>[
            for (final SyncState s in SyncState.values)
              AppSyncStatus(state: s, label: _label(l, s)),
            for (final SyncState s in SyncState.values)
              AppSyncStatus(state: s, label: _label(l, s), compact: true),
          ],
        ),
        locale: l,
        dark: combo.dark,
        size: const Size(320, 420),
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('images/components_sync_chips_${combo.name}.png'),
      );
    });

    testWidgets('sync panel ${combo.name}', (WidgetTester tester) async {
      await pumpComponent(
        tester,
        AppSyncPanel(
          state: SyncState.needsAttention,
          statusLabel: _label(l, SyncState.needsAttention),
          title: _t(l, 'Sync with the clinic', 'المزامنة مع العيادة'),
          explanation: _t(
            l,
            'Some changes could not be saved at the clinic. Open the list to retry or set them aside.',
            'فيه تعديلات معرفناش نحفظها في العيادة. افتحي القايمة وجرّبي تاني أو سيبيها على جنب.',
          ),
          lastContact: _t(
            l,
            'Last in touch with the clinic: 12 Nov 2026, 9:05 AM',
            'آخر اتصال بالعيادة: 12 نوفمبر 2026، 9:05 ص',
          ),
          closeLabel: _t(l, 'Close', 'إغلاق'),
          openAttentionLabel: _t(l, 'See what needs attention', 'شوفي إيه اللي محتاج انتباه'),
          onOpenAttention: () {},
          onClose: () {},
        ),
        locale: l,
        dark: combo.dark,
        size: const Size(560, 420),
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('images/components_sync_panel_${combo.name}.png'),
      );
    });
  }

  testWidgets('the chip has a word for screen readers, also in compact form', (
    WidgetTester tester,
  ) async {
    await pumpComponent(
      tester,
      const AppSyncStatus(state: SyncState.offline, label: 'Working offline', compact: true),
    );
    expect(find.byTooltip('Working offline'), findsOneWidget);
  });
}
