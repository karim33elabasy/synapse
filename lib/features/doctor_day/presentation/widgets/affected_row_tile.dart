import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_value_text.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/day_sheet_common.dart';
import 'package:synapse/features/doctors/presentation/widgets/period_dialog.dart' show clockText;

/// One affected booking on the absence screen (specs/011 ui-contract): the patient, the phones, the
/// time or number, the service, the branch, what was paid and where it stands.
class AffectedRowTile extends StatelessWidget {
  const AffectedRowTile({required this.row, this.showBranch = false, super.key});

  final AffectedRow row;

  /// The absence covers several branches: say which one.
  final bool showBranch;

  String _when() {
    final int? starts = row.startsMin;
    if (starts != null) {
      return clockText(starts);
    }
    final int? no = row.bookingNo;
    if (no != null) {
      return DoctorsStrings.absNumber.tr(args: <String>['$no']);
    }
    return row.isWalkIn ? DoctorsStrings.absWalkIn.tr() : (row.ticketNo ?? '');
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final List<String> details = <String>[
      if (row.serviceName != null && row.serviceName!.isNotEmpty) row.serviceName!,
      if (showBranch && row.branchName != null) row.branchName!,
      if (row.paidMinor > 0)
        DoctorsStrings.absPaid.tr(args: <String>[dayMoneyText(row.paidMinor, row.currency)]),
    ];
    return Padding(
      key: ValueKey<String>('affected_row_${row.appointmentId}'),
      padding: const EdgeInsetsDirectional.symmetric(vertical: AppSizes.s12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s12,
        children: <Widget>[
          SizedBox(
            width: AppSizes.s64,
            child: Text(_when(), style: context.type.subtitle.copyWith(color: c.textPrimary)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSizes.s4,
              children: <Widget>[
                Text(row.patientName, style: context.type.subtitle.copyWith(color: c.textPrimary)),
                Wrap(
                  spacing: AppSizes.s12,
                  children: <Widget>[
                    for (final String p in row.phones)
                      AppPhoneText(p, style: context.type.body.copyWith(color: c.textSecondary)),
                  ],
                ),
                if (details.isNotEmpty)
                  Text(
                    details.join(' · '),
                    style: context.type.caption.copyWith(color: c.textSecondary),
                  ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: AppSizes.s4,
            children: <Widget>[
              if (row.hereNow)
                AppStatusChip(label: DoctorsStrings.absHereNow.tr(), tone: AppTone.info),
              // Decisions (US2) and calls (US3) add their own words; until then every row needs one.
              AppStatusChip(label: DoctorsStrings.absRowNeeds.tr(), tone: AppTone.warning),
            ],
          ),
        ],
      ),
    );
  }
}
