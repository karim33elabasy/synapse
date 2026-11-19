import 'dart:async';
import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/strings/shell_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_search_overlay.dart';
import 'package:synapse/features/settings/presentation/search/settings_anchor.dart';
import 'package:synapse/features/settings/presentation/search/settings_search_index.dart';
import 'package:synapse/features/settings/presentation/search/settings_search_matcher.dart';

/// The labels of the settings in every app language, so an English word finds an option while
/// the app is in Arabic and the other way round. Read once from the bundled translation files.
abstract class SettingsSearchLexicon {
  static const List<String> _files = <String>['en', 'ar-EG', 'ar-SA', 'ar'];
  static Future<List<Map<String, dynamic>>>? _loaded;

  static Future<List<Map<String, dynamic>>> load() {
    return _loaded ??= Future.wait(<Future<Map<String, dynamic>>>[
      for (final String f in _files)
        rootBundle
            .loadString('assets/translations/$f.json')
            .then((String s) => jsonDecode(s) as Map<String, dynamic>)
            .catchError((Object _) => <String, dynamic>{}),
    ]);
  }

  static String? lookup(Map<String, dynamic> file, String key) {
    Object? node = file;
    for (final String part in key.split('.')) {
      if (node is! Map<String, dynamic>) {
        return null;
      }
      node = node[part];
    }
    return node is String ? node : null;
  }
}

/// The searchable entries the member may open, with the texts each one answers to.
List<SettingsSearchDoc<SettingsSearchEntry>> buildSettingsSearchDocs({
  required Set<SettingsSearchAccess> access,
  required String Function(String key) translate,
  List<Map<String, dynamic>> languages = const <Map<String, dynamic>>[],
}) {
  return <SettingsSearchDoc<SettingsSearchEntry>>[
    for (final SettingsSearchEntry e in SettingsSearchIndex.entries)
      if (access.contains(e.access))
        SettingsSearchDoc<SettingsSearchEntry>(
          value: e,
          terms: <String>[
            translate(e.labelKey),
            for (final Map<String, dynamic> l in languages)
              ?SettingsSearchLexicon.lookup(l, e.labelKey),
            ...e.keywords,
          ],
        ),
  ];
}

/// "Settings › Clinic › Calling patients".
String settingsBreadcrumb(SettingsSearchEntry e) => <String>[
  SettingsStrings.title.tr(),
  for (final String k in e.trail) k.tr(),
  e.labelKey.tr(),
].join(' › ');

/// The top-bar search while a Settings page is open: finds pages and options, opens the page and
/// shows the option.
Future<void> showSettingsSearch(BuildContext context, {required Set<SettingsSearchAccess> access}) {
  final GoRouter router = GoRouter.of(context);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: context.colors.scrim,
    transitionDuration: const Duration(milliseconds: 120),
    pageBuilder: (BuildContext dialogContext, _, _) =>
        _SettingsSearchView(router: router, access: access),
  );
}

class _SettingsSearchView extends StatefulWidget {
  const _SettingsSearchView({required this.router, required this.access});

  final GoRouter router;
  final Set<SettingsSearchAccess> access;

  @override
  State<_SettingsSearchView> createState() => _SettingsSearchViewState();
}

class _SettingsSearchViewState extends State<_SettingsSearchView> {
  List<Map<String, dynamic>> _languages = const <Map<String, dynamic>>[];
  String _query = '';

  @override
  void initState() {
    super.initState();
    unawaited(
      SettingsSearchLexicon.load().then((List<Map<String, dynamic>> l) {
        if (mounted) {
          setState(() => _languages = l);
        }
      }),
    );
  }

  void _open(SettingsSearchEntry e) {
    Navigator.of(context).pop();
    if (e.anchor != null) {
      SettingsJump.to(e.anchor!);
    }
    widget.router.go(e.route);
  }

  @override
  Widget build(BuildContext context) {
    final List<SettingsSearchDoc<SettingsSearchEntry>> docs = buildSettingsSearchDocs(
      access: widget.access,
      translate: (String k) => k.tr(),
      languages: _languages,
    );
    // Before typing: the pages themselves, as a menu.
    final List<SettingsSearchEntry> found = _query.trim().isEmpty
        ? <SettingsSearchEntry>[
            for (final SettingsSearchDoc<SettingsSearchEntry> d in docs)
              if (d.value.anchor == null && d.value.trail.isEmpty) d.value,
          ]
        : SettingsSearchMatcher.search(_query, docs);
    final Map<String, SettingsSearchEntry> byId = <String, SettingsSearchEntry>{
      for (final SettingsSearchEntry e in found) e.id: e,
    };
    final AppColors c = context.colors;
    return AppSearchOverlay(
      key: const ValueKey<String>('settings_search'),
      placeholder: ShellStrings.searchSettingsPlaceholder.tr(),
      emptyText: _query.trim().isEmpty ? null : SettingsStrings.searchNoResults.tr(),
      items: <SearchOverlayItem>[
        for (final SettingsSearchEntry e in found)
          SearchOverlayItem(
            id: e.id,
            title: e.labelKey.tr(),
            icon: e.anchor == null ? AppIcons.settings : AppIcons.chevronEnd(context),
            subtitle: Text(
              settingsBreadcrumb(e),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.caption.copyWith(color: c.textMuted),
            ),
          ),
      ],
      onQuery: (String q) => setState(() => _query = q),
      onClose: () => Navigator.of(context).pop(),
      onSelect: (SearchOverlayItem item) {
        final SettingsSearchEntry? e = byId[item.id];
        if (e != null) {
          _open(e);
        }
      },
    );
  }
}
