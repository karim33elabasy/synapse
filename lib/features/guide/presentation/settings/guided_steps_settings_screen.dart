import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_write_scope.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/guide_strings.dart';
import 'package:synapse/core/strings/sync_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/guide/domain/flow_def.dart';
import 'package:synapse/features/guide/domain/guide_settings.dart';
import 'package:synapse/features/guide/presentation/manager/guided_steps_settings_cubit.dart';
import 'package:synapse/features/guide/presentation/settings/guide_flow_card.dart';
import 'package:synapse/features/guide/presentation/settings/guide_numbers_section.dart';
import 'package:synapse/features/guide/presentation/settings/guide_preview_card.dart';
import 'package:synapse/features/guide/presentation/settings/guide_samples.dart';
import 'package:synapse/features/settings/presentation/widgets/online_scope.dart';

/// Settings › Guided steps (specs/013 US6): which flows and steps the desk is shown, the warning
/// times, and a preview. Saved online only; read-only without `settings.clinic`.
class GuidedStepsSettingsScreen extends StatefulWidget {
  const GuidedStepsSettingsScreen({required this.canEdit, super.key});

  /// The member holds `settings.clinic` (the server checks again).
  final bool canEdit;

  @override
  State<GuidedStepsSettingsScreen> createState() => _GuidedStepsSettingsScreenState();
}

class _GuidedStepsSettingsScreenState extends State<GuidedStepsSettingsScreen> {
  final Map<GuideNumber, TextEditingController> _numbers = <GuideNumber, TextEditingController>{
    for (final GuideNumber n in GuideNumber.values) n: TextEditingController(),
  };
  int? _closeAt;
  bool _filled = false;

  @override
  void dispose() {
    for (final TextEditingController c in _numbers.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// Fills the fields once, from the clinic's settings when the page opens.
  void _fill(GuideSettings g) {
    if (_filled) {
      return;
    }
    _filled = true;
    _numbers[GuideNumber.longWait]!.text = g.longWaitMin?.toString() ?? '';
    _numbers[GuideNumber.closeWarn]!.text = '${g.closeWarnMin}';
    _numbers[GuideNumber.offlineWarn]!.text = '${g.offlineWarnH}';
    _numbers[GuideNumber.doctorLate]!.text = '${g.doctorLateMin}';
    _closeAt = g.closeAt;
  }

  void _save(BuildContext context) => context.read<GuidedStepsSettingsCubit>().save(
    numbers: <GuideNumber, String>{
      for (final GuideNumber n in GuideNumber.values) n: _numbers[n]!.text,
    },
    closeAt: _closeAt,
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppPageHeader(
          leading: AppIconButton(
            key: const ValueKey<String>('back_to_settings'),
            icon: AppIcons.back(context),
            tooltip: CommonStrings.back.tr(),
            onPressed: () => context.go(AppRoutes.settings),
          ),
          title: GuideStrings.settingsTitle.tr(),
        ),
        Expanded(
          child: BlocConsumer<GuidedStepsSettingsCubit, GuidedStepsSettingsState>(
            listenWhen: (GuidedStepsSettingsState a, GuidedStepsSettingsState b) =>
                a.saved != b.saved || (b.failure != null && a.failure != b.failure),
            listener: (BuildContext context, GuidedStepsSettingsState s) {
              if (s.failure != null) {
                AppToast.show(context, message: s.failure!.messageKey.tr(), tone: AppTone.danger);
              } else {
                AppToast.show(context, message: GuideStrings.settingsSaved.tr());
              }
            },
            builder: (BuildContext context, GuidedStepsSettingsState s) {
              if (!s.ready) {
                if (s.loadFailure != null) {
                  return AppErrorState(
                    message: s.loadFailure!.messageKey.tr(),
                    retryLabel: SyncStrings.retry.tr(),
                    onRetry: () => context.read<GuidedStepsSettingsCubit>().start(),
                  );
                }
                return const AppSkeleton();
              }
              _fill(s.draft!);
              return OnlineScope(
                builder: (BuildContext context, bool online) => _body(context, s, online),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _body(BuildContext context, GuidedStepsSettingsState s, bool online) {
    final AppColors c = context.colors;
    final GuidedStepsSettingsCubit cubit = context.read<GuidedStepsSettingsCubit>();
    final bool edit = widget.canEdit && LicenceWriteScope.canWrite(context);
    final Map<String, String> values = GuideSamples.values();
    final List<FlowDef> flows = <FlowDef>[
      for (final FlowDef f in s.defs!.flows)
        if (!f.key.startsWith('att_')) f,
    ];
    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s24),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSizes.formMax),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s16,
            children: <Widget>[
              AppInfoLabel(
                label: GuideStrings.settingsFlows.tr(),
                help: GuideStrings.settingsFlowsHelp.tr(),
                description: GuideStrings.settingsIntro.tr(),
                style: context.type.subtitle.copyWith(color: c.textPrimary),
              ),
              if (!widget.canEdit)
                Text(
                  GuideStrings.settingsReadOnly.tr(),
                  style: context.type.body.copyWith(color: c.warning),
                ),
              GuidePreviewCard(defs: s.defs!, settings: s.draft!),
              for (final FlowDef f in flows)
                GuideFlowCard(
                  flow: f,
                  settings: s.draft!,
                  values: values,
                  onFlow: edit ? (bool on) => cubit.setFlow(f, on) : null,
                  onStep: edit ? (StepDef step, bool on) => cubit.setStep(f, step, on) : null,
                ),
              GuideNumbersSection(
                controllers: _numbers,
                closeAt: _closeAt,
                onCloseAt: (int? m) => setState(() => _closeAt = m),
                invalid: s.invalid,
                enabled: edit,
              ),
              if (s.invalid.isNotEmpty)
                Text(
                  GuideStrings.settingsInvalid.tr(),
                  style: context.type.body.copyWith(color: c.danger),
                ),
              if (edit && !online)
                Text(
                  GuideStrings.settingsOfflineHint.tr(),
                  style: context.type.body.copyWith(color: c.warning),
                ),
              if (edit)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppButton(
                    key: const ValueKey<String>('guide_settings_save'),
                    label: CommonStrings.save.tr(),
                    isLoading: s.busy,
                    onPressed: online && !s.busy ? () => _save(context) : null,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
