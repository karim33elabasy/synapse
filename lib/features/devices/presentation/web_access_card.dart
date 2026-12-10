import 'dart:async';
import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/strings/devices_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_toast.dart';

/// Settings > Devices > "Web (browser) access" (QA round D, F5): says plainly what a browser session keeps, and
/// lets the owner switch web access off for the whole clinic. Off: every signed-in browser erases its copy and signs
/// out at its next check; the apps for Windows, Mac, Android and Linux are not affected. The setting lives in
/// `organizations.settings.web_access` (server function `set_web_access`, permission devices.manage).
class WebAccessCard extends StatefulWidget {
  const WebAccessCard({required this.online, super.key});

  final bool online;

  @override
  State<WebAccessCard> createState() => _WebAccessCardState();
}

class _WebAccessCardState extends State<WebAccessCard> {
  final AppDatabase _db = getIt<AppDatabase>();
  StreamSubscription<List<DbRow>>? _sub;
  bool _allowed = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _sub = _db.watch('SELECT settings FROM organizations LIMIT 1').listen((List<DbRow> rows) {
      if (rows.isEmpty || !mounted) {
        return;
      }
      setState(() => _allowed = _parse(rows.first['settings']));
    });
  }

  static bool _parse(Object? settings) {
    try {
      final Object? decoded = settings is String ? jsonDecode(settings) : settings;
      if (decoded is Map<String, dynamic>) {
        return decoded['web_access'] != false;
      }
    } on Object {
      // Unreadable settings: web access stays on, like a clinic that never set it.
    }
    return true;
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  Future<void> _set(bool allowed) async {
    setState(() => _busy = true);
    try {
      final CurrentIdentity identity = getIt<CurrentIdentity>();
      final SupabaseClient? client = getIt<MemberSessionPool>().clientFor(identity.memberId);
      if (client == null) {
        throw StateError('no member session');
      }
      await client
          .rpc<Object?>(
            'set_web_access',
            params: <String, dynamic>{'p_org': identity.orgId, 'p_allowed': allowed},
          )
          .timeout(const Duration(seconds: 10));
      if (mounted) {
        setState(() => _allowed = allowed);
        AppToast.show(context, message: DevicesStrings.webAccessSaved.tr());
      }
    } on Object {
      if (mounted) {
        AppToast.show(context, message: DevicesStrings.webAccessFailed.tr(), tone: AppTone.danger);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return AppCard(
      key: const ValueKey<String>('web_access_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(AppIcons.info, size: 18, color: context.colors.warning),
              const SizedBox(width: AppSizes.s8),
              Expanded(child: Text(DevicesStrings.webAccessTitle.tr(), style: text.titleSmall)),
            ],
          ),
          const SizedBox(height: AppSizes.s8),
          Text(DevicesStrings.webAccessBody.tr(), style: text.bodyMedium),
          const SizedBox(height: AppSizes.s12),
          Row(
            children: <Widget>[
              Expanded(child: Text(DevicesStrings.webAccessSwitch.tr(), style: text.bodyMedium)),
              Switch(
                key: const ValueKey<String>('web_access_switch'),
                value: _allowed,
                onChanged: widget.online && !_busy ? _set : null,
              ),
            ],
          ),
          if (!_allowed) ...<Widget>[
            const SizedBox(height: AppSizes.s4),
            Text(
              DevicesStrings.webAccessOffHint.tr(),
              style: text.bodySmall?.copyWith(color: context.colors.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}
