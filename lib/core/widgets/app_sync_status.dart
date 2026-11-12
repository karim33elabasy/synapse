import 'package:flutter/material.dart';
import 'package:synapse/core/sync/domain/entities/sync_status_entity.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pressable.dart';

AppTone syncTone(SyncState s) => switch (s) {
  SyncState.needsAttention => AppTone.danger,
  SyncState.offline => AppTone.warning,
  SyncState.waiting => AppTone.info,
  SyncState.upToDate => AppTone.success,
};

IconData syncIcon(SyncState s) => switch (s) {
  SyncState.needsAttention => AppIcons.syncAttention,
  SyncState.offline => AppIcons.syncOffline,
  SyncState.waiting => AppIcons.syncWaiting,
  SyncState.upToDate => AppIcons.syncUpToDate,
};

/// The one honest sync status: what a person should believe about their work right now.
/// Shows a word and an icon (never colour alone); press opens the details panel.
class AppSyncStatus extends StatelessWidget {
  const AppSyncStatus({
    required this.state,
    required this.label,
    this.onPressed,
    this.compact = false,
    super.key,
  });

  final SyncState state;

  /// The word for the state (already translated; it carries the waiting count).
  final String label;
  final VoidCallback? onPressed;

  /// Icon only (narrow windows); the word stays as the tooltip and the screen reader label.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final ({Color fg, Color bg}) tc = toneColors(context.colors, syncTone(state));
    final Widget chip = compact
        ? Icon(syncIcon(state), size: 20, color: tc.fg)
        : AppStatusChip(label: label, tone: syncTone(state), icon: syncIcon(state));
    return Tooltip(
      message: label,
      child: AppPressable(
        onPressed: onPressed ?? () {},
        semanticLabel: label,
        builder: (BuildContext context, PressState s) => chip,
      ),
    );
  }
}

/// The details behind the status: what it means, when this PC was last in touch with the
/// clinic, and where to look when something needs attention.
class AppSyncPanel extends StatelessWidget {
  const AppSyncPanel({
    required this.state,
    required this.statusLabel,
    required this.title,
    required this.explanation,
    required this.lastContact,
    required this.closeLabel,
    this.openAttentionLabel,
    this.onOpenAttention,
    this.onClose,
    super.key,
  });

  final SyncState state;
  final String statusLabel;
  final String title;
  final String explanation;
  final String lastContact;
  final String closeLabel;
  final String? openAttentionLabel;
  final VoidCallback? onOpenAttention;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return AppDialog(
      title: title,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AppStatusChip(label: statusLabel, tone: syncTone(state), icon: syncIcon(state)),
          const SizedBox(height: AppSizes.s12),
          Text(explanation),
          const SizedBox(height: AppSizes.s12),
          Text(lastContact, style: context.type.caption.copyWith(color: c.textMuted)),
        ],
      ),
      actions: <Widget>[
        AppButton(label: closeLabel, variant: AppButtonVariant.ghost, onPressed: onClose),
        if (openAttentionLabel != null && onOpenAttention != null)
          AppButton(label: openAttentionLabel!, onPressed: onOpenAttention),
      ],
    );
  }
}
