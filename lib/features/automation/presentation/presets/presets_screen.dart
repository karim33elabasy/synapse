import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/automation/domain/entities/preset.dart';
import 'package:synapse/features/automation/presentation/presets/manager/presets_cubit.dart';
import 'package:synapse/features/automation/presentation/presets/widgets/apply_preset_dialog.dart';
import 'package:synapse/features/automation/presentation/presets/widgets/preset_card.dart';

/// Automation › Presets (`/automation/presets`, ui-contract "Presets", Synapse team only): the library's cards
/// grouped by specialty hint; **Apply to this clinic** shows what will be created, then makes paused flows and
/// draft rules and messages here. Online: the library is read from `platform-admin`.
class PresetsScreen extends StatelessWidget {
  const PresetsScreen({super.key});

  static Future<void> _apply(BuildContext context, Preset p) async {
    final PresetsCubit cubit = context.read<PresetsCubit>();
    final PresetApplied? made = await showApplyPresetDialog(
      context,
      preset: p,
      preview: () => cubit.preview(p),
      apply: () => cubit.apply(p),
    );
    if (made == null || !context.mounted) {
      return;
    }
    final String done = AutomationStrings.presetsApplied.tr(
      args: <String>['${made.flowIds.length}', '${made.rules}', '${made.templates}'],
    );
    AppToast.show(
      context,
      message: made.unmatched == 0
          ? done
          : '$done ${AutomationStrings.presetsAppliedUnmatched.counted(made.unmatched)}',
      tone: made.unmatched == 0 ? AppTone.success : AppTone.warning,
    );
    context.go(
      made.flowIds.isEmpty
          ? AppRoutes.automationFlows
          : AppRoutes.automationFlow(made.flowIds.first),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PresetsCubit, PresetsState>(
      builder: (BuildContext context, PresetsState s) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AppPageHeader(
            title: AutomationStrings.presetsHeader.tr(),
            help: AutomationStrings.presetsHeaderHelp.tr(),
            primaryAction: AppStatusChip(
              label: AutomationStrings.presetsTeamOnly.tr(),
              icon: AppIcons.lock,
            ),
          ),
          AppDescription(AutomationStrings.presetsDesc.tr()),
          const SizedBox(height: AppSizes.s16),
          Expanded(child: _body(context, s)),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, PresetsState s) {
    if (!s.loaded) {
      return const AppSkeleton(rows: 3);
    }
    if (s.failure != null) {
      return AppErrorState(
        message: AutomationStrings.presetsError.tr(),
        retryLabel: AutomationStrings.presetsRetry.tr(),
        onRetry: () => unawaited(context.read<PresetsCubit>().load()),
      );
    }
    if (s.presets.isEmpty) {
      return AppEmptyState(icon: AppIcons.automation, title: AutomationStrings.presetsEmpty.tr());
    }
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final Map<String, List<Preset>> groups = <String, List<Preset>>{};
    for (final Preset p in s.presets) {
      groups.putIfAbsent(p.departmentHint?.trim() ?? '', () => <Preset>[]).add(p);
    }
    final List<String> order = groups.keys.toList()
      ..sort((String a, String b) => a.isEmpty ? 1 : (b.isEmpty ? -1 : a.compareTo(b)));
    return ListView(
      children: <Widget>[
        for (final String g in order) ...<Widget>[
          Padding(
            padding: const EdgeInsetsDirectional.only(top: AppSizes.s8, bottom: AppSizes.s8),
            child: Text(
              g.isEmpty ? AutomationStrings.presetsAnySpecialty.tr() : g,
              style: t.caption.copyWith(color: c.textSecondary),
            ),
          ),
          Wrap(
            spacing: AppSizes.s12,
            runSpacing: AppSizes.s12,
            children: <Widget>[
              for (final Preset p in groups[g]!)
                SizedBox(
                  width: AppSizes.presetCard,
                  child: PresetCard(preset: p, onApply: () => unawaited(_apply(context, p))),
                ),
            ],
          ),
          const SizedBox(height: AppSizes.s16),
        ],
      ],
    );
  }
}
