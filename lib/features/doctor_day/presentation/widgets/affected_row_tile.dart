import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_value_text.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_decision.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/day_sheet_common.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/decision_look.dart';
import 'package:synapse/features/doctors/presentation/widgets/period_dialog.dart' show clockText;

/// One affected booking on the absence screen (specs/011 ui-contract): the patient, the phones, the
/// time or number, the service, the branch, what was paid, where it stands and its choice. A tap
/// opens the choices; the box adds it to "Same for all".
class AffectedRowTile extends StatelessWidget {
  const AffectedRowTile({
    required this.row,
    this.showBranch = false,
    this.doctorNames = const <String, String>{},
    this.selected = false,
    this.onSelect,
    this.onChoose,
    this.onMoney,
    super.key,
  });

  final AffectedRow row;

  /// The absence covers several branches: say which one.
  final bool showBranch;
  final Map<String, String> doctorNames;
  final bool selected;

  /// Null: the row cannot be selected (decided, or the member may not decide).
  final ValueChanged<bool>? onSelect;

  /// Opens the choices; null when the member may not decide.
  final VoidCallback? onChoose;

  /// "What about his money?" after a choice that took the paid visit away (specs/011 US5).
  final VoidCallback? onMoney;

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

  (String, AppTone) _stateLook(String lang) {
    final AbsenceDecision? d = row.decision;
    return switch (row.state) {
      AffectedState.told => (DoctorsStrings.absRowTold.tr(), AppTone.success),
      AffectedState.decided => (decisionText(d!, doctorNames, lang), AppTone.primary),
      AffectedState.needsDecision => (DoctorsStrings.absRowNeeds.tr(), AppTone.warning),
    };
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    final List<String> details = <String>[
      if (row.serviceName != null && row.serviceName!.isNotEmpty) row.serviceName!,
      if (showBranch && row.branchName != null) row.branchName!,
      if (row.paidMinor > 0)
        DoctorsStrings.absPaid.tr(args: <String>[dayMoneyText(row.paidMinor, row.currency)]),
    ];
    final (String, AppTone) look = _stateLook(lang);
    final String? price = priceChangeText(
      row.decision?.oldPriceMinor,
      row.decision?.newPriceMinor,
      row.currency,
    );
    final TextStyle time = context.type.subtitle.copyWith(color: c.textPrimary);
    return Padding(
      key: ValueKey<String>('affected_row_${row.appointmentId}'),
      padding: const EdgeInsetsDirectional.symmetric(vertical: AppSizes.s12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s12,
        children: <Widget>[
          SizedBox(
            width: AppSizes.s64 + AppSizes.s24,
            child: onSelect == null
                ? Text(_when(), style: time)
                : AppCheckbox(
                    key: ValueKey<String>('affected_select_${row.appointmentId}'),
                    value: selected,
                    label: _when(),
                    onChanged: onSelect,
                  ),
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
                if (row.oldTimeTaken)
                  Text(
                    DoctorsStrings.absOldTimeTaken.tr(),
                    key: ValueKey<String>('affected_old_time_taken_${row.appointmentId}'),
                    style: context.type.caption.copyWith(color: c.warning),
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
              AppStatusChip(
                key: ValueKey<String>('affected_state_${row.appointmentId}'),
                label: look.$1,
                tone: look.$2,
              ),
              if (price != null) AppStatusChip(label: price, tone: AppTone.info),
              if (onChoose != null && row.state != AffectedState.told)
                AppButton(
                  key: ValueKey<String>('affected_choose_${row.appointmentId}'),
                  label: row.decision == null
                      ? DoctorsStrings.absChoose.tr()
                      : DoctorsStrings.absChangeChoice.tr(),
                  variant: row.decision == null
                      ? AppButtonVariant.secondary
                      : AppButtonVariant.ghost,
                  onPressed: onChoose,
                ),
              if (onMoney != null)
                AppButton(
                  key: ValueKey<String>('affected_money_${row.appointmentId}'),
                  label: DoctorsStrings.dayMoneyAsk.tr(),
                  variant: AppButtonVariant.soft,
                  onPressed: onMoney,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
