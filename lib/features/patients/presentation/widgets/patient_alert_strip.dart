import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_alert_strip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/patients/domain/entities/alert_kind.dart';
import 'package:synapse/features/patients/domain/rules/alert_rules.dart';

/// The word for an alert kind.
String alertKindLabel(AlertKind kind) {
  return switch (kind) {
    AlertKind.allergy => PatientsStrings.alertAllergy,
    AlertKind.chronic => PatientsStrings.alertChronic,
    AlertKind.medication => PatientsStrings.alertMedication,
    AlertKind.pregnancy => PatientsStrings.alertPregnancy,
    AlertKind.other => PatientsStrings.alertOther,
  }.tr();
}

/// The patient's alerts as one red line: the text when the viewer may read it, kind words
/// when not. Shows nothing when there are no alerts.
class PatientAlertStrip extends StatelessWidget {
  const PatientAlertStrip({required this.strip, this.onView, super.key});

  final AlertStrip strip;

  /// Opens the alert list; the "View alerts" action shows only when this is set.
  final VoidCallback? onView;

  @override
  Widget build(BuildContext context) {
    if (strip.isEmpty) {
      return const SizedBox.shrink();
    }
    final List<String> parts = strip.kindsOnly
        ? strip.kinds.map(alertKindLabel).toList()
        : strip.lines;
    final String more = strip.hidden > 0
        ? ' · ${PatientsStrings.alertMore.tr(namedArgs: <String, String>{'count': '${strip.hidden}'})}'
        : '';
    return AppAlertStrip(
      message: '${parts.join(' · ')}$more',
      tone: AppAlertTone.danger,
      actionLabel: onView == null ? null : PatientsStrings.alertView.tr(),
      onAction: onView,
    );
  }
}

/// One small line of alert kind words with a warning icon, for lists (queue, Today).
/// Shows nothing when there are no kinds.
class PatientAlertBadge extends StatelessWidget {
  const PatientAlertBadge({required this.kinds, super.key});

  final List<AlertKind> kinds;

  @override
  Widget build(BuildContext context) {
    final AlertStrip strip = AlertStrip.of(alertKinds: kinds, canSeeDetails: false);
    if (strip.isEmpty) {
      return const SizedBox.shrink();
    }
    final String words = strip.kinds.map(alertKindLabel).join(' · ');
    return Semantics(
      label: words,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSizes.s4,
        children: <Widget>[
          Icon(AppIcons.warning, size: AppSizes.s16, color: context.colors.danger),
          Flexible(
            child: Text(
              words,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.caption.copyWith(color: context.colors.danger),
            ),
          ),
        ],
      ),
    );
  }
}
