import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/features/desk/domain/do_now.dart';
import 'package:synapse/features/desk/presentation/widgets/desk_block.dart';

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
  DoNowAction.checkout => DeskStrings.deskActCheckout,
  DoNowAction.call => DeskStrings.deskActPhone,
  DoNowAction.seeQueue => DeskStrings.deskActSeeQueue,
  DoNowAction.completeProfile => DeskStrings.deskActComplete,
  DoNowAction.confirm => DeskStrings.deskActConfirm,
  DoNowAction.openConflict ||
  DoNowAction.openApproval ||
  DoNowAction.openSyncIssue ||
  DoNowAction.openCash => DeskStrings.deskActOpen,
};

/// What to do now: at most [kDoNowMax] rows, each with how long it has waited and one action.
class DoNowList extends StatefulWidget {
  const DoNowList({
    required this.items,
    required this.now,
    required this.onAct,
    this.fmt,
    super.key,
  });

  final List<DoNowItem> items;
  final DateTime now;
  final ValueChanged<DoNowItem> onAct;

  /// Money in the clinic's currency; without it amounts are left out.
  final String Function(num minor)? fmt;

  @override
  State<DoNowList> createState() => _DoNowListState();
}

class _DoNowListState extends State<DoNowList> {
  bool _all = false;

  String? _money(DoNowItem i) =>
      i.amount == null || widget.fmt == null ? null : widget.fmt!(i.amount!);

  String _text(DoNowItem i) {
    final String name = i.label ?? '';
    switch (i.kind) {
      case DoNowKind.toPay:
        final String? money = _money(i);
        return i.action == DoNowAction.collect && money != null
            ? DeskStrings.deskDoNowCollect.tr(args: <String>[name, money])
            : DeskStrings.deskDoNowCheckout.tr(args: <String>[name]);
      case DoNowKind.longWait:
        final int minutes = widget.now.difference(i.since).inMinutes;
        return doNowTextKey(i.kind).tr(args: <String>[name, '$minutes']);
      case DoNowKind.lateArrival:
        return i.startsMin == null
            ? doNowTextKey(i.kind).tr(args: <String>[name])
            : DeskStrings.deskDoNowLate.tr(args: <String>[name, deskClock(i.startsMin!)]);
      case DoNowKind.confirmTomorrow:
        return i.label == null
            ? doNowTextKey(i.kind).tr(args: <String>[''])
            : DeskStrings.deskDoNowConfirmOne.tr(args: <String>[name]);
      case DoNowKind.doctorReady ||
          DoNowKind.roomEmpty ||
          DoNowKind.completeOnArrival ||
          DoNowKind.conflictOpen ||
          DoNowKind.approvalPending ||
          DoNowKind.syncIssue ||
          DoNowKind.cashNotOpened:
        return doNowTextKey(i.kind).tr(args: <String>[name]);
    }
  }

  String _actionLabel(DoNowItem i) {
    final String? money = _money(i);
    return i.action == DoNowAction.collect && money != null
        ? DeskStrings.deskActCollectAmount.tr(args: <String>[money])
        : doNowActionKey(i.action).tr();
  }

  @override
  Widget build(BuildContext context) {
    final List<DoNowItem> shown = _all ? widget.items : widget.items.take(kDoNowMax).toList();
    return DeskBlock(
      key: const ValueKey<String>('do_now_list'),
      title: DeskStrings.deskDoNow.tr(),
      emptyText: DeskStrings.deskDoNowEmpty.tr(),
      emptyKey: const ValueKey<String>('do_now_empty'),
      tone: AppTone.warning,
      footer: !_all && widget.items.length > kDoNowMax
          ? Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton(
                key: const ValueKey<String>('do_now_show_all'),
                label: DeskStrings.deskShowAll.tr(),
                variant: AppButtonVariant.ghost,
                onPressed: () => setState(() => _all = true),
              ),
            )
          : null,
      children: <Widget>[
        for (final DoNowItem i in shown)
          DeskRow(
            key: ValueKey<String>('do_now_${i.id}'),
            title: _text(i),
            // The long-wait line already says the minutes.
            subtitle: i.kind == DoNowKind.longWait ? null : deskAge(widget.now, i.since),
            trailing: AppButton(
              key: ValueKey<String>('do_now_act_${i.id}'),
              label: _actionLabel(i),
              variant: AppButtonVariant.soft,
              size: AppButtonSize.lg,
              onPressed: () => widget.onAct(i),
            ),
          ),
      ],
    );
  }
}
