import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/tags/domain/entities/engagement_settings.dart';
import 'package:synapse/features/tags/presentation/manager/temperature_settings_cubit.dart';

/// Settings › Temperature (specs/016 ui-contract, `tags.manage`): the five thresholds of the
/// temperature with a description each, and (specs/017 T050) the weight of the AI rating and the Ready and
/// Interested minimums, with the clinic's own AI rating switch (owner's decision 2026-11-25: shown off and disabled
/// while the Synapse team has the feature off); a live count ("With these numbers: 14 ready, 61 interested, 230 quiet") and **Back to
/// defaults**. Saving writes the clinic's row; the clinic then recomputes everyone's temperature.
class TemperatureSettingsScreen extends StatelessWidget {
  const TemperatureSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<TemperatureSettingsCubit, TemperatureSettingsState>(
      buildWhen: (TemperatureSettingsState a, TemperatureSettingsState b) => a.loaded != b.loaded,
      builder: (BuildContext context, TemperatureSettingsState s) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AppPageHeader(
            leading: AppIconButton(
              key: const ValueKey<String>('back_to_settings'),
              icon: AppIcons.back(context),
              tooltip: CommonStrings.back.tr(),
              onPressed: () => context.go(AppRoutes.settings),
            ),
            title: InboxStrings.termsTemperature.tr(),
            subtitle: InboxStrings.temperatureSettingsDesc.tr(),
            help: InboxStrings.temperatureSettingsHelp.tr(),
          ),
          Expanded(
            child: !s.loaded
                ? const AppSkeleton(rows: 5)
                : SingleChildScrollView(
                    padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s24),
                    child: Align(
                      alignment: AlignmentDirectional.topStart,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: AppSizes.formMax),
                        child: _Form(initial: s.saved),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// The labels of one threshold: its name and what it means.
(String, String) temperatureFieldText(EngagementField f) => switch (f) {
  EngagementField.hotReplyMinutes => (
    InboxStrings.temperatureHotMinutes,
    InboxStrings.temperatureHotMinutesDesc,
  ),
  EngagementField.hotWithinDays => (
    InboxStrings.temperatureHotDays,
    InboxStrings.temperatureHotDaysDesc,
  ),
  EngagementField.readsNoReplyAfter => (
    InboxStrings.temperatureReadsAfter,
    InboxStrings.temperatureReadsAfterDesc,
  ),
  EngagementField.doesNotReadAfter => (
    InboxStrings.temperatureNotReadAfter,
    InboxStrings.temperatureNotReadAfterDesc,
  ),
  EngagementField.coldAfterDays => (
    InboxStrings.temperatureColdDays,
    InboxStrings.temperatureColdDaysDesc,
  ),
  EngagementField.intentWeight => (
    InboxStrings.temperatureIntentWeight,
    InboxStrings.temperatureIntentWeightDesc,
  ),
  EngagementField.hotMin => (InboxStrings.temperatureHotMin, InboxStrings.temperatureHotMinDesc),
  EngagementField.warmMin => (InboxStrings.temperatureWarmMin, InboxStrings.temperatureWarmMinDesc),
};

/// Why a typed number is refused: out of range, or Interested not below Ready.
String? temperatureFieldError(
  EngagementField f,
  Map<EngagementField, String> text,
  Set<EngagementField> bad,
) {
  if (!bad.contains(f)) {
    return null;
  }
  if (f == EngagementField.warmMin &&
      EngagementSettings.orderBroken(text) &&
      f.accepts(int.tryParse(text[f] ?? ''))) {
    return InboxStrings.temperatureMinOrder.tr();
  }
  return InboxStrings.temperatureInvalid.tr(args: <String>['${f.min}', '${f.max}']);
}

class _Form extends StatefulWidget {
  const _Form({required this.initial});

  final EngagementSettings initial;

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  late final Map<EngagementField, TextEditingController> _c =
      <EngagementField, TextEditingController>{
        for (final EngagementField f in EngagementField.values)
          f: TextEditingController(text: '${widget.initial.valueOf(f)}'),
      };

  Map<EngagementField, String> get _text => <EngagementField, String>{
    for (final MapEntry<EngagementField, TextEditingController> e in _c.entries)
      e.key: e.value.text,
  };

  @override
  void dispose() {
    for (final TextEditingController c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _reset(TemperatureSettingsCubit cubit) async {
    final bool ok = await showAppConfirm(
      context,
      title: InboxStrings.temperatureReset.tr(),
      body: InboxStrings.temperatureResetConfirm.tr(),
      confirmLabel: InboxStrings.temperatureReset.tr(),
      cancelLabel: CommonStrings.cancel.tr(),
    );
    if (!ok || !mounted) {
      return;
    }
    for (final EngagementField f in EngagementField.values) {
      _c[f]!.text = '${f.fallback}';
    }
    cubit.edited(_text);
  }

  Future<void> _setAi(TemperatureSettingsCubit cubit, bool on) async {
    final bool ok = await cubit.setAi(on);
    if (ok && mounted) {
      AppToast.show(
        context,
        message: (on ? InboxStrings.temperatureAiOn : InboxStrings.temperatureAiOff).tr(),
        tone: AppTone.success,
      );
    }
  }

  Future<void> _save(TemperatureSettingsCubit cubit) async {
    final bool ok = await cubit.save(_text);
    if (ok && mounted) {
      AppToast.show(context, message: InboxStrings.temperatureSaved.tr(), tone: AppTone.success);
    }
  }

  @override
  Widget build(BuildContext context) {
    final TemperatureSettingsCubit cubit = context.read<TemperatureSettingsCubit>();
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return BlocBuilder<TemperatureSettingsCubit, TemperatureSettingsState>(
      builder: (BuildContext context, TemperatureSettingsState s) {
        final TemperatureCounts? n = s.counts;
        final bool can = cubit.canEdit && !s.busy;
        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s16,
            children: <Widget>[
              for (final EngagementField f in EngagementField.values) ...<Widget>[
                if (f == EngagementField.intentWeight) ...<Widget>[
                  Text(
                    InboxStrings.temperatureIntentTitle.tr(),
                    style: t.subtitle.copyWith(color: c.textPrimary),
                  ),
                  Text(
                    InboxStrings.temperatureIntentDesc.tr(),
                    style: t.caption.copyWith(color: c.textSecondary),
                  ),
                  if (s.ai != null)
                    AppCheckbox(
                      key: const ValueKey<String>('temperature_ai_rating'),
                      value: s.ai!.effective,
                      label: InboxStrings.temperatureAiSwitch.tr(),
                      description: InboxStrings.temperatureAiSwitchDesc.tr(),
                      help: InboxStrings.temperatureAiSwitchHelp.tr(),
                      disabledReason: s.ai!.platformOn
                          ? null
                          : InboxStrings.temperatureAiPlatformOff.tr(),
                      onChanged: cubit.canEdit && s.ai!.platformOn && !s.aiBusy
                          ? (bool v) => unawaited(_setAi(cubit, v))
                          : null,
                    ),
                ],
                AppTextField(
                  key: ValueKey<String>('temperature_${f.column}'),
                  controller: _c[f],
                  label: temperatureFieldText(f).$1.tr(),
                  description: temperatureFieldText(f).$2.tr(),
                  help: InboxStrings.temperatureDefaultTip.tr(args: <String>['${f.fallback}']),
                  errorText: temperatureFieldError(f, _text, s.invalid),
                  kind: AppTextFieldKind.number,
                  enabled: cubit.canEdit,
                  onChanged: (_) => cubit.edited(_text),
                ),
              ],
              Text(
                n == null
                    ? ''
                    : InboxStrings.temperatureLiveCount.tr(
                        args: <String>['${n.hot}', '${n.warm}', '${n.cold}'],
                      ),
                key: const ValueKey<String>('temperature_live_count'),
                style: t.bodyStrong.copyWith(color: c.textPrimary),
              ),
              if (s.failure != null)
                Text(s.failure!.messageKey.tr(), style: t.caption.copyWith(color: c.danger)),
              if (cubit.canEdit)
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: AppSizes.s8,
                  runSpacing: AppSizes.s8,
                  children: <Widget>[
                    AppButton(
                      key: const ValueKey<String>('temperature_reset'),
                      label: InboxStrings.temperatureReset.tr(),
                      icon: AppIcons.undo,
                      variant: AppButtonVariant.secondary,
                      onPressed: can ? () => unawaited(_reset(cubit)) : null,
                    ),
                    AppButton(
                      key: const ValueKey<String>('temperature_save'),
                      label: CommonStrings.save.tr(),
                      isLoading: s.busy,
                      onPressed: can && s.invalid.isEmpty ? () => unawaited(_save(cubit)) : null,
                      disabledReason: EngagementSettings.orderBroken(_text)
                          ? InboxStrings.temperatureMinOrder.tr()
                          : InboxStrings.temperatureInvalid.tr(
                              args: <String>['0', '${EngagementField.coldAfterDays.max}'],
                            ),
                    ),
                  ],
                )
              else
                Text(
                  InboxStrings.settingsReadOnly.tr(),
                  style: t.caption.copyWith(color: c.textMuted),
                ),
            ],
          ),
        );
      },
    );
  }
}
