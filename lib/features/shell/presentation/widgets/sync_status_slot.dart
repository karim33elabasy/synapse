import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/db/practice_sandbox.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/core/strings/sync_strings.dart';
import 'package:synapse/core/sync/domain/entities/sync_status_entity.dart';
import 'package:synapse/core/sync/manager/sync_status_cubit.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_sync_status.dart';
import 'package:synapse/core/widgets/app_toast.dart';

/// The word for a sync status (the waiting count is part of it).
String syncLabel(SyncStatusEntity s) => switch (s.state) {
  SyncState.needsAttention => SyncStrings.needsAttention.tr(),
  SyncState.offline => SyncStrings.offline.tr(),
  SyncState.waiting => SyncStrings.waiting.counted(s.waitingCount),
  SyncState.upToDate => SyncStrings.upToDate.tr(),
};

/// The sync status in the top bar. Press opens the panel with the details.
class SyncStatusSlot extends StatelessWidget {
  const SyncStatusSlot({required this.compact, this.onOpenAttention, super.key});

  final bool compact;

  /// Opens "Needs attention" (offered in the panel only when something needs it).
  final VoidCallback? onOpenAttention;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<SyncStatusCubit, StreamState<SyncStatusEntity>>(
      // A change the clinic did not take is undone on screen by the next download: say so at once,
      // so nobody thinks it was saved.
      listenWhen: (StreamState<SyncStatusEntity> a, StreamState<SyncStatusEntity> b) =>
          a is SuccessStreamState<SyncStatusEntity> &&
          b is SuccessStreamState<SyncStatusEntity> &&
          b.data.issueCount > a.data.issueCount,
      listener: (BuildContext context, StreamState<SyncStatusEntity> _) => AppToast.show(
        context,
        message: SyncStrings.changeSetAsideToast.tr(),
        tone: AppTone.warning,
        actionLabel: onOpenAttention == null ? null : SyncStrings.openAttention.tr(),
        onAction: onOpenAttention,
      ),
      builder: (BuildContext context, StreamState<SyncStatusEntity> state) {
        final SyncStatusEntity status = state is SuccessStreamState<SyncStatusEntity>
            ? state.data
            : const SyncStatusEntity(state: SyncState.offline);
        // On the practice copy nothing is sent to the clinic.
        final bool practice = PracticeSandbox.active.value;
        return KeyedSubtree(
          key: const ValueKey<String>('sync_status'),
          child: AppSyncStatus(
            state: practice ? SyncState.offline : status.state,
            label: practice ? SetupStrings.practiceNotSyncing.tr() : syncLabel(status),
            compact: compact,
            onPressed: () => _openPanel(context, status),
          ),
        );
      },
    );
  }

  void _openPanel(BuildContext context, SyncStatusEntity status) {
    final String? last = status.lastContactAt == null
        ? null
        : '${AppFormat.date(status.lastContactAt!.toLocal(), context.locale.languageCode)}, ${AppFormat.time(status.lastContactAt!.toLocal(), context.locale.languageCode)}';
    showDialog<void>(
      context: context,
      barrierColor: context.colors.scrim,
      builder: (BuildContext dialogContext) => AppSyncPanel(
        state: status.state,
        statusLabel: syncLabel(status),
        title: SyncStrings.panelTitle.tr(),
        explanation: switch (status.state) {
          SyncState.needsAttention => SyncStrings.panelAttention.tr(),
          SyncState.offline => SyncStrings.panelOffline.tr(),
          SyncState.waiting => SyncStrings.panelWaiting.tr(),
          SyncState.upToDate => SyncStrings.panelUpToDate.tr(),
        },
        lastContact: last == null
            ? SyncStrings.neverContacted.tr()
            : SyncStrings.lastContact.tr(args: <String>[last]),
        closeLabel: SyncStrings.close.tr(),
        openAttentionLabel: status.state == SyncState.needsAttention
            ? SyncStrings.openAttention.tr()
            : null,
        onClose: () => Navigator.of(dialogContext).pop(),
        onOpenAttention: onOpenAttention == null
            ? null
            : () {
                Navigator.of(dialogContext).pop();
                onOpenAttention!();
              },
      ),
    );
  }
}
