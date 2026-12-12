import 'package:equatable/equatable.dart';

/// A page's name in [titles] (language code to text): the app's language, else any, else the page's [slug].
String pageTitleIn(Map<String, String> titles, String lang, String slug) {
  final String? own = titles[lang];
  if (own != null && own.trim().isNotEmpty) {
    return own;
  }
  for (final String t in titles.values) {
    if (t.trim().isNotEmpty) {
      return t;
    }
  }
  return slug;
}

/// The totals line of `site_report`: people, each counted once from their first request in the range.
class ReportTotals extends Equatable {
  const ReportTotals({
    this.visits = 0,
    this.requests = 0,
    this.booked = 0,
    this.came = 0,
    this.paidMinor,
    this.waClicks = 0,
    this.callClicks = 0,
  });

  final int visits;

  /// People who reached out from the site (a form, an online booking, a WhatsApp chat), each counted once.
  final int requests;
  final int booked;
  final int came;

  /// Paid within 90 days, in minor units; null when the member does not see money.
  final int? paidMinor;

  /// Taps on the site's WhatsApp and call buttons (anonymous: a tap is not yet a person).
  final int waClicks;
  final int callClicks;

  @override
  List<Object?> get props => <Object?>[
    visits,
    requests,
    booked,
    came,
    paidMinor,
    waClicks,
    callClicks,
  ];
}

/// One page's row of the report. [variant] is 'a' or 'b' for a page under test, else null.
class ReportPage extends Equatable {
  const ReportPage({
    required this.slug,
    required this.titles,
    required this.kind,
    this.variant,
    this.archived = false,
    this.removed = false,
    this.visits = 0,
    this.requests = 0,
    this.booked = 0,
    this.came = 0,
    this.paidMinor,
  });

  final String slug;
  final Map<String, String> titles;
  final String kind;
  final String? variant;

  String titleIn(String lang) => pageTitleIn(titles, lang, slug);
  final bool archived;
  final bool removed;
  final int visits;
  final int requests;
  final int booked;
  final int came;
  final int? paidMinor;

  @override
  List<Object?> get props => <Object?>[
    slug,
    titles,
    kind,
    variant,
    archived,
    removed,
    visits,
    requests,
    booked,
    came,
    paidMinor,
  ];
}

enum CampaignKind { qr, ad, utm, none }

/// Where people came from: a QR code, an ad, a tagged link, or nothing (direct).
class ReportCampaign extends Equatable {
  const ReportCampaign({
    required this.kind,
    required this.key,
    this.name,
    this.requests = 0,
    this.booked = 0,
    this.came = 0,
    this.paidMinor,
    this.spendMinor,
    this.returnX,
  });

  final CampaignKind kind;
  final String key;
  final String? name;
  final int requests;
  final int booked;
  final int came;
  final int? paidMinor;
  final int? spendMinor;
  final double? returnX;

  @override
  List<Object?> get props => <Object?>[
    kind,
    key,
    name,
    requests,
    booked,
    came,
    paidMinor,
    spendMinor,
    returnX,
  ];
}

enum AbVerdict { notEnoughData, a, b, noClearWinner }

class AbVariant extends Equatable {
  const AbVariant({
    required this.variant,
    required this.slug,
    this.visits = 0,
    this.leads = 0,
    this.booked = 0,
  });

  /// 'a' or 'b'.
  final String variant;
  final String slug;
  final int visits;
  final int leads;
  final int booked;

  @override
  List<Object?> get props => <Object?>[variant, slug, visits, leads, booked];
}

/// The test of one landing page against its second version.
class AbTest extends Equatable {
  const AbTest({
    required this.pageSlug,
    required this.variantSlug,
    required this.archived,
    required this.minVisits,
    required this.verdict,
    required this.basis,
    required this.variants,
  });

  final String pageSlug;
  final String? variantSlug;
  final bool archived;
  final int minVisits;
  final AbVerdict verdict;

  /// 'bookings', 'leads' or null.
  final String? basis;
  final List<AbVariant> variants;

  @override
  List<Object?> get props => <Object?>[
    pageSlug,
    variantSlug,
    archived,
    minVisits,
    verdict,
    basis,
    variants,
  ];
}

/// `site_report`: no names, phones or person ids, only counts.
class SiteReport extends Equatable {
  const SiteReport({
    required this.from,
    required this.to,
    required this.currency,
    required this.money,
    required this.stillCounting,
    required this.totals,
    required this.pages,
    required this.campaigns,
    required this.ab,
  });

  final DateTime from;
  final DateTime to;
  final String currency;

  /// Money figures are in the answer (the member holds `reports.money_ads`).
  final bool money;
  final bool stillCounting;
  final ReportTotals totals;
  final List<ReportPage> pages;
  final List<ReportCampaign> campaigns;
  final List<AbTest> ab;

  bool get isEmpty =>
      totals.visits == 0 && totals.requests == 0 && pages.every((ReportPage p) => p.visits == 0);

  @override
  List<Object?> get props => <Object?>[
    from,
    to,
    currency,
    money,
    stillCounting,
    totals,
    pages,
    campaigns,
    ab,
  ];
}

/// One QR code of the website (`site_qr_list`).
class SiteQr extends Equatable {
  const SiteQr({
    required this.id,
    required this.code,
    required this.name,
    required this.pageSlug,
    required this.retired,
    required this.url,
    required this.svgUrl,
    required this.scans,
    required this.scans30d,
  });

  final String id;
  final String code;
  final String name;
  final String pageSlug;
  final bool retired;
  final String url;
  final String svgUrl;
  final int scans;
  final int scans30d;

  @override
  List<Object?> get props => <Object?>[
    id,
    code,
    name,
    pageSlug,
    retired,
    url,
    svgUrl,
    scans,
    scans30d,
  ];
}

class RiskyPage extends Equatable {
  const RiskyPage({required this.slug, required this.word});

  final String slug;
  final String word;

  @override
  List<Object?> get props => <Object?>[slug, word];
}

/// `site_tracking_get`: the Meta pixel's number and whether it is sending. [offReason] is the server's short
/// code (`no_pixel`, `ads_not_connected`, `ads_sample`, `ads_off`, `ads_broken`) or null.
class SiteTracking extends Equatable {
  const SiteTracking({
    required this.pixelId,
    required this.on,
    required this.offReason,
    required this.testMode,
    required this.riskyPages,
  });

  final String? pixelId;
  final bool on;
  final String? offReason;
  final bool testMode;
  final List<RiskyPage> riskyPages;

  @override
  List<Object?> get props => <Object?>[pixelId, on, offReason, testMode, riskyPages];
}

/// A page of the website as `site_get` lists it.
class SitePage extends Equatable {
  const SitePage({
    this.id = '',
    required this.slug,
    required this.titles,
    required this.kind,
    this.hasBooking = false,
    this.hasForm = false,
  });

  /// The page's uuid (`site_get`): what the test functions (`site_variant_*`) take; [slug] is for showing.
  final String id;
  final String slug;
  final Map<String, String> titles;
  final String kind;

  /// The page's draft holds the Online booking section / the request form section.
  final bool hasBooking;
  final bool hasForm;

  String titleIn(String lang) => pageTitleIn(titles, lang, slug);

  bool get isLanding => kind == 'landing';

  @override
  List<Object?> get props => <Object?>[id, slug, titles, kind, hasBooking, hasForm];
}

/// The pages a QR code or a test can start from: not the second version of a landing page (`<page>-b`, `v-b`).
List<SitePage> basePages(List<SitePage> all) {
  final Set<String> slugs = all.map((SitePage p) => p.slug).toSet();
  return <SitePage>[
    for (final SitePage p in all)
      if (!(p.slug == 'v-b' ||
          p.slug.endsWith('-b') && slugs.contains(p.slug.substring(0, p.slug.length - 2))))
        p,
  ];
}
