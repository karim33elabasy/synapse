import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';

import 'sites_harness.dart';

void main() {
  testWidgets('F67: "Try a second version" sends the page uuid, not its slug', (
    WidgetTester tester,
  ) async {
    final FakeSitesRemote remote = FakeSitesRemote();
    final SitesRig rig = SitesRig(remote);
    await rig.pump(tester);
    expect(find.byKey(const ValueKey<String>('sites_ab')), findsOneWidget);
    // The real parser keeps the page id next to its slug.
    expect(rig.sites.state.overview!.pages.last.id, kPageOffer);
    expect(rig.sites.state.overview!.pages.last.slug, 'dental-offer');
    final Finder btn = find.byKey(const ValueKey<String>('sites_ab_try_dental-offer'));
    await tester.ensureVisible(btn);
    await tester.tap(btn);
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    final List<Map<String, dynamic>> made = <Map<String, dynamic>>[
      for (final c in remote.calls)
        if (c.fn == 'site_variant_create') c.params,
    ];
    expect(made, hasLength(1));
    expect(made.single['p_page'], kPageOffer);
    expect(rig.growth.state.failure, isNull);
  });

  testWidgets('F67: "Keep B" sends the page uuid too', (WidgetTester tester) async {
    final FakeSitesRemote remote = FakeSitesRemote()
      ..ab = <Object>[
        <String, dynamic>{
          'page_slug': 'dental-offer',
          'variant_slug': 'dental-offer-b',
          'archived': false,
          'min_visits': 100,
          'verdict': 'b',
          'basis': 'bookings',
          'variants': <Object>[
            <String, dynamic>{'variant': 'a', 'slug': 'dental-offer', 'visits': 100, 'booked': 1},
            <String, dynamic>{'variant': 'b', 'slug': 'dental-offer-b', 'visits': 100, 'booked': 6},
          ],
        },
      ];
    final SitesRig rig = SitesRig(remote);
    await rig.pump(tester);
    final Finder keep = find.byKey(const ValueKey<String>('sites_ab_keep_b_dental-offer'));
    await tester.ensureVisible(keep);
    await tester.tap(keep);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(AppDialog), matching: find.byType(AppButton)).last,
    );
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    final List<Map<String, dynamic>> picked = <Map<String, dynamic>>[
      for (final c in remote.calls)
        if (c.fn == 'site_variant_pick') c.params,
    ];
    expect(picked, hasLength(1));
    expect(picked.single['p_page'], kPageOffer);
    expect(picked.single['p_winner'], 'b');
  });
}
