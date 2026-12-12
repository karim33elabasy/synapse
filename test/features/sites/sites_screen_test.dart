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

  testWidgets(
    'F38: a failed Publish says so next to the button (toast), not only in the top banner',
    (WidgetTester tester) async {
      final FakeSitesRemote remote = FakeSitesRemote()..adminError = StateError('boom');
      final SitesRig rig = SitesRig(remote);
      await rig.pump(tester);
      final Finder publish = find.byKey(const ValueKey<String>('sites_publish'));
      await tester.ensureVisible(publish);
      await tester.tap(publish);
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(remote.admins, contains('publish'));
      // The banner stays, and the same words appear once more as the toast.
      expect(find.text('Something went wrong. Please try again.'), findsNWidgets(2));
      await tester.pump(const Duration(seconds: 5));
    },
  );

  testWidgets('F38: a Publish that worked says which version went live', (
    WidgetTester tester,
  ) async {
    final FakeSitesRemote remote = FakeSitesRemote();
    final SitesRig rig = SitesRig(remote);
    await rig.pump(tester);
    final Finder publish = find.byKey(const ValueKey<String>('sites_publish'));
    await tester.ensureVisible(publish);
    await tester.tap(publish);
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(remote.admins, contains('publish'));
    expect(find.textContaining('7'), findsWidgets);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('F66: confirming the design the site already has changes nothing and says so', (
    WidgetTester tester,
  ) async {
    final FakeSitesRemote remote = FakeSitesRemote();
    final SitesRig rig = SitesRig(remote);
    await rig.pump(tester);
    final Finder open = find.byKey(const ValueKey<String>('sites_switch'));
    await tester.ensureVisible(open);
    await tester.tap(open);
    await tester.pumpAndSettle();
    // Nothing else picked: the current design (Dental A) is selected.
    await tester.tap(find.byKey(const ValueKey<String>('sites_switch_confirm')));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(remote.templateCalls, isEmpty);
    expect(find.text('This design is already applied. Nothing was changed.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets(
    'F66: another design lists the pages it will touch and keeps the other pages by default',
    (WidgetTester tester) async {
      final FakeSitesRemote remote = FakeSitesRemote();
      final SitesRig rig = SitesRig(remote);
      await rig.pump(tester);
      final Finder open = find.byKey(const ValueKey<String>('sites_switch'));
      await tester.ensureVisible(open);
      await tester.tap(open);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dental B'));
      await tester.pumpAndSettle();
      expect(find.text('Your pages now'), findsOneWidget);
      expect(find.textContaining('Dental offer'), findsWidgets);
      expect(find.text('Keep my pages that the new design does not have'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('sites_switch_confirm')));
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      expect(remote.templateCalls, <String>['dental_b|true']);
      await tester.pump(const Duration(seconds: 5));
    },
  );

  testWidgets(
    'F68: the QR list reloads when the tab opens and on Refresh, and says when it was updated',
    (WidgetTester tester) async {
      Map<String, dynamic> row(int scans) => <String, dynamic>{
        'id': 'q1',
        'code': 'nndx46',
        'name': 'Desk poster',
        'page_slug': '',
        'retired': false,
        'url': 'https://elmagd.bondxtech.com/q/nndx46',
        'svg_url': '',
        'scans': scans,
        'scans_30d': scans,
      };
      final FakeSitesRemote remote = FakeSitesRemote()..qr = <Map<String, dynamic>>[row(0)];
      final SitesRig rig = SitesRig(remote);
      await rig.pump(tester);
      final int before = remote.qrListCount;
      // A scan happens while the screen is open.
      remote.qr = <Map<String, dynamic>>[row(4)];
      await tester.tap(find.text('QR codes'));
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      expect(remote.qrListCount, greaterThan(before));
      expect(find.textContaining('4 scans, 4 in 30 days'), findsOneWidget);
      expect(find.textContaining('Updated'), findsOneWidget);
      // Refresh asks again.
      remote.qr = <Map<String, dynamic>>[row(5)];
      await tester.tap(find.byKey(const ValueKey<String>('sites_qr_refresh')));
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      expect(find.textContaining('5 scans, 5 in 30 days'), findsOneWidget);
    },
  );

  testWidgets(
    'F69: with test mode on the tracking tab shows one state line, never "On" next to "nothing is sent"',
    (WidgetTester tester) async {
      final FakeSitesRemote remote = FakeSitesRemote();
      remote.tracking = <String, dynamic>{
        'pixel_id': '12345678',
        'on': true,
        'off_reason': null,
        'test_mode': true,
        'risky_pages': <Object>[],
      };
      final SitesRig rig = SitesRig(remote);
      await rig.pump(tester);
      await tester.tap(find.text('Tracking'));
      await tester.pumpAndSettle();
      expect(find.text('Test mode: events are sent as test events only.'), findsOneWidget);
      expect(find.textContaining('are sent to Meta'), findsNothing);
      expect(find.textContaining('nothing is sent'), findsNothing);
    },
  );

  testWidgets('F69: live tracking says it is on', (WidgetTester tester) async {
    final FakeSitesRemote remote = FakeSitesRemote();
    final SitesRig rig = SitesRig(remote);
    await rig.pump(tester);
    await tester.tap(find.text('Tracking'));
    await tester.pumpAndSettle();
    expect(find.textContaining('are sent to Meta'), findsOneWidget);
    expect(find.textContaining('Test mode'), findsNothing);
  });
}
