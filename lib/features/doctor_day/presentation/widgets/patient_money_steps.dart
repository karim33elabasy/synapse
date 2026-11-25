import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/strings/money_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/domain/entities/money_task.dart';
import 'package:synapse/features/doctor_day/presentation/manager/patient_money_steps_cubit.dart';

/// The patient's money kept for a manager after a doctor change, on the patient's money screen:
/// what was chosen, where the manager's answer stands, and "Finish now" in one tap once approved.
/// Shows nothing when there is none.
class PatientMoneySteps extends StatelessWidget {
  const PatientMoneySteps({required this.create, super.key});

  final PatientMoneyStepsCubit Function() create;

  @override
  Widget build(BuildContext context) =>
      BlocProvider<PatientMoneyStepsCubit>(create: (_) => create()..start(), child: const _Steps());
}

class _Steps extends StatelessWidget {
  const _Steps();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PatientMoneyStepsCubit, PatientMoneyStepsState>(
      listenWhen: (PatientMoneyStepsState a, PatientMoneyStepsState b) =>
          a.doneSeq != b.doneSeq || (b.failure != null && a.failure != b.failure),
      listener: (BuildContext context, PatientMoneyStepsState s) {
        if (s.failure != null) {
          AppToast.show(context, message: s.failure!.messageKey.tr(), tone: AppTone.danger);
        } else {
          AppToast.show(context, message: DoctorsStrings.dayMoneyDone.tr());
        }
      },
      builder: (BuildContext context, PatientMoneyStepsState s) {
        if (s.tasks.isEmpty) {
          return const SizedBox.shrink();
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s8,
          children: <Widget>[
            for (final MoneyTask t in s.tasks) _Step(task: t, busy: s.busyId == t.id),
          ],
        );
      },
    );
  }
}

/// An amount with its currency, digits left to right.
String _moneyText(int minor, String currency) {
  final String? key = MoneyStrings.symbolKey(currency);
  final String amount = MoneyFormat.amount(Money(minor, CurrencyCode.of(currency)));
  return '\u2066$amount\u2069 ${key == null ? currency : key.tr()}';
}

/// The choice in reception's words ("Give money back", "Take 50 more now").
String moneyChoiceText(MoneyChoice c, int differenceMinor, String currency) => switch (c) {
  MoneyChoice.refund => DoctorsStrings.dayMoneyRefund.tr(),
  MoneyChoice.keepCredit => DoctorsStrings.dayMoneyCredit.tr(),
  MoneyChoice.collectDifference => DoctorsStrings.dayMoneyCollect.tr(
    args: <String>[_moneyText(differenceMinor, currency)],
  ),
  MoneyChoice.refundDifference => DoctorsStrings.dayMoneyGiveBack.tr(
    args: <String>[_moneyText(differenceMinor, currency)],
  ),
};

class _Step extends StatelessWidget {
  const _Step({required this.task, required this.busy});

  final MoneyTask task;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final PatientMoneyStepsCubit cubit = context.read<PatientMoneyStepsCubit>();
    final AppColors c = context.colors;
    final bool finish = cubit.canFinish(task);
    final (String line, AppTone tone) = switch (task.answer) {
      MoneyAnswer.waiting => (DoctorsStrings.dayMoneyStepWaiting.tr(), AppTone.warning),
      MoneyAnswer.approved =>
        finish
            ? (DoctorsStrings.dayMoneyStepReady.tr(), AppTone.success)
            : (DoctorsStrings.dayMoneyStepReadyOther.tr(), AppTone.success),
      MoneyAnswer.refused => (DoctorsStrings.dayMoneyStepRefused.tr(), AppTone.danger),
    };
    return Container(
      key: ValueKey<String>('money_step_${task.id}'),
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
            DoctorsStrings.dayMoneyStepTitle.tr(
              args: <String>[
                moneyChoiceText(task.choice, task.differenceMinor, task.paid.currency),
              ],
            ),
            style: context.type.bodyStrong.copyWith(color: c.textPrimary),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppStatusChip(label: line, tone: tone),
          ),
          if (finish || cubit.canDrop(task))
            Wrap(
              spacing: AppSizes.s8,
              runSpacing: AppSizes.s8,
              children: <Widget>[
                if (finish)
                  AppButton(
                    key: ValueKey<String>('money_step_finish_${task.id}'),
                    label: DoctorsStrings.dayMoneyFinishNow.tr(),
                    size: AppButtonSize.lg,
                    onPressed: busy ? null : () => unawaited(cubit.finishOne(task)),
                  ),
                if (cubit.canDrop(task))
                  AppButton(
                    key: ValueKey<String>('money_step_drop_${task.id}'),
                    label: DoctorsStrings.dayMoneyLeaveIt.tr(),
                    variant: AppButtonVariant.ghost,
                    onPressed: busy ? null : () => unawaited(cubit.dropOne(task)),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
