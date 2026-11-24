import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/settings/presentation/manager/messaging_rules_cubit.dart';
import 'package:synapse/features/settings/presentation/widgets/messaging_rules_form.dart';

/// Settings › Messaging rules (specs/017 T031, ui-contract "Settings › Messages"): quiet hours, the weekly and
/// marketing limits, the daily spending cap (read-only: the Synapse team sets it), the owner's "spent today / this
/// month" line (the only place a clinic sees spend, decision 2), test numbers, **Stop all automatic messages** and
/// the Rate now limit (read-only). Edited with `automation.manage`; works offline.
class MessagingRulesScreen extends StatelessWidget {
  const MessagingRulesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MessagingRulesCubit, MessagingRulesState>(
      buildWhen: (MessagingRulesState a, MessagingRulesState b) =>
          a.loaded != b.loaded || (a.rules == null) != (b.rules == null),
      builder: (BuildContext context, MessagingRulesState s) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AppPageHeader(
            leading: AppIconButton(
              key: const ValueKey<String>('back_to_settings'),
              icon: AppIcons.back(context),
              tooltip: CommonStrings.back.tr(),
              onPressed: () => context.go(AppRoutes.settings),
            ),
            title: AutomationStrings.rulesTitle.tr(),
            subtitle: AutomationStrings.rulesDesc.tr(),
            help: AutomationStrings.rulesHelp.tr(),
          ),
          Expanded(
            child: !s.loaded
                ? const AppSkeleton(rows: 6)
                : s.rules == null
                ? AppEmptyState(icon: AppIcons.chat, title: AutomationStrings.rulesNotReady.tr())
                : SingleChildScrollView(
                    padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s24),
                    child: Align(
                      alignment: AlignmentDirectional.topStart,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: AppSizes.formMax),
                        child: MessagingRulesForm(initial: s.rules!),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
