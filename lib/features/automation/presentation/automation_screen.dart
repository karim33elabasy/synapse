import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_tabs.dart';

/// The tabs of Automation; Presets shows for the Synapse team only (US7).
enum AutomationTab {
  flows(AppRoutes.automationFlows),
  rules(AppRoutes.automationRules),
  messages(AppRoutes.automationMessages),
  presets(AppRoutes.automationPresets),
  nextSteps(AppRoutes.automationNextSteps);

  const AutomationTab(this.route);

  final String route;

  String get label => switch (this) {
    flows => AutomationStrings.flowsTitle,
    rules => AutomationStrings.ruleTitle,
    messages => AutomationStrings.msgTitle,
    presets => AutomationStrings.presetsTab,
    nextSteps => AutomationStrings.nextTitle,
  }.tr();
}

/// Automation (`/automation`, ui-contract "/automation"): the tabs, each in the URL (`/automation/flows`,
/// `/automation/rules`, `/automation/messages`, `/automation/presets`, `/automation/next-steps`), above the chosen
/// tab's page.
class AutomationScreen extends StatelessWidget {
  const AutomationScreen({required this.tab, required this.child, this.presets = false, super.key});

  final AutomationTab tab;
  final Widget child;

  /// The Synapse team's Presets tab is shown.
  final bool presets;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppTabs<AutomationTab>(
          key: const ValueKey<String>('automation_tabs'),
          tabs: <AppTab<AutomationTab>>[
            for (final AutomationTab t in AutomationTab.values)
              if (t != AutomationTab.presets || presets)
                AppTab<AutomationTab>(value: t, label: t.label),
          ],
          value: tab,
          onChanged: (AutomationTab t) => context.go(t.route),
        ),
        const SizedBox(height: AppSizes.s16),
        Expanded(child: child),
      ],
    );
  }
}
