import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/app_gate/domain/app_updater.dart';
import 'package:synapse/core/app_gate/domain/entities/gate_state.dart';
import 'package:synapse/core/app_gate/presentation/app_gate_cubit.dart';
import 'package:synapse/core/strings/app_gate_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/support/domain/support_info.dart';
import 'package:synapse/core/sync/domain/entities/sync_status_entity.dart';
import 'package:synapse/core/sync/manager/sync_status_cubit.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/utils/whatsapp_link.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// The full-window lock of the version gate and the offline lease: no way past it but the update or a connection.
/// It never touches the data: the reassurance line counts the changes still waiting to upload.
class GateLockScreen extends StatelessWidget {
  const GateLockScreen({required this.view, this.onOpen, super.key});

  final GateView view;

  /// Opens a support link (call, WhatsApp, email).
  final Future<void> Function(Uri uri)? onOpen;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final GateState g = view.gate;
    final bool version = g.lock == GateLock.version;
    final bool install = g.lock == GateLock.install;
    final String store = storeName(g.platform);
    final (String title, String body) = switch (g.lock) {
      GateLock.version => (AppGateStrings.versionTitle.tr(), AppGateStrings.versionBody.tr()),
      GateLock.install => (
        AppGateStrings.installTitle.tr(args: <String>[store]),
        AppGateStrings.installBody.tr(args: <String>[store]),
      ),
      GateLock.clock => (AppGateStrings.clockTitle.tr(), AppGateStrings.clockBody.tr()),
      GateLock.noLease => (AppGateStrings.offlineTitle.tr(), AppGateStrings.noLeaseBody.tr()),
      _ => (AppGateStrings.offlineTitle.tr(), AppGateStrings.offlineBody.tr()),
    };
    final String? storeUrl = g.lease?.storeUrl;
    final AppGateCubit cubit = context.read<AppGateCubit>();
    return ColoredBox(
      key: const ValueKey<String>('gate_lock_screen'),
      color: c.canvas,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsetsDirectional.all(AppSizes.s24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppSizes.dialogMax),
              child: Container(
                padding: const EdgeInsetsDirectional.all(AppSizes.s32),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(AppSizes.rLg),
                  border: Border.all(color: c.border),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSizes.s16,
                  children: <Widget>[
                    Icon(
                      version || install ? AppIcons.download : AppIcons.syncOffline,
                      size: AppSizes.s48,
                      color: version || install ? c.warning : c.danger,
                    ),
                    Semantics(
                      header: true,
                      child: Text(title, style: t.headline, textAlign: TextAlign.center),
                    ),
                    Text(
                      body,
                      style: t.body.copyWith(color: c.textSecondary),
                      textAlign: TextAlign.center,
                    ),
                    if (version) _Versions(current: g.version, required: g.requiredVersion ?? ''),
                    _Progress(view: view),
                    if (version) ...<Widget>[
                      AppButton(
                        key: const ValueKey<String>('gate_update_now'),
                        label: AppGateStrings.updateNow.tr(),
                        icon: AppIcons.download,
                        size: AppButtonSize.lg,
                        expand: true,
                        autofocus: true,
                        isLoading: view.update.busy,
                        onPressed: view.update.busy ? null : cubit.startUpdate,
                      ),
                      AppButton(
                        label: AppGateStrings.downloadSite.tr(),
                        icon: AppIcons.openExternal,
                        variant: AppButtonVariant.secondary,
                        size: AppButtonSize.lg,
                        expand: true,
                        onPressed: cubit.openWebsite,
                      ),
                    ] else if (install)
                      AppButton(
                        key: const ValueKey<String>('gate_open_store'),
                        label: AppGateStrings.openStore.tr(args: <String>[store]),
                        icon: AppIcons.openExternal,
                        size: AppButtonSize.lg,
                        expand: true,
                        autofocus: true,
                        onPressed: storeUrl == null || onOpen == null
                            ? null
                            : () => onOpen!(Uri.parse(storeUrl)),
                      )
                    else
                      AppButton(
                        key: const ValueKey<String>('gate_try_again'),
                        label: (view.checking ? AppGateStrings.checking : AppGateStrings.tryAgain)
                            .tr(),
                        icon: AppIcons.retry,
                        size: AppButtonSize.lg,
                        expand: true,
                        autofocus: true,
                        isLoading: view.checking,
                        onPressed: view.checking ? null : cubit.tryConnect,
                      ),
                    if (install)
                      AppButton(
                        label: (view.checking ? AppGateStrings.checking : AppGateStrings.tryAgain)
                            .tr(),
                        icon: AppIcons.retry,
                        variant: AppButtonVariant.secondary,
                        size: AppButtonSize.lg,
                        expand: true,
                        isLoading: view.checking,
                        onPressed: view.checking ? null : cubit.tryConnect,
                      ),
                    if (view.checkFailed && !version)
                      Text(
                        AppGateStrings.checkFailed.tr(),
                        style: t.bodyStrong.copyWith(color: c.danger),
                        textAlign: TextAlign.center,
                      ),
                    _Pending(lock: g.lock),
                    _Support(info: view.support, onOpen: onOpen),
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

class _Versions extends StatelessWidget {
  const _Versions({required this.current, required this.required});

  final String current;
  final String required;

  @override
  Widget build(BuildContext context) {
    final AppTypography t = context.type;
    return Column(
      spacing: AppSizes.s4,
      children: <Widget>[
        Text(
          AppGateStrings.versionCurrent.tr(args: <String>[current]),
          style: t.bodyStrong,
          textAlign: TextAlign.center,
        ),
        Text(
          AppGateStrings.versionRequired.tr(args: <String>[required]),
          style: t.bodyStrong.copyWith(color: context.colors.primary),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.view});

  final GateView view;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final UpdateProgress u = view.update;
    final String? text = switch (u.step) {
      UpdateStep.idle => null,
      UpdateStep.downloading => AppGateStrings.updateDownloading.tr(args: <String>['${u.percent}']),
      UpdateStep.verifying => AppGateStrings.updateVerifying.tr(),
      UpdateStep.starting => AppGateStrings.updateStarting.tr(),
      UpdateStep.opened => AppGateStrings.updateOpened.tr(),
      UpdateStep.mismatch => AppGateStrings.updateMismatch.tr(),
      UpdateStep.failed => AppGateStrings.updateFailed.tr(),
    };
    if (text == null) {
      return const SizedBox.shrink();
    }
    final bool bad = u.step == UpdateStep.mismatch || u.step == UpdateStep.failed;
    return Semantics(
      liveRegion: true,
      child: Column(
        spacing: AppSizes.s8,
        children: <Widget>[
          if (u.step == UpdateStep.downloading)
            LinearProgressIndicator(
              value: u.percent / 100,
              color: c.primary,
              backgroundColor: c.primarySoft,
            ),
          Text(
            text,
            style: context.type.body.copyWith(color: bad ? c.danger : c.textSecondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// "N changes are kept and will upload…": read from the app's sync status (waiting plus set aside).
/// The store's own name (a brand, not translated).
String storeName(String platform) => switch (platform) {
  'windows' => 'Microsoft Store',
  'android' => 'Google Play',
  _ => 'App Store',
};

class _Pending extends StatelessWidget {
  const _Pending({required this.lock});

  final GateLock lock;

  @override
  Widget build(BuildContext context) {
    SyncStatusCubit? sync;
    try {
      sync = context.read<SyncStatusCubit>();
    } on Object {
      sync = null;
    }
    if (sync == null) {
      return const SizedBox.shrink();
    }
    return BlocBuilder<SyncStatusCubit, StreamState<SyncStatusEntity>>(
      bloc: sync,
      builder: (BuildContext context, StreamState<SyncStatusEntity> s) {
        final int n = s is SuccessStreamState<SyncStatusEntity>
            ? s.data.waitingCount + s.data.issueCount
            : 0;
        final String text = n == 0
            ? AppGateStrings.pendingNone.tr()
            : switch (lock) {
                GateLock.version => AppGateStrings.pendingVersion,
                GateLock.install => AppGateStrings.pendingInstall,
                _ => AppGateStrings.pendingOffline,
              }.counted(n);
        return Row(
          spacing: AppSizes.s8,
          children: <Widget>[
            Icon(AppIcons.saved, size: AppSizes.iconDesktop, color: context.colors.success),
            Expanded(child: Text(text, style: context.type.body)),
          ],
        );
      },
    );
  }
}

class _Support extends StatelessWidget {
  const _Support({required this.info, required this.onOpen});

  final SupportInfo info;
  final Future<void> Function(Uri uri)? onOpen;

  @override
  Widget build(BuildContext context) {
    final List<(IconData, String, String, Uri?)> rows = <(IconData, String, String, Uri?)>[
      for (final SupportContact p in info.phones)
        (
          AppIcons.phone,
          AppGateStrings.supportCall.tr(),
          p.value,
          Uri(scheme: 'tel', path: p.value),
        ),
      for (final SupportContact w in info.whatsapp)
        (AppIcons.chat, AppGateStrings.supportWhatsapp.tr(), w.value, WhatsappLink.web(w.value)),
      for (final SupportContact e in info.emails)
        (
          AppIcons.mail,
          AppGateStrings.supportEmail.tr(),
          e.value,
          Uri(scheme: 'mailto', path: e.value),
        ),
    ];
    if (rows.isEmpty) {
      return const SizedBox.shrink();
    }
    final AppTypography t = context.type;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        Divider(color: context.colors.border),
        Text(AppGateStrings.supportTitle.tr(), style: t.subtitle),
        for (final (IconData icon, String action, String value, Uri? uri) in rows)
          Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              Expanded(
                child: Directionality(
                  textDirection: ui.TextDirection.ltr,
                  child: Text(value, style: t.bodyStrong, textAlign: TextAlign.start),
                ),
              ),
              AppButton(
                label: action,
                icon: icon,
                variant: AppButtonVariant.secondary,
                size: AppButtonSize.lg,
                onPressed: uri == null || onOpen == null ? null : () => onOpen!(uri),
              ),
            ],
          ),
      ],
    );
  }
}
