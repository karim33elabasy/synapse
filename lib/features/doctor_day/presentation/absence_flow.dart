import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/doctor_day/presentation/absence_actions.dart';
import 'package:synapse/features/doctor_day/presentation/absence_form_sheet.dart';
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
    message: DoctorsStrings.absAffected.tr(args: <String>['${saved.affected}']),
    tone: AppTone.warning,
  );
  await context.push<void>(AppRoutes.doctorAbsenceOf(saved.absenceId));
}
