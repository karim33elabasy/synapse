import 'package:dartz/dartz.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_decision.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/domain/entities/money_task.dart';
import 'package:synapse/features/doctor_day/domain/usecases/doctor_day_usecases.dart';
import 'package:synapse/features/doctor_day/presentation/absence_actions.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/absence_look.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/day_sheet_common.dart';

/// Whether [row] offers the money step (specs/011 US5): the patient paid, and the choice took the
/// visit away from this booking (a new time, a cancel or sent home). A substitute keeps the bill.
bool needsMoneyStep(AffectedRow row) {
  final AbsenceDecision? d = row.decision;
  return row.paidMinor > 0 &&
      d != null &&
      (d.kind == AbsenceChoiceKind.newTime ||
          d.kind == AbsenceChoiceKind.cancel ||
          d.kind == AbsenceChoiceKind.sendHome);
}

/// "What about his money?": keep it as the patient's credit or give it back, through the clinic's
/// money use cases (slice 005: each refund, credit and void keeps its receipt and audit row). The
/// rows take ids from the decision, so pressing it twice never moves the money twice.
Future<void> showAbsenceMoneyStep(
  BuildContext context, {
  required AbsenceActions actions,
  required AffectedRow row,
  required AbsenceEntity absence,
}) async {
  final String written = absenceWritten(absence);
  final PaidForUsecase? paidFor = actions.paidFor;
  final SettleMoneyUsecase? settle = actions.settleMoney;
  final AbsenceDecision? d = row.decision;
  if (paidFor == null || settle == null || d == null) {
    return;
  }
  final MoneyChoice? choice = await showAppDialog<MoneyChoice>(
    context,
    builder: (BuildContext x) => AppDialog(
      title: DoctorsStrings.dayMoneyAsk.tr(),
      body: Text(
        DoctorsStrings.dayMoneyPaid.tr(args: <String>[dayMoneyText(row.paidMinor, row.currency)]),
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(x).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('absence_money_refund'),
          label: DoctorsStrings.dayMoneyRefund.tr(),
          variant: AppButtonVariant.secondary,
          onPressed: () => Navigator.of(x).pop(MoneyChoice.refund),
        ),
        AppButton(
          key: const ValueKey<String>('absence_money_credit'),
          label: DoctorsStrings.dayMoneyCredit.tr(),
          autofocus: true,
          onPressed: () => Navigator.of(x).pop(MoneyChoice.keepCredit),
        ),
      ],
    ),
  );
  if (choice == null) {
    return;
  }
  final Either<Failure, PaidVisit> paid = await paidFor(params: row.appointmentId);
  final Either<Failure, Unit> r = await paid.fold(
    (Failure f) async => Left<Failure, Unit>(f),
    (PaidVisit p) => settle(
      params: SettleMoneyParams(
        member: actions.member,
        paid: p,
        choice: choice,
        reasonText: written,
        ids: MoneyRowIds(d.id),
      ),
    ),
  );
  if (!context.mounted) {
    return;
  }
  final Failure? f = r.fold((Failure f) => f, (_) => null);
  AppToast.show(
    context,
    message: f == null ? DoctorsStrings.dayMoneyDone.tr() : f.messageKey.tr(),
    tone: f == null ? AppTone.success : AppTone.danger,
  );
}
