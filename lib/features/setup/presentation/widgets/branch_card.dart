import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/setup_branches_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/setup/domain/branch_entities.dart';

/// One branch: name, code (with a lock once it is on receipts), address, phone, its PCs as chips
/// "A · Reception · seen 2 min ago" and the doctors who work there.
class BranchCard extends StatelessWidget {
  const BranchCard({
    required this.branch,
    required this.now,
    required this.canTurnOff,
    required this.enabled,
    required this.onEdit,
    required this.onTurnOff,
    required this.onTurnOn,
    super.key,
  });

  final BranchInfo branch;
  final DateTime now;

  /// False for the only active branch: the clinic needs one.
  final bool canTurnOff;

  /// False while a change is on its way.
  final bool enabled;
  final VoidCallback onEdit;
  final VoidCallback onTurnOff;
  final VoidCallback onTurnOn;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final BranchInfo b = branch;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              Icon(AppIcons.branch, size: AppSizes.iconDesktop, color: c.textSecondary),
              Flexible(
                child: Text(b.name, style: t.title, overflow: TextOverflow.ellipsis),
              ),
              if (!b.isActive) AppStatusChip(label: SetupBranchesStrings.offTag.tr()),
              const Spacer(),
              ..._actions(),
            ],
          ),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Tooltip(
                message: b.codeLocked ? SetupBranchesStrings.lockedHint.tr() : '',
                child: AppStatusChip(
                  key: ValueKey<String>('branch_code_${b.id}'),
                  label: SetupBranchesStrings.codeLine.tr(args: <String>[b.code]),
                  tone: AppTone.primary,
                  icon: b.codeLocked ? AppIcons.lock : null,
                ),
              ),
              if (b.phone.isNotEmpty) _Detail(icon: AppIcons.phone, text: b.phone, ltr: true),
              if (b.address.isNotEmpty) _Detail(icon: AppIcons.info, text: b.address),
            ],
          ),
          Text(SetupBranchesStrings.pcsTitle.tr(), style: t.label.copyWith(color: c.textSecondary)),
          if (b.devices.isEmpty)
            Text(
              SetupBranchesStrings.noPc.tr(),
              key: ValueKey<String>('branch_no_pc_${b.id}'),
              style: t.body.copyWith(color: c.textSecondary),
            )
          else
            Wrap(
              spacing: AppSizes.s8,
              runSpacing: AppSizes.s8,
              children: <Widget>[
                for (final BranchDevice d in b.devices)
                  AppStatusChip(
                    key: ValueKey<String>('branch_pc_${d.id}'),
                    icon: AppIcons.pc,
                    label: SetupBranchesStrings.pcChip.tr(
                      args: <String>[d.code, d.name, seenText(d.lastSeenAt, now)],
                    ),
                  ),
              ],
            ),
          if (b.doctorNames.isNotEmpty)
            Text(
              SetupBranchesStrings.doctorsHere.tr(
                args: <String>[b.doctorNames.join(SetupBranchesStrings.nameSeparator.tr())],
              ),
              style: t.caption.copyWith(color: c.textSecondary),
            ),
        ],
      ),
    );
  }

  List<Widget> _actions() {
    final String id = branch.id;
    return <Widget>[
      AppButton(
        key: ValueKey<String>('branch_edit_$id'),
        label: SetupBranchesStrings.edit.tr(),
        icon: AppIcons.edit,
        variant: AppButtonVariant.ghost,
        onPressed: enabled && branch.isActive ? onEdit : null,
      ),
      if (branch.isActive && canTurnOff)
        AppButton(
          key: ValueKey<String>('branch_turn_off_$id'),
          label: SetupBranchesStrings.turnOff.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: enabled ? onTurnOff : null,
        ),
      if (!branch.isActive)
        AppButton(
          key: ValueKey<String>('branch_turn_on_$id'),
          label: SetupBranchesStrings.turnOn.tr(),
          variant: AppButtonVariant.soft,
          onPressed: enabled ? onTurnOn : null,
        ),
    ];
  }

  /// "seen just now", "seen 2 min ago", "seen 3 h ago", "seen 4 days ago" or "not seen yet".
  static String seenText(DateTime? seen, DateTime now) {
    if (seen == null) {
      return SetupBranchesStrings.neverSeen.tr();
    }
    final Duration ago = now.difference(seen);
    if (ago.inMinutes < 1) {
      return SetupBranchesStrings.seenNow.tr();
    }
    if (ago.inMinutes < 60) {
      return SetupBranchesStrings.seenMinutes.tr(args: <String>['${ago.inMinutes}']);
    }
    if (ago.inHours < 24) {
      return SetupBranchesStrings.seenHours.tr(args: <String>['${ago.inHours}']);
    }
    return SetupBranchesStrings.seenDays.counted(ago.inDays);
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.icon, required this.text, this.ltr = false});

  final IconData icon;
  final String text;
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSizes.s4,
      children: <Widget>[
        Icon(icon, size: AppSizes.iconDesktop, color: c.textSecondary),
        Flexible(
          child: Text(
            text,
            textDirection: ltr ? ui.TextDirection.ltr : null,
            style: context.type.body.copyWith(color: c.textSecondary),
          ),
        ),
      ],
    );
  }
}
