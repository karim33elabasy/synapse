import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/tts_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/tts/domain/tts_settings.dart';
import 'package:synapse/core/tts/domain/tts_status.dart';
import 'package:synapse/core/tts/domain/tts_voice.dart';
import 'package:synapse/core/tts/manager/tts_cubit.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';

/// The voices' state on this PC with what can be done about it: download (with progress),
/// install from a file, try again.
class VoiceStatusBar extends StatelessWidget {
  const VoiceStatusBar({required this.cubit, required this.onPickFile, super.key});

  final TtsCubit cubit;
  final Future<void> Function() onPickFile;

  /// Download size of the chosen voices that are not on the PC yet, in MB.
  static int missingMb(TtsSettings s, Set<String> installed) {
    final int bytes = TtsVoices.missingPacks(<String>[
      s.arabicVoice,
      s.englishVoice,
    ], installed).fold<int>(0, (int a, TtsVoicePack p) => a + p.archiveBytes);
    return (bytes / 1000000).round();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return BlocBuilder<TtsCubit, TtsState>(
      bloc: cubit,
      buildWhen: (TtsState a, TtsState b) => a.status != b.status || a.settings != b.settings,
      builder: (BuildContext context, TtsState s) {
        final TtsStatus st = s.status;
        final int mb = missingMb(s.settings, st.installed);
        final (String text, AppTone tone) = switch (st.phase) {
          TtsPhase.ready => (TtsStrings.statusReady.tr(), AppTone.success),
          TtsPhase.missing => (TtsStrings.statusMissing.tr(args: <String>['$mb']), AppTone.warning),
          TtsPhase.downloading => (
            TtsStrings.statusDownloading.tr(args: <String>['${(st.progress * 100).round()}']),
            AppTone.info,
          ),
          TtsPhase.installing => (TtsStrings.statusInstalling.tr(), AppTone.info),
          TtsPhase.loading => (TtsStrings.statusLoading.tr(), AppTone.info),
          TtsPhase.failed => (TtsStrings.statusFailed.tr(), AppTone.danger),
          TtsPhase.unsupported => (TtsStrings.statusUnsupported.tr(), AppTone.neutral),
        };
        final bool canFetch =
            (st.phase == TtsPhase.missing || st.phase == TtsPhase.failed || mb > 0) &&
            !st.isBusy &&
            st.phase != TtsPhase.unsupported;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s8,
          children: <Widget>[
            Row(
              children: <Widget>[
                AppStatusChip(key: const ValueKey<String>('tts_status'), label: text, tone: tone),
              ],
            ),
            if (st.phase == TtsPhase.downloading)
              Container(
                height: AppSizes.s4,
                alignment: AlignmentDirectional.centerStart,
                decoration: BoxDecoration(
                  color: c.surfaceSunken,
                  borderRadius: BorderRadius.circular(AppSizes.s4),
                ),
                child: FractionallySizedBox(
                  widthFactor: st.progress.clamp(0, 1).toDouble(),
                  child: Container(
                    decoration: BoxDecoration(
                      color: c.primary,
                      borderRadius: BorderRadius.circular(AppSizes.s4),
                    ),
                  ),
                ),
              ),
            if (st.messageKey != null &&
                (st.phase == TtsPhase.failed || st.detail != null))
              Text(
                st.detail == null ? st.messageKey!.tr() : '${st.messageKey!.tr()} (${st.detail})',
                style: context.type.caption.copyWith(color: c.danger),
              ),
            if (canFetch)
              Wrap(
                spacing: AppSizes.s8,
                runSpacing: AppSizes.s8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  if (mb > 0)
                    AppButton(
                      key: const ValueKey<String>('tts_download'),
                      label:
                          '${TtsStrings.download.tr()} (${TtsStrings.sizeMb.tr(args: <String>['$mb'])})',
                      icon: AppIcons.download,
                      onPressed: () => unawaited(cubit.download()),
                    ),
                  AppButton(
                    key: const ValueKey<String>('tts_install_file'),
                    label: TtsStrings.installFile.tr(),
                    icon: AppIcons.fileImport,
                    variant: AppButtonVariant.secondary,
                    onPressed: () => unawaited(onPickFile()),
                  ),
                  AppInfoTip(
                    title: TtsStrings.installFile.tr(),
                    body: TtsStrings.installFileInfo.tr(),
                  ),
                  if (st.phase == TtsPhase.failed && mb == 0)
                    AppButton(
                      key: const ValueKey<String>('tts_retry'),
                      label: TtsStrings.retry.tr(),
                      icon: AppIcons.retry,
                      variant: AppButtonVariant.ghost,
                      onPressed: () => unawaited(cubit.retry()),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}
