import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/call_items/presentation/absence_call_list_sheet.dart';
import 'package:synapse/features/call_items/presentation/manager/absence_calls_cubit.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';

/// The absence screen's footer (specs/011 ui-contract): "Call these patients (N)", enabled once at
/// least one row is decided. N counts the patients decided and not told yet.
class AbsenceCallBar extends StatelessWidget {
  const AbsenceCallBar({
    required this.rows,
    required this.actions,
    required this.absenceId,
    required this.doctorName,
    this.shift = false,
    super.key,
  });

  /// A late start or early end (specs/011 US4): its "starts at …" and "moved later" calls need no
  /// decision first, so the list opens at once.
  final bool shift;

  final List<AffectedRow> rows;
  final CallListActions actions;
  final String absenceId;
  final String doctorName;

  /// Opens the call list of [absence] (the Desk's "Call N patients" lands here).
  static void open(
    BuildContext context,
    CallListActions? calls,
    AbsenceEntity? absence,
    Map<String, String> doctorNames,
  ) {
    if (calls == null || absence == null) {
      return;
    }
    unawaited(
      showAbsenceCallList(
        context,
        actions: calls,
        absenceId: absence.id,
        doctorName: doctorNames[absence.doctorId] ?? '',
      ),
    );
  }

  /// The patients to tell: decided, not told.
  static int toTell(List<AffectedRow> rows) => <String>{
    for (final AffectedRow r in rows)
      if (r.decision != null && !r.told) r.contactId,
  }.length;

  @override
  Widget build(BuildContext context) {
    final bool any = shift || rows.any((AffectedRow r) => r.decision != null);
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSizes.s8, bottom: AppSizes.s8),
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: AppButton(
          key: const ValueKey<String>('absence_call_these'),
          label: DoctorsStrings.absCallThese.tr(args: <String>['${toTell(rows)}']),
          icon: AppIcons.phone,
          size: AppButtonSize.lg,
          onPressed: any
              ? () => unawaited(
                  showAbsenceCallList(
                    context,
                    actions: actions,
                    absenceId: absenceId,
                    doctorName: doctorName,
                  ),
                )
              : null,
        ),
      ),
    );
  }
}
