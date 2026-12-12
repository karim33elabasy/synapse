import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/features/sites/data/sites_remote.dart';
import 'package:synapse/features/sites/data/sites_repo_impl.dart';
import 'package:synapse/features/sites/domain/editor_bridge.dart';
import 'package:synapse/features/sites/domain/usecases/sites_usecases.dart';
import 'package:synapse/features/sites/presentation/manager/site_growth_cubit.dart';
import 'package:synapse/features/sites/presentation/manager/sites_cubit.dart';
import 'package:synapse/features/sites/presentation/sites_screen.dart';

import '../../helpers/pump_app.dart';

const String kPageHome = '0b3f5d3c-1111-4111-8111-000000000001';
const String kPageOffer = '0b3f5d3c-1111-4111-8111-000000000002';
const String kPageAbout = '0b3f5d3c-1111-4111-8111-000000000003';

class _Identity implements CurrentIdentity {
  @override
  String get orgId => '11111111-1111-4111-8111-111111111111';
  @override
  String get branchId => 'b';
  @override
  String get branchCode => 'b';
  @override
  String get memberId => 'm';
  @override
  String get deviceId => 'd';
  @override
  String get deviceCode => 'd';
}

/// A website `site_get` answer as the server sends it (pages carry their `id`).
Map<String, dynamic> siteGetJson({
  String template = 'dental_a',
  List<Map<String, dynamic>>? pages,
  bool live = true,
}) => <String, dynamic>{
  'site': <String, dynamic>{
    'id': 's1',
    'subdomain': 'elmagd',
    'url': 'https://elmagd.bondxtech.com',
    'template_key': template,
    'default_lang': 'ar',
    'extra_langs': <String>[],
    'state': live ? 'live' : 'draft',
    'live_version': live ? 6 : null,
    'form_state': 'open',
  },
  'pages':
      pages ??
      <Map<String, dynamic>>[
        <String, dynamic>{
          'id': kPageHome,
          'kind': 'home',
          'slug': '',
          'title': <String, dynamic>{'en': 'Home'},
        },
        <String, dynamic>{
          'id': kPageOffer,
          'kind': 'landing',
          'slug': 'dental-offer',
          'title': <String, dynamic>{'en': 'Dental offer'},
        },
      ],
  'versions': <Object>[],
  'numbers': <String, dynamic>{},
  'languages': <Object>[
    <String, dynamic>{'code': 'ar', 'dir': 'rtl', 'name': 'Arabic'},
  ],
  'can_edit': true,
  'can_publish': true,
};

/// The server, faked at the edge: every member function the website screens call, with the arguments recorded.
class FakeSitesRemote implements SitesRemote {
  Map<String, dynamic> site = siteGetJson();
  Map<String, dynamic> tracking = <String, dynamic>{
    'pixel_id': '12345678',
    'on': true,
    'off_reason': null,
    'test_mode': false,
    'risky_pages': <Object>[],
  };
  List<Map<String, dynamic>> qr = <Map<String, dynamic>>[];
  List<Object> ab = <Object>[];
  List<Map<String, dynamic>> templateRows = <Map<String, dynamic>>[
    <String, dynamic>{
      'key': 'dental_a',
      'name': <String, dynamic>{'en': 'Dental A'},
      'kind': 'dental',
    },
    <String, dynamic>{
      'key': 'dental_b',
      'name': <String, dynamic>{'en': 'Dental B'},
      'kind': 'dental',
    },
  ];
  final List<({String fn, Map<String, dynamic> params})> calls =
      <({String fn, Map<String, dynamic> params})>[];
  final List<String> admins = <String>[];
  final List<String> templateCalls = <String>[];
  Object? adminError;
  int qrListCount = 0;

  static final RegExp _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );

  @override
  Future<Map<String, dynamic>> get({required String memberId, required String orgId}) async => site;

  @override
  Future<List<Map<String, dynamic>>> templates({required String memberId}) async => templateRows;

  @override
  Future<void> create({
    required String memberId,
    required String orgId,
    required String subdomain,
    required String template,
  }) async {}

  @override
  Future<void> setLanguages({
    required String memberId,
    required String orgId,
    required String defaultLang,
    required List<String> extra,
  }) async {}

  @override
  Future<void> applyTemplate({
    required String memberId,
    required String orgId,
    required String template,
    bool keepExtra = false,
  }) async => templateCalls.add('$template|$keepExtra');

  @override
  Future<Object?> call({
    required String memberId,
    required String orgId,
    required String fn,
    Map<String, dynamic> params = const <String, dynamic>{},
  }) async {
    calls.add((fn: fn, params: params));
    switch (fn) {
      case 'site_report':
        return <String, dynamic>{
          'totals': <String, dynamic>{'visits': 0},
          'pages': <Object>[],
          'campaigns': <Object>[],
          'ab': ab,
        };
      case 'site_qr_list':
        qrListCount++;
        return qr;
      case 'site_tracking_get':
        return tracking;
      case 'site_variant_create':
      case 'site_variant_pick':
        if (!_uuid.hasMatch('${params['p_page']}')) {
          throw Exception('invalid input syntax for type uuid: "${params['p_page']}"');
        }
        return <String, dynamic>{'slug': 'dental-offer-b'};
    }
    return <String, dynamic>{};
  }

  @override
  Future<Map<String, dynamic>> aiQuota({required String memberId, required String orgId}) async =>
      <String, dynamic>{};

  @override
  Future<Map<String, dynamic>> admin({
    required String memberId,
    required String orgId,
    required String subdomain,
    required String action,
    int? number,
    String? page,
  }) async {
    admins.add(action);
    final Object? e = adminError;
    if (e != null) {
      throw e;
    }
    return switch (action) {
      'preview' => <String, dynamic>{'url': 'https://elmagd.bondxtech.com/_preview/x/'},
      'publish' => <String, dynamic>{'number': 7, 'url': 'https://elmagd.bondxtech.com/'},
      'editor-session' => <String, dynamic>{'url': 'https://elmagd.bondxtech.com/_editor/?s=abc'},
      _ => <String, dynamic>{},
    };
  }
}

class SitesRig {
  SitesRig(this.remote, {Set<Permission>? permissions}) {
    final CurrentMember member = CurrentMember(
      memberId: 'm',
      displayName: 'Owner',
      roleKey: RoleKey.owner,
      permissions:
          permissions ??
          <Permission>{Permission.sitesView, Permission.sitesEdit, Permission.sitesPublish},
    );
    final SitesRepoImpl repo = SitesRepoImpl(remote: remote, identity: _Identity());
    CurrentMember? m() => member;
    growth = SiteGrowthCubit(
      member: member,
      reportUsecase: LoadSiteReportUsecase(repo: repo, member: m),
      qrListUsecase: LoadSiteQrUsecase(repo: repo, member: m),
      qrCreateUsecase: CreateSiteQrUsecase(repo: repo, member: m),
      qrRenameUsecase: RenameSiteQrUsecase(repo: repo, member: m),
      qrRetireUsecase: RetireSiteQrUsecase(repo: repo, member: m),
      variantCreateUsecase: CreateSiteVariantUsecase(repo: repo, member: m),
      variantPickUsecase: PickSiteVariantUsecase(repo: repo, member: m),
      trackingUsecase: LoadSiteTrackingUsecase(repo: repo, member: m),
      pixelUsecase: SetSitePixelUsecase(repo: repo, member: m),
    );
    sites = SitesCubit(
      member: member,
      loadUsecase: LoadSiteUsecase(repo: repo, member: m),
      createUsecase: CreateSiteUsecase(repo: repo, member: m),
      languagesUsecase: SetSiteLanguagesUsecase(repo: repo, member: m),
      templateUsecase: ApplySiteTemplateUsecase(repo: repo, member: m),
      previewUsecase: PreviewSiteUsecase(repo: repo, member: m),
      publishUsecase: PublishSiteUsecase(repo: repo, member: m),
      rollbackUsecase: RollbackSiteUsecase(repo: repo, member: m),
      unpublishUsecase: UnpublishSiteUsecase(repo: repo, member: m),
      editorUsecase: OpenEditorSessionUsecase(repo: repo, member: m),
      open: (Uri url, String titleKey) async {
        opened.add(url);
        return true;
      },
      openEditor: (Uri url, String sub, EditorPublisher publish, EditorRoller rollback) async {
        opened.add(url);
        return EditorOpened.browser;
      },
    );
  }

  final FakeSitesRemote remote;
  late final SiteGrowthCubit growth;
  late final SitesCubit sites;
  final List<Uri> opened = <Uri>[];

  Future<void> pump(WidgetTester tester, {Locale locale = const Locale('en')}) async {
    await pumpTranslatedComponent(
      tester,
      MultiBlocProvider(
        providers: <BlocProvider<dynamic>>[
          BlocProvider<SiteGrowthCubit>.value(value: growth),
          BlocProvider<SitesCubit>.value(value: sites),
        ],
        child: const SitesScreen(),
      ),
      locale: locale,
      size: const Size(1000, 2400),
    );
    await tester.runAsync(() async {
      await sites.start();
      await growth.start();
    });
    await tester.pump();
    await tester.pump();
  }
}
