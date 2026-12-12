import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/sites/data/site_growth_parse.dart';
import 'package:synapse/features/sites/domain/entities/site_growth.dart';
import 'package:synapse/features/sites/presentation/manager/site_growth_cubit.dart';

void main() {
  group('SiteGrowthParse.report', () {
    test('counts people (leads), not submissions, and reads the taps on the buttons', () {
      final SiteReport r = SiteGrowthParse.report(<String, dynamic>{
        'totals': <String, dynamic>{
          'visits': 40,
          'requests': 9,
          'leads': 4,
          'wa_clicks': 3,
          'call_clicks': 2,
        },
        'pages': <Object>[
          <String, dynamic>{'slug': '', 'requests': 9, 'leads': 4},
        ],
      });
      expect(r.totals.requests, 4);
      expect(r.pages.single.requests, 4);
      expect((r.totals.waClicks, r.totals.callClicks), (3, 2));
    });

    final Map<String, dynamic> raw = <String, dynamic>{
      'period': <String, dynamic>{'from': '2027-03-01', 'to': '2027-03-31'},
      'currency': 'EGP',
      'money': true,
      'still_counting': true,
      'totals': <String, dynamic>{
        'visits': 120,
        'requests': 12,
        'booked': 5,
        'came': 3,
        'paid_90_minor': 150000,
      },
      'pages': <Object>[
        <String, dynamic>{
          'slug': 'offer',
          'kind': 'landing',
          'title': <String, dynamic>{'ar': 'عرض', 'en': 'Offer'},
          'variant': 'a',
          'visits': 80,
          'requests': 8,
          'booked': 4,
          'came': 2,
          'paid_90_minor': 100000,
        },
      ],
      'campaigns': <Object>[
        <String, dynamic>{
          'kind': 'ad',
          'key': '123',
          'name': 'Spring',
          'leads': 6,
          'booked': 3,
          'came': 2,
          'paid_90_minor': 90000,
          'spend_minor': 30000,
          'return_x': 3.0,
        },
        <String, dynamic>{'kind': 'none', 'key': '', 'leads': 1},
      ],
      'ab': <Object>[
        <String, dynamic>{
          'page_slug': 'offer',
          'variant_slug': 'offer-b',
          'archived': false,
          'min_visits': 100,
          'verdict': 'b',
          'basis': 'bookings',
          'variants': <Object>[
            <String, dynamic>{
              'variant': 'a',
              'slug': 'offer',
              'visits': 100,
              'leads': 5,
              'booked': 2,
            },
            <String, dynamic>{
              'variant': 'b',
              'slug': 'offer-b',
              'visits': 100,
              'leads': 8,
              'booked': 6,
            },
          ],
        },
      ],
    };

    test('reads totals, pages, sources and the test', () {
      final SiteReport r = SiteGrowthParse.report(raw);
      expect(r.money, isTrue);
      expect(r.stillCounting, isTrue);
      expect(r.totals.paidMinor, 150000);
      expect(r.pages.single.titleIn('en'), 'Offer');
      expect(r.pages.single.titleIn('fr'), isNotEmpty);
      expect(r.campaigns.first.kind, CampaignKind.ad);
      expect(r.campaigns.first.returnX, 3.0);
      expect(r.campaigns.last.kind, CampaignKind.none);
      expect(r.ab.single.verdict, AbVerdict.b);
      expect(r.ab.single.variants.last.booked, 6);
      expect(r.isEmpty, isFalse);
    });

    test('without money the figures are null and an empty answer is empty', () {
      final SiteReport r = SiteGrowthParse.report(<String, dynamic>{
        'money': false,
        'totals': <String, dynamic>{'visits': 0},
      });
      expect(r.money, isFalse);
      expect(r.totals.paidMinor, isNull);
      expect(r.isEmpty, isTrue);
    });
  });

  test('tracking and QR rows', () {
    final SiteTracking t = SiteGrowthParse.tracking(<String, dynamic>{
      'pixel_id': '12345678',
      'on': false,
      'off_reason': 'ads_off',
      'test_mode': true,
      'risky_pages': <Object>[
        <String, dynamic>{'slug': 'x', 'word': 'cancer'},
      ],
    });
    expect(t.pixelId, '12345678');
    expect(t.offReason, 'ads_off');
    expect(t.riskyPages.single.word, 'cancer');
    final List<SiteQr> q = SiteGrowthParse.qrList(<Object>[
      <String, dynamic>{'id': '1', 'code': 'abc234', 'name': 'Desk', 'scans': 4, 'scans_30d': 2},
    ]);
    expect(q.single.scans30d, 2);
    expect(q.single.retired, isFalse);
  });

  test('a second version is not offered as a page of its own', () {
    const SitePage a = SitePage(slug: 'offer', titles: <String, String>{}, kind: 'landing');
    const SitePage b = SitePage(slug: 'offer-b', titles: <String, String>{}, kind: 'landing');
    const SitePage other = SitePage(slug: 'about-b', titles: <String, String>{}, kind: 'page');
    expect(basePages(<SitePage>[a, b, other]), <SitePage>[a, other]);
  });

  group('SiteGrowthCubit rules', () {
    test('pixel: empty or 5 to 20 digits', () {
      expect(SiteGrowthCubit.validPixel(''), isTrue);
      expect(SiteGrowthCubit.validPixel('12345'), isTrue);
      expect(SiteGrowthCubit.validPixel('1234'), isFalse);
      expect(SiteGrowthCubit.validPixel('12a45'), isFalse);
      expect(SiteGrowthCubit.validPixel('1' * 21), isFalse);
      expect(SiteGrowthCubit.cleanPixel(' 123 45 '), '12345');
    });

    test('ranges: this month, last month, last 90 days, and the 400-day limit', () {
      final DateTime now = DateTime(2027, 3, 15);
      expect(SiteGrowthCubit.daysOf(ReportRange.thisMonth, now), (
        DateTime(2027, 3),
        DateTime(2027, 3, 15),
      ));
      expect(SiteGrowthCubit.daysOf(ReportRange.lastMonth, now), (
        DateTime(2027, 2),
        DateTime(2027, 2, 28),
      ));
      expect(SiteGrowthCubit.daysOf(ReportRange.last90, now).$1, DateTime(2026, 12, 16));
      expect(SiteGrowthCubit.validRange(DateTime(2027), DateTime(2027, 2)), isTrue);
      expect(SiteGrowthCubit.validRange(DateTime(2027, 2), DateTime(2027)), isFalse);
      expect(SiteGrowthCubit.validRange(DateTime(2025), DateTime(2027)), isFalse);
    });
  });
}
