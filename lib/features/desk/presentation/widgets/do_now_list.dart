import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/features/desk/domain/do_now.dart';

/// The most items shown before "Show all".
const int kDoNowMax = 7;

String doNowTextKey(DoNowKind k) => switch (k) {
  DoNowKind.doctorReady => DeskStrings.deskDoNowDoctorReady,
  DoNowKind.roomEmpty => DeskStrings.deskDoNowRoomEmpty,
  DoNowKind.toPay => DeskStrings.deskDoNowToPay,
  DoNowKind.longWait => DeskStrings.deskDoNowLongWait,
  DoNowKind.lateArrival => DeskStrings.deskDoNowLateArrival,
  DoNowKind.completeOnArrival => DeskStrings.deskDoNowComplete,
  DoNowKind.conflictOpen => DeskStrings.deskDoNowConflict,
  DoNowKind.approvalPending => DeskStrings.deskDoNowApproval,
  DoNowKind.confirmTomorrow => DeskStrings.deskDoNowConfirmTomorrow,
  DoNowKind.syncIssue => DeskStrings.deskDoNowSyncIssue,
  DoNowKind.cashNotOpened => DeskStrings.deskDoNowCashNotOpened,
};

String doNowActionKey(DoNowAction a) => switch (a) {
  DoNowAction.nextIn => DeskStrings.deskNextIn,
  DoNowAction.arrived => DeskStrings.deskArrived,
  DoNowAction.collect => DeskStrings.deskActCollect,
  DoNowAction.call => DeskStrings.deskActCall,
  DoNowAction.completeProfile => DeskStrings.deskActComplete,
  DoNowAction.confirm => DeskStrings.deskActConfirm,
  DoNowAction.openConflict ||
  DoNowAction.openApproval ||
  DoNowAction.openSyncIssue ||
  DoNowAction.openCash => DeskStrings.deskActOpen,
};

/// What to do now: at most [kDoNowMax] rows, one primary action each.
class DoNowList extends StatefulWidget {
  const DoNowList({required this.items, required this.now, required this.onAct, super.key});

  final List<DoNowItem> items;
  final DateTime now;
  final ValueChanged<DoNowItem> onAct;

  @override
  State<DoNowList> createState() => _DoNowListState();
}

class _DoNowListState extends State<DoNowList> {
  bool _all = false;

  String _text(DoNowItem i) {
    final int minutes = widget.now.difference(i.since).inMinutes;
    final List<String> args = switch (i.kind) {
      DoNowKind.longWait => <String>[i.label ?? '', '$minutes'],
      DoNowKind.toPay => <String>[i.label ?? '', ''],
      _ => <String>[i.label ?? ''],
    };
    return doNowTextKey(i.kind).tr(args: args);
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final List<DoNowItem> shown = _all ? widget.items : widget.items.take(kDoNowMax).toList();
    return AppCard(
      key: const ValueKey<String>('do_now_list'),
      padding: const EdgeInsets.all(AppSizes.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Text(
            DeskStrings.deskDoNow.tr(),
            style: context.type.label.copyWith(color: c.textPrimary),
          ),
          for (final DoNowItem i in shown)
            Row(
              key: ValueKey<String>('do_now_${i.id}'),
              spacing: AppSizes.s8,
              children: <Widget>[
                Expanded(
                  child: Text(_text(i), style: context.type.body.copyWith(color: c.textPrimary)),
                ),
                AppButton(
                  key: ValueKey<String>('do_now_act_${i.id}'),
                  label: doNowActionKey(i.action).tr(),
                  variant: AppButtonVariant.soft,
                  onPressed: () => widget.onAct(i),
                ),
              ],
            ),
          if (!_all && widget.items.length > kDoNowMax)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton(
                key: const ValueKey<String>('do_now_show_all'),
                label: DeskStrings.deskShowAll.tr(),
                variant: AppButtonVariant.ghost,
                onPressed: () => setState(() => _all = true),
              ),
            ),
        ],
      ),
    );
  }
}
