import 'package:synapse/features/sites/domain/entities/site_growth.dart';

/// Reads the JSON of the report, QR and tracking functions (specs/024 contracts/sql-functions.md). Anything
/// missing reads as zero or empty, so a server that grows a field never breaks the screen.
abstract final class SiteGrowthParse {
  static int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

  static int? _intOrNull(Object? v) => v == null ? null : _int(v);

  static Map<String, dynamic> _map(Object? v) =>
      v is Map<String, dynamic> ? v : <String, dynamic>{};

  static List<Map<String, dynamic>> _rows(Object? v) =>
      v is List ? v.whereType<Map<String, dynamic>>().toList() : <Map<String, dynamic>>[];

  static DateTime _date(Object? v) => v is String
      ? DateTime.tryParse(v) ?? DateTime.fromMillisecondsSinceEpoch(0)
      : DateTime.fromMillisecondsSinceEpoch(0);

  /// A page's title: a text, or a map of language code to text.
  static Map<String, String> titles(Object? v) {
    if (v is String) {
      return <String, String>{'': v};
    }
    return <String, String>{
      for (final MapEntry<String, dynamic> e in _map(v).entries)
        if (e.value is String) e.key: e.value as String,
    };
  }

  static List<SitePage> pages(Object? raw) => <SitePage>[
    for (final Map<String, dynamic> p in _rows(raw))
      if (p['slug'] is String)
        SitePage(
          id: (p['id'] as String?) ?? '',
          slug: p['slug'] as String,
          titles: titles(p['title']),
          kind: (p['kind'] as String?) ?? '',
          hasBooking: p['has_booking'] == true,
          hasForm: p['has_form'] == true,
        ),
  ];

  static SiteReport report(Map<String, dynamic> raw) {
    final Map<String, dynamic> period = _map(raw['period']);
    final Map<String, dynamic> t = _map(raw['totals']);
    return SiteReport(
      from: _date(period['from']),
      to: _date(period['to']),
      currency: (raw['currency'] as String?) ?? '',
      money: raw['money'] == true,
      stillCounting: raw['still_counting'] == true,
      totals: ReportTotals(
        visits: _int(t['visits']),
        // People, not submissions: one person who asked three times is one (older servers sent only `requests`).
        requests: _int(t.containsKey('leads') ? t['leads'] : t['requests']),
        booked: _int(t['booked']),
        came: _int(t['came']),
        paidMinor: _intOrNull(t['paid_90_minor']),
        waClicks: _int(t['wa_clicks']),
        callClicks: _int(t['call_clicks']),
      ),
      pages: <ReportPage>[
        for (final Map<String, dynamic> p in _rows(raw['pages']))
          ReportPage(
            slug: '${p['slug']}',
            titles: titles(p['title']),
            kind: (p['kind'] as String?) ?? '',
            variant: p['variant'] as String?,
            archived: p['archived'] == true,
            removed: p['removed'] == true,
            visits: _int(p['visits']),
            requests: _int(p.containsKey('leads') ? p['leads'] : p['requests']),
            booked: _int(p['booked']),
            came: _int(p['came']),
            paidMinor: _intOrNull(p['paid_90_minor']),
          ),
      ],
      campaigns: <ReportCampaign>[
        for (final Map<String, dynamic> c in _rows(raw['campaigns']))
          ReportCampaign(
            kind: switch (c['kind']) {
              'qr' => CampaignKind.qr,
              'ad' => CampaignKind.ad,
              'utm' => CampaignKind.utm,
              _ => CampaignKind.none,
            },
            key: '${c['key'] ?? ''}',
            name: c['name'] as String?,
            requests: _int(c['leads']),
            booked: _int(c['booked']),
            came: _int(c['came']),
            paidMinor: _intOrNull(c['paid_90_minor']),
            spendMinor: _intOrNull(c['spend_minor']),
            returnX: c['return_x'] is num ? (c['return_x'] as num).toDouble() : null,
          ),
      ],
      ab: <AbTest>[
        for (final Map<String, dynamic> a in _rows(raw['ab']))
          AbTest(
            pageSlug: '${a['page_slug']}',
            variantSlug: a['variant_slug'] as String?,
            archived: a['archived'] == true,
            minVisits: _int(a['min_visits']),
            verdict: switch (a['verdict']) {
              'a' => AbVerdict.a,
              'b' => AbVerdict.b,
              'no_clear_winner' => AbVerdict.noClearWinner,
              _ => AbVerdict.notEnoughData,
            },
            basis: a['basis'] as String?,
            variants: <AbVariant>[
              for (final Map<String, dynamic> v in _rows(a['variants']))
                AbVariant(
                  variant: '${v['variant']}',
                  slug: '${v['slug']}',
                  visits: _int(v['visits']),
                  leads: _int(v['leads']),
                  booked: _int(v['booked']),
                ),
            ],
          ),
      ],
    );
  }

  static List<SiteQr> qrList(Object? raw) => <SiteQr>[
    for (final Map<String, dynamic> q in _rows(raw))
      SiteQr(
        id: '${q['id']}',
        code: '${q['code']}',
        name: (q['name'] as String?) ?? '',
        pageSlug: (q['page_slug'] as String?) ?? '',
        retired: q['retired'] == true,
        url: (q['url'] as String?) ?? '',
        svgUrl: (q['svg_url'] as String?) ?? '',
        scans: _int(q['scans']),
        scans30d: _int(q['scans_30d']),
      ),
  ];

  static SiteTracking tracking(Object? raw) {
    final Map<String, dynamic> m = _map(raw);
    final String? px = m['pixel_id'] == null ? null : '${m['pixel_id']}';
    return SiteTracking(
      pixelId: px == null || px.isEmpty ? null : px,
      on: m['on'] == true,
      offReason: m['off_reason'] as String?,
      testMode: m['test_mode'] == true,
      riskyPages: <RiskyPage>[
        for (final Map<String, dynamic> r in _rows(m['risky_pages']))
          RiskyPage(slug: '${r['slug']}', word: '${r['word']}'),
      ],
    );
  }
}
