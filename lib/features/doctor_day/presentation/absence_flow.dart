import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/presentation/absence_actions.dart';
import 'package:synapse/features/doctor_day/presentation/absence_form_sheet.dart';
import 'package:synapse/features/doctor_day/presentation/manager/absence_form_cubit.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/absence_look.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';

/// "Away…" (specs/011 US1): the form, then the absence screen, or "No patients are affected".
Future<void> recordAbsence(
  BuildContext context, {
  required AbsenceActions actions,
  required DoctorEntity doctor,
  required String branchId,
  List<String> allBranchIds = const <String>[],
  Map<String, String> branchNames = const <String, String>{},
}) async {
  final ({String absenceId, int affected})? saved = await showAbsenceForm(
    context,
    actions: actions,
    doctor: doctor,
    branchId: branchId,
    allBranchIds: allBranchIds,
    branchNames: branchNames,
  );
  if (saved == null || !context.mounted) {
    return;
  }
  if (saved.affected == 0) {
    AppToast.show(context, message: DoctorsStrings.absNoneAffected.tr(), tone: AppTone.success);
    return;
  }
  AppToast.show(
    context,
    message: DoctorsStrings.absAffected.counted(saved.affected),
    tone: AppTone.warning,
  );
  await context.push<void>(AppRoutes.doctorAbsenceOf(saved.absenceId));
}

/// The absence form found an open absence of the same doctor these days join (specs/011 US6):
/// "Add to that absence" or "Record separately"; closing the question saves nothing.
Future<void> askJoinAbsence(
  BuildContext context,
  AbsenceFormCubit cubit,
  AbsenceEntity other,
) async {
  final bool? join = await showAppDialog<bool>(
    context,
    builder: (BuildContext d) => AppDialog(
      title: DoctorsStrings.absJoinTitle.tr(
        args: <String>[
          cubit.doctor.displayName,
          absenceDatesText(other, context.locale.languageCode),
        ],
      ),
      body: Text(DoctorsStrings.absJoinBody.tr()),
      actions: <Widget>[
        AppButton(
          key: const ValueKey<String>('absence_join_no'),
          label: DoctorsStrings.absJoinNo.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(d).pop(false),
        ),
        AppButton(
          key: const ValueKey<String>('absence_join_yes'),
          label: DoctorsStrings.absJoinYes.tr(),
          autofocus: true,
          onPressed: () => Navigator.of(d).pop(true),
        ),
      ],
    ),
  );
  switch (join) {
    case true:
      await cubit.join();
    case false:
      await cubit.recordSeparately();
    case null:
      cubit.dismissJoin();
  }
}
