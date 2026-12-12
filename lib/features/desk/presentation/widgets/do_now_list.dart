import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/strings/task_strings.dart';
import 'package:synapse/core/strings/time_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_window_chip.dart';
import 'package:synapse/features/desk/domain/do_now.dart';
import 'package:synapse/features/desk/domain/message_duties.dart';
import 'package:synapse/features/desk/presentation/widgets/desk_block.dart';

/// The most items shown before "Show all".
const int kDoNowMax = 7;

/// The most "Later today" rows shown before "Show all".
const int kUpcomingMax = 3;

String doNowTextKey(DoNowKind k) => switch (k) {
  DoNowKind.doctorReady => DeskStrings.deskDoNowDoctorReady,
  DoNowKind.roomEmpty => DeskStrings.deskDoNowRoomEmpty,
  DoNowKind.doctorArrival => DeskStrings.deskDoNowDoctorArrival,
  DoNowKind.confirmToday => DeskStrings.deskDoNowConfirmToday,
  DoNowKind.toPay => DeskStrings.deskDoNowToPay,
  DoNowKind.longWait => DeskStrings.deskDoNowLongWait,
  DoNowKind.lateArrival => DeskStrings.deskDoNowLateArrival,
  DoNowKind.completeOnArrival => DeskStrings.deskDoNowComplete,
  DoNowKind.conflictOpen => DeskStrings.deskDoNowConflict,
  DoNowKind.approvalPending => DeskStrings.deskDoNowApproval,
  DoNowKind.reviewWaiting => DeskStrings.deskDoNowReview,
  DoNowKind.finishRefund => DeskStrings.deskDoNowFinishRefund,
  DoNowKind.collectDifference => DeskStrings.deskDoNowCollectDifference,
  DoNowKind.absenceDecide => DeskStrings.deskDoNowAbsenceDecide,
  DoNowKind.absenceCalls => DeskStrings.deskDoNowAbsenceCalls,
  DoNowKind.changeCall || DoNowKind.reminderCall => TaskStrings.callLine,
  DoNowKind.task => TaskStrings.deskDone,
  DoNowKind.confirmTomorrow => DeskStrings.deskDoNowConfirmTomorrow,
  DoNowKind.cashNotOpened => DeskStrings.deskDoNowCashNotOpened,
  DoNowKind.reply => InboxStrings.boardReply,
  DoNowKind.hotLead => InboxStrings.boardHot,
  DoNowKind.confirmNumber => InboxStrings.boardConfirmNumber,
  DoNowKind.windowClosing => InboxStrings.boardWindowClosing,
  DoNowKind.updateNumber => InboxStrings.boardUpdateNumber,
  DoNowKind.sendByHand => InboxStrings.boardSendByHand,
  DoNowKind.flowCall => AutomationStrings.deskFlowCall,
  DoNowKind.webRequest => DeskStrings.deskWebRequestLine,
  DoNowKind.checkRating => AutomationStrings.deskCheckRating,
};

String doNowActionKey(DoNowAction a) => switch (a) {
  DoNowAction.nextIn => DeskStrings.deskCallNext,
  DoNowAction.arrived => DeskStrings.deskArrived,
  DoNowAction.collect => DeskStrings.deskActCollect,
  DoNowAction.checkout => DeskStrings.deskActCheckout,
  DoNowAction.call => DeskStrings.deskActPhone,
  DoNowAction.seeQueue => DeskStrings.deskActSeeQueue,
  DoNowAction.completeProfile => DeskStrings.deskActComplete,
  DoNowAction.confirm => DeskStrings.deskActConfirm,
  DoNowAction.taskDone => TaskStrings.deskDone,
  DoNowAction.finishMoney => DeskStrings.deskActFinish,
  DoNowAction.openCalls => DeskStrings.deskActPhone,
  DoNowAction.openAbsence ||
  DoNowAction.openConflict ||
  DoNowAction.openApproval ||
  DoNowAction.openReview ||
  DoNowAction.openCash ||
  DoNowAction.openConversation => DeskStrings.deskActOpen,
  DoNowAction.callDone || DoNowAction.flowCallDone => InboxStrings.boardCallDone,
  DoNowAction.confirmNumber => InboxStrings.boardYes,
  DoNowAction.openProfile => InboxStrings.personOpenProfile,
  DoNowAction.sendByHand => InboxStrings.manualOpenWhatsapp,
  DoNowAction.doctorArrived => DeskStrings.deskActDoctorArrived,
  DoNowAction.webRequestBook => DeskStrings.deskWebRequestBook,
  DoNowAction.webRequestConfirm => DeskStrings.deskWebRequestConfirm,
};

/// The second button of a message line (specs/016 ui-contract "Desk Do now"); null for the
/// lines with one button.
String? doNowAltKey(DoNowKind k) => switch (k) {
  DoNowKind.hotLead => DeskStrings.deskActOpen,
  DoNowKind.confirmNumber => InboxStrings.boardNo,
  DoNowKind.updateNumber => InboxStrings.whatsappNone,
  DoNowKind.flowCall => InboxStrings.personOpenProfile,
  DoNowKind.webRequest => DeskStrings.deskWebRequestDecline,
  DoNowKind.checkRating => AutomationStrings.ratingLooksRight,
  DoNowKind.doctorArrival => DeskStrings.deskActDoctorLate,
  _ => null,
};

/// What to do now: at most [kDoNowMax] rows, each with how long it has waited and one action.
/// Under them, what comes later today (tasks with a later time, calls not due yet).
class DoNowList extends StatefulWidget {
  const DoNowList({
    required this.items,
    required this.now,
    required this.onAct,
    this.fmt,
    this.upcoming = const <DoNowItem>[],
    this.onProblem,
    this.doctorName,
    this.changeText,
    this.onAlt,
    this.onCall,
    super.key,
  });

  final List<DoNowItem> items;
  final DateTime now;
  final ValueChanged<DoNowItem> onAct;

  /// Money in the clinic's currency; without it amounts are left out.
  final String Function(num minor)? fmt;

  /// Later today: shown under the list, folded when long.
  final List<DoNowItem> upcoming;

  /// "Problem…" on a task: the page asks what happened. Without it tasks only offer "Done".
  final ValueChanged<DoNowItem>? onProblem;

  /// The doctor's name for a reminder call's second line.
  final String? Function(String doctorId)? doctorName;

  /// Why to phone and what to tell, for a call about a change (the doctor not available).
  final String? Function(DoNowItem item)? changeText;

  /// The second button of a message line ([doNowAltKey]); without it those lines have one.
  final ValueChanged<DoNowItem>? onAlt;

  /// The third button of a website request: «تم الاتصال…» (specs/024).
  final ValueChanged<DoNowItem>? onCall;

  @override
  State<DoNowList> createState() => _DoNowListState();
}

class _DoNowListState extends State<DoNowList> {
  bool _all = false;
  bool _allLater = false;

  Widget _row(DoNowItem i, {bool later = false}) => DoNowRow(
    key: ValueKey<String>(later ? 'do_now_row_later_${i.id}' : 'do_now_row_${i.id}'),
    item: i,
    now: widget.now,
    onAct: widget.onAct,
    fmt: widget.fmt,
    onProblem: widget.onProblem,
    doctorName: widget.doctorName,
    changeText: widget.changeText,
    onAlt: widget.onAlt,
    onCall: widget.onCall,
    later: later,
  );

  Widget? _footer() {
    final AppColors c = context.colors;
    final List<DoNowItem> later = widget.upcoming;
    final bool more = !_all && widget.items.length > kDoNowMax;
    if (!more && later.isEmpty) {
      return null;
    }
    final List<DoNowItem> shownLater = _allLater ? later : later.take(kUpcomingMax).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (more)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              key: const ValueKey<String>('do_now_show_all'),
              label: DeskStrings.deskShowAll.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => setState(() => _all = true),
            ),
          ),
        if (later.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSizes.s8),
          Container(height: 1, color: c.border),
          Padding(
            key: const ValueKey<String>('do_now_upcoming'),
            padding: const EdgeInsets.only(top: AppSizes.s8),
            child: Row(
              spacing: AppSizes.s8,
              children: <Widget>[
                Icon(AppIcons.clock, size: AppSizes.iconDesktop, color: c.textSecondary),
                Text(
                  TaskStrings.deskUpcoming.tr(),
                  style: context.type.bodyStrong.copyWith(color: c.textSecondary),
                ),
                AppStatusChip(label: '${later.length}'),
              ],
            ),
          ),
          for (final DoNowItem i in shownLater) _row(i, later: true),
          if (!_allLater && later.length > kUpcomingMax)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton(
                key: const ValueKey<String>('do_now_upcoming_all'),
                label: DeskStrings.deskShowAll.tr(),
                variant: AppButtonVariant.ghost,
                onPressed: () => setState(() => _allLater = true),
              ),
            ),
        ],
      ],
    );
  }

  String _title() {
    final int late = widget.items.where((DoNowItem i) => i.kind == DoNowKind.reply).length;
    return late == 0
        ? DeskStrings.deskDoNow.tr()
        : '${DeskStrings.deskDoNow.tr()} · ${DeskStrings.deskDoNowReplies.tr(args: <String>['$late'])}';
  }

  @override
  Widget build(BuildContext context) {
    final List<DoNowItem> shown = _all ? widget.items : widget.items.take(kDoNowMax).toList();
    return DeskBlock(
      key: const ValueKey<String>('do_now_list'),
      title: _title(),
      icon: AppIcons.tasks,
      hero: true,
      emptyText: DeskStrings.deskDoNowEmpty.tr(),
      emptyKey: const ValueKey<String>('do_now_empty'),
      tone: AppTone.warning,
      footer: _footer(),
      children: <Widget>[for (final DoNowItem i in shown) _row(i)],
    );
  }
}

/// One "Do now" line: what to do, how long it has waited, and its one button. Also used by
/// "Next steps" (specs/013) so an attention line looks and acts the same everywhere.
class DoNowRow extends StatelessWidget {
  const DoNowRow({
    required this.item,
    required this.now,
    required this.onAct,
    this.fmt,
    this.onProblem,
    this.doctorName,
    this.changeText,
    this.later = false,
    this.groupCount = 1,
    this.onAlt,
    this.onCall,
    super.key,
  });

  final DoNowItem item;
  final DateTime now;
  final ValueChanged<DoNowItem> onAct;
  final String Function(num minor)? fmt;
  final ValueChanged<DoNowItem>? onProblem;
  final String? Function(String doctorId)? doctorName;
  final String? Function(DoNowItem item)? changeText;
  final bool later;

  /// Long waits of one doctor shown as one line (specs/013 FR-017).
  final int groupCount;

  /// The second button of a message line ([doNowAltKey]).
  final ValueChanged<DoNowItem>? onAlt;

  /// The third button of a website request ([DoNowKind.webRequest]).
  final ValueChanged<DoNowItem>? onCall;

  String? _money(DoNowItem i) => i.amount == null || fmt == null ? null : fmt!(i.amount!);

  String _text(BuildContext context, DoNowItem i) {
    final String name = i.label ?? '';
    switch (i.kind) {
      case DoNowKind.toPay:
        final String? money = _money(i);
        return i.action == DoNowAction.collect && money != null
            ? DeskStrings.deskDoNowCollect.tr(args: <String>[name, money])
            : DeskStrings.deskDoNowCheckout.tr(args: <String>[name]);
      case DoNowKind.longWait:
        final int minutes = now.difference(i.since).inMinutes;
        return doNowTextKey(i.kind).tr(args: <String>[name, '$minutes']);
      case DoNowKind.lateArrival:
        return i.startsMin == null
            ? doNowTextKey(i.kind).tr(args: <String>[name])
            : DeskStrings.deskDoNowLate.tr(args: <String>[name, deskClock(i.startsMin!)]);
      case DoNowKind.doctorArrival:
        return (i.overdue
                ? DeskStrings.deskDoNowDoctorLateText
                : DeskStrings.deskDoNowDoctorArrival)
            .tr(
              args: <String>[
                name,
                deskClock(i.startsMin ?? 0),
                deskClock((i.endsMin ?? 0) % (24 * 60)),
              ],
            );
      case DoNowKind.confirmToday:
        return DeskStrings.deskDoNowConfirmToday.tr(
          args: <String>[name, if (i.startsMin != null) deskClock(i.startsMin!) else ''],
        );
      case DoNowKind.confirmTomorrow:
        return i.label == null
            ? doNowTextKey(i.kind).counted(i.count ?? 2, args: <String>['${i.count ?? ''}'])
            : DeskStrings.deskDoNowConfirmOne.tr(args: <String>[name]);
      case DoNowKind.task:
        return name;
      case DoNowKind.reviewWaiting:
        final int days = now.difference(i.since).inDays;
        return days >= 3
            ? DeskStrings.deskDoNowReviewOld.counted(
                i.count ?? 0,
                args: <String>['${i.count ?? 0}', TimeStrings.unitDay.counted(days)],
              )
            : DeskStrings.deskDoNowReview.counted(i.count ?? 0);
      case DoNowKind.absenceDecide || DoNowKind.absenceCalls:
        final int n = i.count ?? 0;
        if (n == 1) {
          return (i.kind == DoNowKind.absenceDecide
                  ? DeskStrings.deskDoNowAbsenceDecideOne
                  : DeskStrings.deskDoNowAbsenceCallsOne)
              .tr(args: <String>[name]);
        }
        return doNowTextKey(i.kind).counted(n, args: <String>['$n', name]);
      case DoNowKind.changeCall || DoNowKind.reminderCall:
        return TaskStrings.callLine.tr(args: <String>[name]);
      case DoNowKind.reply:
        return doNowTextKey(
          i.kind,
        ).tr(args: <String>[name, appWindowDuration(now.difference(i.since))]);
      case DoNowKind.windowClosing:
        final Duration left = (i.until ?? now).difference(now);
        return doNowTextKey(
          i.kind,
        ).tr(args: <String>[name, appWindowDuration(left.isNegative ? Duration.zero : left)]);
      case DoNowKind.confirmNumber:
        return doNowTextKey(i.kind).tr(args: <String>[i.detail ?? '', name]);
      case DoNowKind.hotLead ||
          DoNowKind.updateNumber ||
          DoNowKind.sendByHand ||
          DoNowKind.checkRating:
        return doNowTextKey(i.kind).tr(args: <String>[name]);
      case DoNowKind.webRequest:
        return doNowTextKey(i.kind).tr(args: <String>[name]);
      case DoNowKind.flowCall when i.suggestion != null:
        // "Call Ali — recall not booked (suggestion)" (specs/019 ui-contract "Desk").
        return GrowthStrings.taskTitle.tr(
          args: <String>[name, _suggestionTopic(i.suggestion).tr()],
        );
      case DoNowKind.flowCall:
        final String lang = context.locale.languageCode;
        final String flow = i.flow?.inLang(lang) ?? '';
        final String topic = i.topic?.inLang(lang) ?? '';
        return topic.isEmpty
            ? AutomationStrings.deskFlowCallPlain.tr(args: <String>[name, flow])
            : doNowTextKey(i.kind).tr(args: <String>[name, topic, flow]);
      case DoNowKind.doctorReady ||
          DoNowKind.roomEmpty ||
          DoNowKind.completeOnArrival ||
          DoNowKind.conflictOpen ||
          DoNowKind.approvalPending ||
          DoNowKind.finishRefund ||
          DoNowKind.collectDifference ||
          DoNowKind.cashNotOpened:
        return doNowTextKey(i.kind).tr(args: <String>[name]);
    }
  }

  /// Who a website request is from (specs/030): new, a lead or a patient; the file's name when it is not the typed
  /// name (a parent's phone); how many times they asked; the visit they already hold.
  List<String> _webPerson(BuildContext context, DoNowItem i) {
    final WebRequestDuty? w = i.web;
    if (w == null) {
      return const <String>[];
    }
    return <String>[
      if (w.person == 'patient')
        DeskStrings.deskWebRequestPatient.tr()
      else if (w.person == 'lead')
        DeskStrings.deskWebRequestLead.tr()
      else if (w.person == 'new')
        DeskStrings.deskWebRequestNew.tr(),
      if (w.forOther && (w.ownerName ?? '').isNotEmpty)
        DeskStrings.deskWebRequestForOther.tr(
          args: <String>[_relationLabel(w.relation), w.ownerName!],
        )
      else if (w.askReception && (w.fileName ?? '').isNotEmpty)
        DeskStrings.deskWebRequestAsk.tr(args: <String>[w.fileName!])
      else if (w.nameDiffers && (w.fileName ?? '').isNotEmpty)
        DeskStrings.deskWebRequestOtherName.tr(args: <String>[w.fileName!])
      else if (w.person == 'new' && w.samePhone > 0 && (w.fileName ?? '').isNotEmpty)
        DeskStrings.deskWebRequestSamePhone.tr(args: <String>[w.fileName!]),
      if (w.repeat > 1) DeskStrings.deskWebRequestRepeat.counted(w.repeat),
      if (w.upcomingDate != null)
        DeskStrings.deskWebRequestUpcoming.tr(args: <String>[_day(context, w.upcomingDate!)]),
    ];
  }

  String _relationLabel(String? relation) => switch (relation) {
    'son' => PatientsStrings.relSon,
    'daughter' => PatientsStrings.relDaughter,
    'husband' => PatientsStrings.relHusband,
    'wife' => PatientsStrings.relWife,
    'father' => PatientsStrings.relFather,
    'mother' => PatientsStrings.relMother,
    'brother' => PatientsStrings.relBrother,
    'sister' => PatientsStrings.relSister,
    'relative' => PatientsStrings.relRelative,
    'companion' => PatientsStrings.relCompanion,
    _ => PatientsStrings.relOther,
  }.tr();

  String _day(BuildContext context, String date) {
    final DateTime? d = DateTime.tryParse(date);
    return d == null ? date : AppFormat.weekdayDate(d, context.locale.languageCode);
  }

  /// The second line: how long it waited, or for a task its time and note, for a call its reason
  /// and the booking.
  String? _subtitle(BuildContext context, DoNowItem i) {
    switch (i.kind) {
      case DoNowKind.longWait ||
          DoNowKind.absenceDecide ||
          DoNowKind.reply ||
          DoNowKind.windowClosing:
        return null; // the line already says it all
      case DoNowKind.updateNumber:
        return i.detail;
      case DoNowKind.sendByHand:
        // specs/017: a flow's fallback "by hand" names its flow.
        final String flow = i.flow?.inLang(context.locale.languageCode) ?? '';
        final List<String> parts = <String>[
          if (flow.isNotEmpty) AutomationStrings.deskFromFlow.tr(args: <String>[flow]),
          ?i.detail,
        ];
        return parts.isEmpty ? null : parts.join(' · ');
      case DoNowKind.flowCall:
        return <String>[?i.detail, deskAge(now, i.since)].join(' · ');
      case DoNowKind.webRequest:
        final bool held = i.action == DoNowAction.webRequestConfirm && i.date != null;
        return <String>[
          if (i.urgent) BookingStrings.kindUrgent.tr(),
          if (held)
            DeskStrings.deskWebRequestHeld.tr(
              args: <String>[
                <String>[
                  _day(context, i.date!),
                  if (i.startsMin != null) deskClock(i.startsMin!),
                ].join(' '),
              ],
            )
          else if (i.date != null)
            _day(context, i.date!),
          ..._webPerson(context, i),
          if ((i.detail ?? '').isNotEmpty) i.detail!,
          deskAge(now, i.since),
        ].join(' · ');
      case DoNowKind.finishRefund || DoNowKind.collectDifference:
        return <String>[
          DeskStrings.deskDoNowMoneyApproved.tr(),
          ?_money(i),
          deskAge(now, i.since),
        ].join(' · ');
      case DoNowKind.task:
        final String when;
        if (i.overdue) {
          final String was = <String>[
            if (i.date != null) _day(context, i.date!),
            if (i.startsMin != null) deskClock(i.startsMin!),
          ].join(' ');
          when = TaskStrings.deskLate.tr(args: <String>[was]);
        } else {
          when = i.startsMin == null
              ? TaskStrings.deskAnyTime.tr()
              : TaskStrings.deskAt.tr(args: <String>[deskClock(i.startsMin!)]);
        }
        return <String>[when, ?i.detail].join(' · ');
      case DoNowKind.changeCall:
        return <String>[
          ?changeText?.call(i),
          if (i.overdue) TaskStrings.callNoAnswerBefore.tr(),
        ].join(' · ');
      case DoNowKind.reminderCall:
        final bool after = i.subjectId.contains('|after_');
        final String visit = <String>[
          if (i.date == null) DeskStrings.deskCallToday.tr() else _day(context, i.date!),
          if (i.startsMin != null) deskClock(i.startsMin!),
        ].join(' ');
        return <String>[
          i.detail ?? (after ? TaskStrings.callAfterDefault : TaskStrings.callBeforeDefault).tr(),
          TaskStrings.callVisitOn.tr(args: <String>[visit]),
          if (i.doctorId != null) ?doctorName?.call(i.doctorId!),
          if (i.overdue) TaskStrings.callNoAnswerBefore.tr(),
        ].join(' · ');
      case DoNowKind.doctorArrival:
        return i.doctorId == null ? null : doctorName?.call(i.doctorId!);
      case DoNowKind.confirmToday:
        return i.doctorId == null ? null : doctorName?.call(i.doctorId!);
      case DoNowKind.absenceCalls ||
          DoNowKind.hotLead ||
          DoNowKind.checkRating ||
          DoNowKind.confirmNumber ||
          DoNowKind.doctorReady ||
          DoNowKind.roomEmpty ||
          DoNowKind.toPay ||
          DoNowKind.lateArrival ||
          DoNowKind.completeOnArrival ||
          DoNowKind.conflictOpen ||
          DoNowKind.approvalPending ||
          DoNowKind.reviewWaiting ||
          DoNowKind.confirmTomorrow ||
          DoNowKind.cashNotOpened:
        return deskAge(now, i.since);
    }
  }

  String _actionLabel(DoNowItem i) {
    final String? money = _money(i);
    return i.action == DoNowAction.collect && money != null
        ? DeskStrings.deskActCollectAmount.tr(args: <String>[money])
        : doNowActionKey(i.action).tr();
  }

  Widget _row(BuildContext context, DoNowItem i) {
    final AppColors c = context.colors;
    final Widget act = AppButton(
      key: ValueKey<String>('do_now_act_${i.id}'),
      label: _actionLabel(i),
      variant: later ? AppButtonVariant.ghost : AppButtonVariant.soft,
      size: AppButtonSize.lg,
      onPressed: () => onAct(i),
    );
    return DeskRow(
      key: ValueKey<String>(later ? 'do_now_later_${i.id}' : 'do_now_${i.id}'),
      title: groupCount > 1 ? '${_text(context, i)} (+${groupCount - 1})' : _text(context, i),
      subtitle: _subtitle(context, i),
      leading: i.kind == DoNowKind.task && i.overdue
          ? Icon(AppIcons.warning, size: AppSizes.iconDesktop, color: c.danger)
          : null,
      trailing: doNowAltKey(i.kind) != null && onAlt != null
          ? Row(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSizes.s8,
              children: <Widget>[
                AppButton(
                  key: ValueKey<String>('do_now_alt_${i.id}'),
                  label: doNowAltKey(i.kind)!.tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: () => onAlt!(i),
                ),
                if (i.kind == DoNowKind.webRequest && onCall != null)
                  AppButton(
                    key: ValueKey<String>('do_now_call_${i.id}'),
                    label: InboxStrings.boardCallDone.tr(),
                    variant: AppButtonVariant.ghost,
                    onPressed: () => onCall!(i),
                  ),
                act,
              ],
            )
          : i.kind == DoNowKind.task && onProblem != null
          ? Row(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSizes.s8,
              children: <Widget>[
                AppButton(
                  key: ValueKey<String>('do_now_problem_${i.id}'),
                  label: TaskStrings.deskProblem.tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: () => onProblem!(i),
                ),
                act,
              ],
            )
          : act,
    );
  }

  @override
  Widget build(BuildContext context) => _row(context, item);
}

/// The reason of a call task made from a Growth suggestion (specs/019), by its rule key.
String _suggestionTopic(String? key) => switch (key) {
  'call_ready' => GrowthStrings.taskTopicReady,
  'recall_not_booked' => GrowthStrings.taskTopicRecall,
  'plan_not_done' => GrowthStrings.taskTopicPlan,
  _ => GrowthStrings.taskTopicOther,
};
