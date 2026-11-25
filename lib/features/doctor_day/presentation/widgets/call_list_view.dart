import 'dart:async';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/features/desk/presentation/widgets/call_dialog.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/presentation/manager/doctor_today_cubit.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/day_sheet_common.dart';
import 'package:synapse/features/doctors/presentation/widgets/period_dialog.dart' show clockText;

class CallListView extends StatelessWidget {
  const CallListView({required this.state, required this.names, required this.onClose, super.key});

  final DoctorTodayState state;
  final DayNames names;
  final VoidCallback onClose;

  String _result(BuildContext context, AppliedChange r) {
    if (!r.done) {
      return DoctorsStrings.dayResFailed.tr(args: <String>[r.failure!.messageKey.tr()]);
    }
    return switch (r.decision.kind) {
      DecisionKind.cancel => DoctorsStrings.dayResCancelled.tr(),
      DecisionKind.sendHome => DoctorsStrings.dayResHome.tr(),
      DecisionKind.otherDoctor =>
        r.startsMin != null && !r.patient.isWaiting
            ? DoctorsStrings.dayResDoctorAt.tr(
                args: <String>[names.of(r.doctorId), clockText(r.startsMin!)],
              )
            : DoctorsStrings.dayResDoctor.tr(args: <String>[names.of(r.doctorId)]),
      DecisionKind.sameDoctorLater => DoctorsStrings.dayResLater.tr(
        args: <String>[r.decision.place == null ? '' : dayPlaceText(context, r.decision.place!)],
      ),
    };
  }

  Future<void> _call(BuildContext context, AppliedChange r) async {
    final DoctorTodayCubit cubit = context.read<DoctorTodayCubit>();
    final CallOutcome? o = await showCallDialog(
      context,
      appointment: r.patient.appointment,
      canChangeTime: false,
      canCancel: false,
      comingLabel: DoctorsStrings.dayTold.tr(),
    );
    if (o == CallOutcome.coming) {
      unawaited(cubit.markCall(r.patient.id, CallMark.told));
    } else if (o == CallOutcome.noAnswer) {
      unawaited(cubit.markCall(r.patient.id, CallMark.noAnswer));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return AppSideSheet(
      key: const ValueKey<String>('doctor_call_list_sheet'),
      title: DoctorsStrings.dayCallTitle.tr(),
      closeTooltip: CommonStrings.close.tr(),
      onCloseRequested: onClose,
      footer: AppButton(
        key: const ValueKey<String>('day_call_done'),
        label: DoctorsStrings.dayDone.tr(),
        size: AppButtonSize.lg,
        expand: true,
        onPressed: onClose,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          Text(
            state.results.isEmpty
                ? DoctorsStrings.dayAffectedNone.tr()
                : DoctorsStrings.dayCallHint.tr(),
            style: context.type.body.copyWith(color: c.textSecondary),
          ),
          for (final AppliedChange r in state.results)
            Container(
              key: ValueKey<String>('day_call_row_${r.patient.id}'),
              padding: const EdgeInsets.all(AppSizes.s12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppSizes.rMd),
                border: Border.all(color: r.done ? c.border : c.danger),
              ),
              child: Row(
                spacing: AppSizes.s12,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: AppSizes.s4,
                      children: <Widget>[
                        Text(
                          r.patient.name,
                          style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                        ),
                        if ((r.patient.phone ?? '').isNotEmpty)
                          Text(
                            r.patient.phone!,
                            textDirection: ui.TextDirection.ltr,
                            style: context.type.caption.copyWith(color: c.textSecondary),
                          ),
                        Text(
                          _result(context, r),
                          style: context.type.body.copyWith(
                            color: r.done ? c.textPrimary : c.danger,
                          ),
                        ),
                        if (state.money[r.patient.id] != null)
                          DayMoneyBox(patientId: r.patient.id, money: state.money[r.patient.id]!),
                      ],
                    ),
                  ),
                  if (state.calls[r.patient.id] != null)
                    AppStatusChip(
                      label:
                          (state.calls[r.patient.id] == CallMark.told
                                  ? DoctorsStrings.dayTold
                                  : DoctorsStrings.dayNoAnswer)
                              .tr(),
                      tone: state.calls[r.patient.id] == CallMark.told
                          ? AppTone.success
                          : AppTone.warning,
                    ),
                  if ((r.patient.phone ?? '').isNotEmpty &&
                      state.calls[r.patient.id] != CallMark.told)
                    AppButton(
                      key: ValueKey<String>('day_call_${r.patient.id}'),
                      label: DoctorsStrings.dayCall.tr(),
                      icon: AppIcons.phone,
                      variant: AppButtonVariant.secondary,
                      onPressed: () => unawaited(_call(context, r)),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
