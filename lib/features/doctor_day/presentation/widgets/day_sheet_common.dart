import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/approvals/presentation/ask_approval.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/strings/money_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/features/booking/domain/rules/doctor_choice.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/domain/rules/absence_planner.dart';
import 'package:synapse/features/doctor_day/presentation/manager/doctor_today_cubit.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/presentation/widgets/period_dialog.dart' show clockText;

/// Doctor names by id, for the rows and the call list.
class DayNames {
  DayNames(List<DoctorEntity> doctors)
    : _byId = <String, String>{for (final DoctorEntity d in doctors) d.id: d.displayName};

  final Map<String, String> _byId;

  String of(String? id) => id == null ? '' : (_byId[id] ?? '');
}

/// One choice in a select: a label and the decision (null = "as for all").
class SheetChoice {
  const SheetChoice(this.label, this.decision);

  final String label;
  final PatientDecision? decision;

  @override
  bool operator ==(Object other) => other is SheetChoice && other.decision == decision;

  @override
  int get hashCode => decision.hashCode;
}

String dayPlaceText(BuildContext context, FreePlace p) =>
    '${AppFormat.date(p.day, context.locale.languageCode)} · ${clockText(p.startsMin)}';

String dayDoctorText(DoctorOption o, DateTime today) {
  final String name = o.doctor.displayName;
  if (o.freeDay == today && o.freeMin != null) {
    return DoctorsStrings.dayDoctorFree.tr(args: <String>[name, clockText(o.freeMin!)]);
  }
  if ((o.waiting ?? 0) > 0) {
    return DoctorsStrings.dayDoctorWaiting.tr(args: <String>[name, '${o.waiting}']);
  }
  return name;
}

/// What a decision will do, in plain words.
String dayPlanText(BuildContext context, PatientDecision? d, DayNames names) {
  if (d == null) {
    return DoctorsStrings.dayRowNoChoice.tr();
  }
  return switch (d.kind) {
    DecisionKind.otherDoctor => DoctorsStrings.dayRowTo.tr(args: <String>[names.of(d.doctorId)]),
    DecisionKind.sameDoctorLater => DoctorsStrings.dayRowTo.tr(
      args: <String>[d.place == null ? '' : dayPlaceText(context, d.place!)],
    ),
    DecisionKind.cancel => DoctorsStrings.dayDecCancel.tr(),
    DecisionKind.sendHome => DoctorsStrings.dayDecHome.tr(),
  };
}

/// The choices for a booking still to come: another doctor today, the same doctor later, cancel.
List<SheetChoice> dayBookingChoicesOf(
  BuildContext context,
  DoctorTodayState s,
  DateTime today,
) => <SheetChoice>[
  for (final DoctorOption o in s.candidates)
    SheetChoice(
      '${DoctorsStrings.dayDecOther.tr()}: ${dayDoctorText(o, today)}',
      PatientDecision(kind: DecisionKind.otherDoctor, doctorId: o.doctor.id),
    ),
  for (final FreePlace p in s.places.take(8))
    SheetChoice(
      '${DoctorsStrings.dayDecLater.tr()}: ${dayPlaceText(context, p)}',
      PatientDecision(kind: DecisionKind.sameDoctorLater, place: p),
    ),
  SheetChoice(DoctorsStrings.dayDecCancel.tr(), const PatientDecision(kind: DecisionKind.cancel)),
];

/// The choices of one booking still to come. A booking of another day or branch moves to a doctor
/// free on that same day there ("Another doctor, same day").
List<SheetChoice> dayRowChoicesOf(
  BuildContext context,
  DoctorTodayState s,
  AffectedPatient p,
  List<SheetChoice> here,
) {
  if (AbsencePlanner.dayKey(p) == s.hereKey) {
    return here;
  }
  final DateTime day = DateTime.parse(p.appointment.date);
  return <SheetChoice>[
    for (final DoctorOption o in s.doctorsFor(p))
      SheetChoice(
        '${(p.isWaiting ? DoctorsStrings.dayDecOtherQueue : DoctorsStrings.dayDecOtherSameDay).tr()}: '
        '${dayDoctorText(o, day)}',
        PatientDecision(kind: DecisionKind.otherDoctor, doctorId: o.doctor.id),
      ),
    ...here.where((SheetChoice x) => x.decision?.kind != DecisionKind.otherDoctor),
  ];
}

/// An amount with its currency, digits left to right.
String dayMoneyText(int minor, String currency) {
  final String? key = MoneyStrings.symbolKey(currency);
  final String amount = MoneyFormat.amount(Money(minor, CurrencyCode.of(currency)));
  return '\u2066$amount\u2069 ${key == null ? currency : key.tr()}';
}

String dayWhen(AffectedPatient p) {
  final int? starts = p.appointment.startsMin;
  if (starts != null) {
    return clockText(starts);
  }
  final int? no = p.appointment.bookingNo ?? p.ticket?.bookingNo;
  if (no != null) {
    return '#$no';
  }
  return p.ticket?.ticketNo ?? '';
}

class DayPatientRow extends StatelessWidget {
  const DayPatientRow({
    required this.patient,
    required this.planned,
    required this.undecided,
    required this.choices,
    required this.value,
    required this.onChanged,
    this.branch,
    super.key,
  });

  final AffectedPatient patient;

  /// The branch name, when the list holds several branches.
  final String? branch;
  final String planned;
  final bool undecided;
  final List<SheetChoice> choices;
  final SheetChoice value;
  final ValueChanged<PatientDecision?> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    // A later place of another branch is not offered: the booking keeps its branch.
    final List<SheetChoice> mine = <SheetChoice>[
      for (final SheetChoice x in choices)
        if (x.decision?.place == null || x.decision!.place!.fits(patient.appointment.branchId)) x,
    ];
    return Container(
      key: ValueKey<String>('day_absence_row_${patient.id}'),
      padding: const EdgeInsets.all(AppSizes.s12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSizes.rMd),
        border: Border.all(color: undecided ? c.warning : c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              Text(dayWhen(patient), style: context.type.bodyStrong),
              Expanded(
                child: Text(
                  patient.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                ),
              ),
              if (branch != null)
                Text(branch!, style: context.type.caption.copyWith(color: c.textSecondary)),
            ],
          ),
          Text(
            planned,
            style: context.type.caption.copyWith(color: undecided ? c.warning : c.textSecondary),
          ),
          AppSelect<SheetChoice>(
            items: mine,
            labelOf: (SheetChoice x) => x.label,
            value: mine.contains(value) ? value : mine.first,
            placeholder: DoctorsStrings.dayRowSame.tr(),
            onChanged: (SheetChoice x) => onChanged(x.decision),
          ),
        ],
      ),
    );
  }
}

/// The money of a moved or sent-home patient who paid on arrival: give it back, keep it as credit,
/// or settle the new doctor's price difference.
class DayMoneyBox extends StatelessWidget {
  const DayMoneyBox({required this.patientId, required this.money, super.key});

  final String patientId;
  final MoneyCase money;

  @override
  Widget build(BuildContext context) {
    final DoctorTodayCubit cubit = context.read<DoctorTodayCubit>();
    final AppColors c = context.colors;
    final String currency = money.paid.currency;
    final String paid = dayMoneyText(money.paid.paidMinor, currency);
    if (money.done) {
      return AppStatusChip(
        key: ValueKey<String>('day_money_done_$patientId'),
        label: DoctorsStrings.dayMoneyDone.tr(),
        tone: AppTone.success,
      );
    }
    final int diff = money.differenceMinor;
    final String diffText = dayMoneyText(diff.abs(), currency);
    final bool needsManager = cubit.moneyNeedsManager;
    void go(MoneyChoice m) =>
        unawaited(needsManager ? _askManager(context, cubit, m, paid) : cubit.settle(patientId, m));
    return Container(
      key: ValueKey<String>('day_money_$patientId'),
      padding: const EdgeInsets.all(AppSizes.s12),
      decoration: BoxDecoration(
        color: c.surfaceSunken,
        borderRadius: BorderRadius.circular(AppSizes.rMd),
        border: Border.all(color: c.warning),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Text(
            DoctorsStrings.dayMoneyPaid.tr(args: <String>[paid]),
            style: context.type.bodyStrong.copyWith(color: c.textPrimary),
          ),
          Text(
            money.newPriceMinor == null
                ? DoctorsStrings.dayMoneyAsk.tr()
                : DoctorsStrings.dayMoneyDiff.tr(
                    args: <String>[dayMoneyText(money.newPriceMinor!, currency), diffText],
                  ),
            style: context.type.body.copyWith(color: c.textPrimary),
          ),
          if (money.waiting != null)
            AppStatusChip(
              key: ValueKey<String>('day_money_waiting_$patientId'),
              label: DoctorsStrings.dayMoneyWaitingAnywhere.tr(),
              tone: AppTone.warning,
            )
          else if (needsManager)
            Text(
              DoctorsStrings.dayMoneyNeedsManager.tr(),
              key: ValueKey<String>('day_money_manager_$patientId'),
              style: context.type.caption.copyWith(color: c.textSecondary),
            ),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              if (money.newPriceMinor == null)
                AppButton(
                  key: ValueKey<String>('day_money_refund_$patientId'),
                  label: DoctorsStrings.dayMoneyRefund.tr(),
                  size: AppButtonSize.lg,
                  onPressed: money.busy ? null : () => go(MoneyChoice.refund),
                ),
              if (money.newPriceMinor != null && diff > 0)
                AppButton(
                  key: ValueKey<String>('day_money_collect_$patientId'),
                  label: DoctorsStrings.dayMoneyCollect.tr(args: <String>[diffText]),
                  size: AppButtonSize.lg,
                  onPressed: money.busy ? null : () => go(MoneyChoice.collectDifference),
                ),
              if (money.newPriceMinor != null && diff < 0)
                AppButton(
                  key: ValueKey<String>('day_money_give_back_$patientId'),
                  label: DoctorsStrings.dayMoneyGiveBack.tr(args: <String>[diffText]),
                  size: AppButtonSize.lg,
                  onPressed: money.busy ? null : () => go(MoneyChoice.refundDifference),
                ),
              AppButton(
                key: ValueKey<String>('day_money_credit_$patientId'),
                label: DoctorsStrings.dayMoneyCredit.tr(),
                variant: AppButtonVariant.secondary,
                size: AppButtonSize.lg,
                onPressed: money.busy ? null : () => go(MoneyChoice.keepCredit),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Without the right to give money back or cancel a bill: ask a manager (a request, or the
  /// manager's PIN here). Approved now, it runs; sent, it runs by itself once approved.
  Future<void> _askManager(
    BuildContext context,
    DoctorTodayCubit cubit,
    MoneyChoice choice,
    String paid,
  ) async {
    final ApprovalAsker? asker = cubit.actions.approvals;
    final List<ApprovalItem> items = cubit.moneyAsks(patientId, choice);
    if (asker == null || items.isEmpty) {
      await cubit.settle(patientId, choice);
      return;
    }
    final AskAllResult r = await asker.askAll(
      context,
      items: items,
      branchId: money.branchId,
      summary: DoctorsStrings.dayMoneyManagerSummary.tr(args: <String>[paid]),
      reason: cubit.writtenReason,
    );
    switch (r.outcome) {
      case AskOutcome.approved:
        await cubit.settle(patientId, choice, approvals: r.ids);
      case AskOutcome.sent:
        await cubit.waitForManager(patientId, choice);
      case AskOutcome.dropped:
        break;
    }
  }
}
