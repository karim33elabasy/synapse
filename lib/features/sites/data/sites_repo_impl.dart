import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/sites/data/site_growth_parse.dart';
import 'package:synapse/features/sites/data/sites_remote.dart';
import 'package:synapse/features/sites/domain/editor_bridge.dart';
import 'package:synapse/features/sites/domain/entities/site_growth.dart';
import 'package:synapse/features/sites/domain/entities/site_overview.dart';
import 'package:synapse/features/sites/domain/failures/sites_failures.dart';
import 'package:synapse/features/sites/domain/params/sites_params.dart';
import 'package:synapse/features/sites/domain/repo/sites_repo.dart';

class SitesRepoImpl with RepoExecutor implements SitesRepo {
  SitesRepoImpl({required this.remote, required this.identity, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final SitesRemote remote;
  final CurrentIdentity identity;
  final DateTime Function() _now;

  /// The last list loaded on this PC (this run), shown with "as of" when the server cannot be reached.
  SiteOverview? _last;
  DateTime? _lastAt;

  @override
  Future<Either<Failure, SiteOverview>> load() async {
    final Either<Failure, SiteOverview> r = await execute<SiteOverview>(() async {
      final Map<String, dynamic> raw = await remote.get(
        memberId: identity.memberId,
        orgId: identity.orgId,
      );
      final List<Map<String, dynamic>> templates = await _templates();
      final SiteOverview o = parseOverview(raw, templates);
      _last = o;
      _lastAt = _now();
      return o;
    });
    final SiteOverview? last = _last;
    final DateTime? at = _lastAt;
    return r.fold(
      (Failure f) => f is NeedsInternetFailure && last != null && at != null
          ? Right<Failure, SiteOverview>(last.asOfTime(at))
          : Left<Failure, SiteOverview>(f),
      (SiteOverview o) => Right<Failure, SiteOverview>(o),
    );
  }

  /// A design list that cannot be read leaves the picker empty; the rest of the screen still works.
  Future<List<Map<String, dynamic>>> _templates() async {
    try {
      return await remote.templates(memberId: identity.memberId);
    } on Object {
      return <Map<String, dynamic>>[];
    }
  }

  @override
  Future<Either<Failure, Unit>> create({required CreateSiteParams params}) =>
      execute<Unit>(() async {
        await remote.create(
          memberId: identity.memberId,
          orgId: identity.orgId,
          subdomain: params.subdomain,
          template: params.template,
        );
        return unit;
      });

  @override
  Future<Either<Failure, Unit>> setLanguages({required SetSiteLanguagesParams params}) =>
      execute<Unit>(() async {
        await remote.setLanguages(
          memberId: identity.memberId,
          orgId: identity.orgId,
          defaultLang: params.defaultLang,
          extra: params.extra,
        );
        return unit;
      });

  @override
  Future<Either<Failure, Unit>> applyTemplate({required String template, bool keepExtra = false}) =>
      execute<Unit>(() async {
        await remote.applyTemplate(
          memberId: identity.memberId,
          orgId: identity.orgId,
          template: template,
          keepExtra: keepExtra,
        );
        return unit;
      });

  @override
  Future<Either<Failure, String>> preview({required String subdomain}) => execute<String>(() async {
    final Map<String, dynamic> r = await _admin(subdomain, 'preview');
    final Object? url = r['url'];
    if (url is! String || url.isEmpty) {
      throw SitesFailure.of('server_error');
    }
    return url;
  });

  @override
  Future<Either<Failure, SitePublished>> publish({required String subdomain}) =>
      execute<SitePublished>(() async => _published(await _admin(subdomain, 'publish')));

  @override
  Future<Either<Failure, SitePublished>> rollback({
    required String subdomain,
    required int number,
  }) => execute<SitePublished>(
    () async => _published(await _admin(subdomain, 'rollback', number: number)),
  );

  @override
  Future<Either<Failure, Unit>> unpublish({required String subdomain}) => execute<Unit>(() async {
    await _admin(subdomain, 'unpublish');
    return unit;
  });

  @override
  Future<Either<Failure, Uri>> editorSession({required String subdomain, String? page}) =>
      execute<Uri>(() async {
        final Map<String, dynamic> r = await _admin(subdomain, 'editor-session', page: page);
        final Object? raw = r['url'];
        final Uri? url = raw is String ? Uri.tryParse(raw) : null;
        // Only an address of this site's editor is ever opened.
        if (url == null || !EditorBridge.allows(url, subdomain)) {
          throw SitesFailure.of('server_error');
        }
        return url;
      });

  Future<Object?> _call(String fn, [Map<String, dynamic> params = const <String, dynamic>{}]) =>
      remote.call(memberId: identity.memberId, orgId: identity.orgId, fn: fn, params: params);

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Future<Either<Failure, SiteReport>> report({required DateTime from, required DateTime to}) =>
      execute<SiteReport>(() async {
        final Object? raw = await _call('site_report', <String, dynamic>{
          'p_from': _day(from),
          'p_to': _day(to),
        });
        return SiteGrowthParse.report(_map(raw));
      });

  @override
  Future<Either<Failure, List<SiteQr>>> qrList() =>
      execute<List<SiteQr>>(() async => SiteGrowthParse.qrList(await _call('site_qr_list')));

  @override
  Future<Either<Failure, Unit>> qrCreate({required String name, required String pageSlug}) =>
      execute<Unit>(() async {
        await _call('site_qr_create', <String, dynamic>{'p_name': name, 'p_page_slug': pageSlug});
        return unit;
      });

  @override
  Future<Either<Failure, Unit>> qrRename({required String id, required String name}) =>
      execute<Unit>(() async {
        await _call('site_qr_rename', <String, dynamic>{'p_id': id, 'p_name': name});
        return unit;
      });

  @override
  Future<Either<Failure, Unit>> qrRetire({required String id, required bool retired}) =>
      execute<Unit>(() async {
        await _call('site_qr_retire', <String, dynamic>{'p_id': id, 'p_retired': retired});
        return unit;
      });

  @override
  Future<Either<Failure, String>> variantCreate({required String page}) =>
      execute<String>(() async {
        final Map<String, dynamic> r = _map(
          await _call('site_variant_create', <String, dynamic>{'p_page': page}),
        );
        return (r['slug'] as String?) ?? '$page-b';
      });

  @override
  Future<Either<Failure, Unit>> variantPick({required String page, required String winner}) =>
      execute<Unit>(() async {
        await _call('site_variant_pick', <String, dynamic>{'p_page': page, 'p_winner': winner});
        return unit;
      });

  @override
  Future<Either<Failure, SiteTracking>> tracking() =>
      execute<SiteTracking>(() async => SiteGrowthParse.tracking(await _call('site_tracking_get')));

  @override
  Future<Either<Failure, SiteTracking>> pixelSet({required String? pixel}) => execute<SiteTracking>(
    () async => SiteGrowthParse.tracking(
      await _call('site_pixel_set', <String, dynamic>{'p_pixel': pixel}),
    ),
  );

  @override
  Future<Either<Failure, SiteAiQuota>> aiQuota() => execute<SiteAiQuota>(() async {
    final Map<String, dynamic> q = await remote.aiQuota(
      memberId: identity.memberId,
      orgId: identity.orgId,
    );
    return SiteAiQuota(
      dayUsed: _int(q['day_used']),
      dayMax: _int(q['day_max']),
      monthUsed: _int(q['month_used']),
      monthMax: _int(q['month_max']),
      left: _int(q['left']),
    );
  });

  Future<Map<String, dynamic>> _admin(
    String subdomain,
    String action, {
    int? number,
    String? page,
  }) => remote.admin(
    memberId: identity.memberId,
    orgId: identity.orgId,
    subdomain: subdomain,
    action: action,
    number: number,
    page: page,
  );

  static SitePublished _published(Map<String, dynamic> r) {
    final Object? n = r['number'];
    if (n is! num) {
      throw SitesFailure.of('server_error');
    }
    return SitePublished(number: n.toInt(), url: (r['url'] as String?) ?? '');
  }

  // --- reading `site_get` -----------------------------------------------------------------------

  static int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

  static DateTime? _time(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;

  static Map<String, dynamic> _map(Object? v) =>
      v is Map<String, dynamic> ? v : <String, dynamic>{};

  static List<String> _strings(Object? v) =>
      v is List ? v.whereType<String>().toList() : <String>[];

  /// `site_get`'s JSON and `site_templates_list`'s rows as an overview.
  static SiteOverview parseOverview(Map<String, dynamic> raw, List<Map<String, dynamic>> rows) {
    final Object? s = raw['site'];
    final Object? langs = raw['languages'];
    return SiteOverview(
      site: s is Map<String, dynamic> ? _site(s, raw) : null,
      languages: langs is List
          ? <SiteLanguage>[
              for (final Map<String, dynamic> l in langs.whereType<Map<String, dynamic>>())
                SiteLanguage(
                  code: '${l['code']}',
                  dir: (l['dir'] as String?) ?? 'ltr',
                  name: (l['name'] as String?) ?? '${l['code']}',
                ),
            ]
          : const <SiteLanguage>[],
      templates: <SiteTemplate>[
        for (final Map<String, dynamic> t in rows)
          SiteTemplate(
            key: '${t['key']}',
            names: <String, String>{
              for (final MapEntry<String, dynamic> e in _map(t['name']).entries)
                if (e.value is String) e.key: e.value as String,
            },
            kind: (t['kind'] as String?) ?? '',
            descriptions: <String, String>{
              for (final MapEntry<String, dynamic> e in _map(t['description']).entries)
                if (e.value is String) e.key: e.value as String,
            },
          ),
      ],
      canEdit: raw['can_edit'] == true,
      canPublish: raw['can_publish'] == true,
      pages: SiteGrowthParse.pages(raw['pages']),
      onlineBooking: OnlineBookingCount(
        doctors: _int(_map(raw['online_booking'])['doctors']),
        instant: _int(_map(raw['online_booking'])['instant']),
        request: _int(_map(raw['online_booking'])['request']),
      ),
    );
  }

  static Site _site(Map<String, dynamic> s, Map<String, dynamic> raw) {
    final Map<String, dynamic> n = _map(raw['numbers']);
    final Object? versions = raw['versions'];
    return Site(
      subdomain: '${s['subdomain']}',
      url: '${s['url']}',
      templateKey: s['template_key'] as String?,
      defaultLang: (s['default_lang'] as String?) ?? 'ar',
      extraLangs: _strings(s['extra_langs']),
      state: switch (s['state']) {
        'live' => SiteState.live,
        'taken_down' => SiteState.takenDown,
        _ => SiteState.draft,
      },
      formState: switch (s['form_state']) {
        'closed_cap' => SiteFormState.closedCap,
        'closed_admin' => SiteFormState.closedAdmin,
        _ => SiteFormState.open,
      },
      liveVersion: s['live_version'] == null ? null : _int(s['live_version']),
      versions: versions is List
          ? <SiteVersion>[
              for (final Map<String, dynamic> v in versions.whereType<Map<String, dynamic>>())
                SiteVersion(
                  number: _int(v['number']),
                  publishedAt: _time(v['published_at']),
                  by: v['by'] as String?,
                ),
            ]
          : const <SiteVersion>[],
      numbers: SiteNumbers(
        visits: _int(n['visits']),
        formOpens: _int(n['form_opens']),
        requests: _int(n['submissions']),
        leads: _int(n['leads']),
        monthRequests: _int(n['month_submissions']),
        cap: n['cap'] == null ? null : _int(n['cap']),
      ),
      behindData: raw['behind_data'] == true,
      behindDraft: raw['behind_draft'] == true,
    );
  }
}
