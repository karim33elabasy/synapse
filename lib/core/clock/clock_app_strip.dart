import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:synapse/core/clock/clock_health.dart';
import 'package:synapse/core/licence/domain/trusted_clock.dart';
import 'package:synapse/core/strings/clock_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_alert_strip.dart';
import 'package:url_launcher/url_launcher.dart';

/// The red banner while this PC's date and time are wrong (review D item 23). It cannot be dismissed:
/// money, the cash day, approvals and check-in wait until the clock is fixed. Shows nothing otherwise.
class ClockAppStrip extends StatelessWidget {
  const ClockAppStrip({this.health, this.openSettings, super.key});

  /// The watcher; the app's own when null (a bare test shell without one shows nothing).
  final ClockHealth? health;

  /// Opens the system's date and time settings; the platform's page when null.
  final Future<void> Function()? openSettings;

  @override
  Widget build(BuildContext context) {
    final ClockHealth? h =
        health ?? (getIt.isRegistered<ClockHealth>() ? getIt<ClockHealth>() : null);
    if (h == null) {
      return const SizedBox.shrink();
    }
    return StreamBuilder<ClockCheck>(
      stream: h.stream,
      initialData: h.current,
      builder: (BuildContext context, AsyncSnapshot<ClockCheck> snap) {
        final ClockCheck c = snap.data ?? ClockCheck.fine;
        final String? message = clockMessage(c);
        if (message == null) {
          return const SizedBox.shrink();
        }
        final Future<void> Function()? open = openSettings ?? _platformSettings();
        return AppAlertStrip(
          key: const ValueKey<String>('clock_strip'),
          message: message,
          tone: AppAlertTone.danger,
          icon: Icons.schedule,
          actionLabel: open == null ? null : ClockStrings.clockOpenSettings.tr(),
          onAction: open == null
              ? null
              : () async {
                  await open();
                  await h.checkAgain();
                },
        );
      },
    );
  }

  /// The banner text for [c]; null when the clock is fine.
  static String? clockMessage(ClockCheck c) => switch (c.status) {
    ClockStatus.ok => null,
    ClockStatus.ahead => ClockStrings.clockAhead.counted(c.minutes),
    ClockStatus.behind => ClockStrings.clockBehind.counted(c.minutes),
    ClockStatus.setBack => ClockStrings.clockSetBack.tr(),
  };

  static Future<void> Function()? _platformSettings() {
    if (kIsWeb) {
      return null;
    }
    final Uri? uri = Platform.isWindows
        ? Uri.parse('ms-settings:dateandtime')
        : Platform.isMacOS
        ? Uri.parse('x-apple.systempreferences:com.apple.Date-Time-Settings.extension')
        : null;
    if (uri == null) {
      return null;
    }
    return () async {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    };
  }
}
