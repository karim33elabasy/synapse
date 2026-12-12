import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/alerts/domain/alert_entity.dart';
import 'package:synapse/core/alerts/manager/alerts_cubit.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/shell_strings.dart';
import 'package:synapse/core/strings/tts_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/tts/domain/tts_status.dart';
import 'package:synapse/core/tts/manager/tts_cubit.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_glass.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_value_text.dart';

/// The bell in the top bar: a count of unread alerts and a list that opens under it.
class AlertsBell extends StatelessWidget {
  const AlertsBell({super.key});

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AlertsCubit cubit = context.watch<AlertsCubit>();
    final int unread = cubit.unread;
    final TtsCubit? tts = _tts(context);
    if (tts == null) {
      return _bell(context, c, unread, busy: false);
    }
    return BlocBuilder<TtsCubit, TtsState>(
      bloc: tts,
      buildWhen: (TtsState a, TtsState b) => a.status.isBusy != b.status.isBusy,
      builder: (BuildContext context, TtsState s) =>
          _bell(context, c, unread, busy: s.status.isBusy),
    );
  }

  Widget _bell(BuildContext context, AppColors c, int unread, {required bool busy}) {
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        AppIconButton(
          key: const ValueKey<String>('alerts_bell'),
          icon: AppIcons.bell,
          tooltip: ShellStrings.alertsTitle.tr(),
          onPressed: () => _open(context),
        ),
        if (unread == 0 && busy)
          PositionedDirectional(
            top: 10,
            end: 11,
            child: IgnorePointer(
              child: Container(
                key: const ValueKey<String>('voice_download_badge'),
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle),
              ),
            ),
          ),
        if (unread > 0)
          PositionedDirectional(
            top: 2,
            end: 2,
            child: IgnorePointer(
              child: Container(
                key: const ValueKey<String>('alerts_badge'),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(color: c.danger, borderRadius: BorderRadius.circular(8)),
                child: Text(
                  '$unread',
                  style: context.type.caption.copyWith(color: c.onPrimary, fontSize: 10),
                ),
              ),
            ),
          ),
      ],
    );
  }

  void _open(BuildContext context) {
    final AlertsCubit cubit = context.read<AlertsCubit>();
    final TtsCubit? tts = _tts(context);
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: AppColors.transparent,
      pageBuilder: (BuildContext dialogContext, _, _) {
        return BlocProvider<AlertsCubit>.value(
          value: cubit,
          child: _AlertsPanel(tts: tts),
        );
      },
    );
    cubit.markAllRead();
  }
}

class _AlertsPanel extends StatelessWidget {
  const _AlertsPanel({this.tts});

  final TtsCubit? tts;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final List<AlertEntity> alerts = context.watch<AlertsCubit>().state;
    return Align(
      alignment: AlignmentDirectional.topEnd,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(top: AppSizes.topBarHeight, end: AppSizes.s24),
        child: Material(
          color: AppColors.transparent,
          child: SizedBox(
            width: 380,
            child: AppGlass(
              kind: GlassKind.overlay,
              radius: BorderRadius.circular(AppSizes.rLg),
              shadowLevel: 2,
              padding: const EdgeInsets.all(AppSizes.s16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      ShellStrings.alertsTitle.tr(),
                      style: context.type.subtitle.copyWith(color: c.textPrimary),
                    ),
                    const SizedBox(height: AppSizes.s12),
                    if (tts != null) _VoiceDownloadRow(cubit: tts!),
                    if (alerts.isEmpty)
                      Text(
                        ShellStrings.alertsEmpty.tr(),
                        style: context.type.body.copyWith(color: c.textMuted),
                      )
                    else
                      Flexible(
                        child: ListView(
                          shrinkWrap: true,
                          children: <Widget>[
                            for (final AlertEntity a in alerts)
                              Padding(
                                padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
                                child: _AlertLine(alert: a),
                              ),
                          ],
                        ),
                      ),
                    AppButton(
                      label: CommonStrings.close.tr(),
                      variant: AppButtonVariant.ghost,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One alert in the list; one with a route opens it when pressed (the day's summary, specs/015).
class _AlertLine extends StatelessWidget {
  const _AlertLine({required this.alert});

  final AlertEntity alert;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AlertEntity a = alert;
    final Widget body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          trCounted(a.titleKey, a.titleArgs),
          style: context.type.bodyStrong.copyWith(
            color: a.route == null ? c.textPrimary : c.primary,
          ),
        ),
        if (a.bodyKey != null)
          Text(
            trCounted(a.bodyKey!, a.bodyArgs),
            style: context.type.body.copyWith(color: c.textSecondary),
          ),
        AppDateText(
          a.createdAt,
          withTime: true,
          style: context.type.caption.copyWith(color: c.textMuted),
        ),
      ],
    );
    final String? route = a.route;
    if (route == null) {
      return body;
    }
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        key: ValueKey<String>('alert_open_${a.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          final GoRouter? router = GoRouter.maybeOf(context);
          Navigator.of(context).pop();
          router?.go(route);
        },
        child: body,
      ),
    );
  }
}

/// The TTS cubit when the app has one (tests of the shell alone have none).
TtsCubit? _tts(BuildContext context) {
  try {
    return BlocProvider.of<TtsCubit>(context);
  } on ProviderNotFoundException {
    return null;
  } on FlutterError {
    return null;
  }
}

/// The voice download under way, in the alerts panel: progress and Cancel.
class _VoiceDownloadRow extends StatelessWidget {
  const _VoiceDownloadRow({required this.cubit});

  final TtsCubit cubit;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return BlocBuilder<TtsCubit, TtsState>(
      bloc: cubit,
      buildWhen: (TtsState a, TtsState b) => a.status != b.status,
      builder: (BuildContext context, TtsState s) {
        final TtsStatus st = s.status;
        if (!st.isBusy) {
          return const SizedBox.shrink();
        }
        final bool downloading = st.phase == TtsPhase.downloading;
        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                downloading
                    ? TtsStrings.statusDownloading.tr(
                        args: <String>['${(st.progress * 100).round()}'],
                      )
                    : st.phase == TtsPhase.installing
                    ? TtsStrings.statusInstalling.tr()
                    : TtsStrings.statusLoading.tr(),
                style: context.type.bodyStrong.copyWith(color: c.textPrimary),
              ),
              const SizedBox(height: AppSizes.s8),
              // Explicit colours: the theme's default track is close to the bar's colour, so a
              // determinate bar read as full from the start.
              LinearProgressIndicator(
                key: const ValueKey<String>('voice_download_progress'),
                value: downloading ? st.progress.clamp(0, 1).toDouble() : null,
                minHeight: AppSizes.s4,
                color: c.primary,
                backgroundColor: c.surfaceSunken,
                borderRadius: BorderRadius.circular(AppSizes.s4),
              ),
              if (downloading && cubit.canCancelDownload)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: AppButton(
                    key: const ValueKey<String>('voice_download_cancel'),
                    label: CommonStrings.cancel.tr(),
                    variant: AppButtonVariant.ghost,
                    onPressed: () => cubit.cancelDownload(),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
