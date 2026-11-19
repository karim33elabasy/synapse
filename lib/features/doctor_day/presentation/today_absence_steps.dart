import 'package:dartz/dartz.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_reason_dialog.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/usecases/absence_usecases.dart';
import 'package:synapse/features/doctor_day/presentation/absence_actions.dart';

/// "End absence" from "Dr X today" (specs/011 US6): asks the reason, then ends every day and
/// branch of the absence in one step. True when ended.
Future<bool> endAbsenceFromToday(
  BuildContext context, {
  required AbsenceActions actions,
  required String absenceId,
  required String doctorName,
}) async {
  final EndAbsenceUsecase? end = actions.end;
  if (end == null) {
    return false;
  }
  final String? reason = await showAppReasonDialog(
    context,
    title: DoctorsStrings.absEndTitle.tr(args: <String>[doctorName]),
    body: DoctorsStrings.absEndBody.tr(),
    presets: <String>[DoctorsStrings.absEndBack.tr(), DoctorsStrings.absEndCancelled.tr()],
    confirmLabel: DoctorsStrings.absEnd.tr(),
    cancelLabel: CommonStrings.cancel.tr(),
    typedLabel: DoctorsStrings.absEndOther.tr(),
  );
  if (reason == null) {
    return false;
  }
  final Either<Failure, Unit> r = await end(
    params: (member: actions.member, absenceId: absenceId, reason: reason),
  );
  if (context.mounted) {
    _toast(context, r.fold((Failure f) => f, (_) => null), DoctorsStrings.absEnded.tr());
  }
  return r.isRight();
}

/// "Back today only" on a day of a recorded absence: an absence that starts today then starts
/// tomorrow (one of one day ends). Null when the absence started before today: the caller then
/// clears today's row only, as "Back today" always did.
Future<bool?> backTodayOnly(
  BuildContext context, {
  required AbsenceActions actions,
  required String absenceId,
}) async {
  final ChangeAbsenceUsecase? change = actions.change;
  final EndAbsenceUsecase? end = actions.end;
  final AbsenceEntity? a = (await actions.watchAbsence(params: absenceId).first).getOrElse(
    () => null,
  );
  final DateTime today = ClinicTime.at(actions.clock.now(), ClinicTime.clinicZone).date;
  final DateTime? from = a == null ? null : DateTime.tryParse(a.fromDate);
  if (a == null || from == null || change == null || end == null || from != today) {
    return null;
  }
  final Either<Failure, Unit> r = a.isOneDay
      ? await end(
          params: (
            member: actions.member,
            absenceId: absenceId,
            reason: DoctorsStrings.absEndBack.tr(),
          ),
        )
      : (await change(
          params: ChangeAbsenceParams(
            member: actions.member,
            absence: a,
            from: DateTime(today.year, today.month, today.day + 1),
            to: DateTime.parse(a.toDate),
            clinicToday: today,
          ),
        )).map((_) => unit);
  if (context.mounted) {
    _toast(context, r.fold((Failure f) => f, (_) => null), DoctorsStrings.saved.tr());
  }
  return r.isRight();
}

void _toast(BuildContext context, Failure? f, String done) => AppToast.show(
  context,
  message: f == null ? done : f.messageKey.tr(),
  tone: f == null ? AppTone.success : AppTone.danger,
);
