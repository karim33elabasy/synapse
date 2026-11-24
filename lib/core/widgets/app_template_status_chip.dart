import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// A message template's state at Meta for one clinic (specs/017 data-model `message_templates.status`).
enum AppTemplateStatus {
  draft('draft'),
  submitted('submitted'),
  approved('approved'),
  rejected('rejected'),
  paused('paused'),
  disabled('disabled'),
  archived('archived');

  const AppTemplateStatus(this.code);

  final String code;

  static AppTemplateStatus fromCode(String? code) =>
      values.firstWhere((AppTemplateStatus s) => s.code == code, orElse: () => draft);

  String get word => switch (this) {
    draft => AutomationStrings.templateStatusDraft.tr(),
    submitted => AutomationStrings.templateStatusSubmitted.tr(),
    approved => AutomationStrings.templateStatusApproved.tr(),
    rejected => AutomationStrings.templateStatusRejected.tr(),
    paused => AutomationStrings.templateStatusPaused.tr(),
    disabled => AutomationStrings.templateStatusDisabled.tr(),
    archived => AutomationStrings.templateStatusArchived.tr(),
  };

  IconData get icon => switch (this) {
    draft => AppIcons.draft,
    submitted => AppIcons.submitted,
    approved => AppIcons.checkCircle,
    rejected => AppIcons.close,
    paused => AppIcons.paused,
    disabled => AppIcons.disabled,
    archived => AppIcons.archived,
  };

  AppTone get tone => switch (this) {
    draft || archived => AppTone.neutral,
    submitted => AppTone.info,
    approved => AppTone.success,
    paused => AppTone.warning,
    rejected || disabled => AppTone.danger,
  };
}

/// Word + icon + tone, so the state never rests on colour alone (ui-contract.md). A rejection's [reason] from Meta
/// shows on hover and is read aloud.
class AppTemplateStatusChip extends StatelessWidget {
  const AppTemplateStatusChip(this.status, {this.reason, super.key});

  final AppTemplateStatus status;
  final String? reason;

  @override
  Widget build(BuildContext context) {
    final String? why = reason;
    final Widget chip = Semantics(
      label: <String>[
        AutomationStrings.templateStatusSemantics.tr(args: <String>[status.word]),
        if (why != null && why.isNotEmpty) why,
      ].join('. '),
      excludeSemantics: true,
      child: AppStatusChip(label: status.word, tone: status.tone, icon: status.icon),
    );
    if (why == null || why.isEmpty) {
      return chip;
    }
    return Tooltip(message: why, waitDuration: const Duration(milliseconds: 400), child: chip);
  }
}
