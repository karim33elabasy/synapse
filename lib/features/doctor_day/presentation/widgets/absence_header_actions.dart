import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_date_field.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_reason_dialog.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/rules/absence_rules.dart';
import 'package:synapse/features/doctor_day/presentation/manager/absence_cubit.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/absence_look.dart';

/// The absence screen's "Change dates" and "End absence" (specs/011 US6). Shown to members with
/// `doctors.absence` while the absence is open.
class AbsenceHeaderActions extends StatelessWidget {
  const AbsenceHeaderActions({
    required this.cubit,
    required this.absence,
    required this.doctorName,
    super.key,
  });

  final AbsenceCubit cubit;
  final AbsenceEntity absence;
  final String doctorName;

  @override
  Widget build(BuildContext context) {
    final bool busy = cubit.state.busy;
    return Wrap(
      spacing: AppSizes.s8,
      runSpacing: AppSizes.s8,
      children: <Widget>[
        if (cubit.actions.change != null)
          AppButton(
            key: const ValueKey<String>('absence_change_dates'),
            label: DoctorsStrings.absChangeDates.tr(),
            variant: AppButtonVariant.secondary,
            onPressed: busy ? null : () => unawaited(_change(context)),
          ),
        if (cubit.actions.end != null)
          AppButton(
            key: const ValueKey<String>('absence_end'),
            label: DoctorsStrings.absEnd.tr(),
            variant: AppButtonVariant.danger,
            onPressed: busy ? null : () => unawaited(_end(context)),
          ),
      ],
    );
  }

  Future<void> _change(BuildContext context) async {
    final (DateTime, DateTime)? days = await showAppDialog<(DateTime, DateTime)>(
      context,
      builder: (_) =>
          AbsenceChangeDialog(absence: absence, doctorName: doctorName, today: cubit.clinicToday),
    );
    if (days != null) {
      await cubit.changeDates(days.$1, days.$2);
    }
  }

  Future<void> _end(BuildContext context) async {
    final String? reason = await showAppReasonDialog(
      context,
      title: DoctorsStrings.absEndTitle.tr(args: <String>[doctorName]),
      body: DoctorsStrings.absEndBody.tr(),
      presets: <String>[DoctorsStrings.absEndBack.tr(), DoctorsStrings.absEndCancelled.tr()],
      confirmLabel: DoctorsStrings.absEnd.tr(),
      cancelLabel: CommonStrings.cancel.tr(),
      typedLabel: DoctorsStrings.absEndOther.tr(),
    );
    if (reason != null) {
      await cubit.end(reason);
    }
  }
}

/// The new first and last days of an absence; a part of a day keeps one day. The first day only
/// moves while it is still ahead. Pops `(from, to)`.
class AbsenceChangeDialog extends StatefulWidget {
  const AbsenceChangeDialog({
    required this.absence,
    required this.doctorName,
    required this.today,
    super.key,
  });

  final AbsenceEntity absence;
  final String doctorName;
  final DateTime today;

  @override
  State<AbsenceChangeDialog> createState() => _AbsenceChangeDialogState();
}

class _AbsenceChangeDialogState extends State<AbsenceChangeDialog> {
  late DateTime _from = DateTime.parse(widget.absence.fromDate);
  late DateTime _to = DateTime.parse(widget.absence.toDate);
  late final TextEditingController _fromText = TextEditingController(text: DateInput.format(_from));
  late final TextEditingController _toText = TextEditingController(text: DateInput.format(_to));

  @override
  void dispose() {
    _fromText.dispose();
    _toText.dispose();
    super.dispose();
  }

  bool get _fromMovable => !_day(DateTime.parse(widget.absence.fromDate)).isBefore(widget.today);

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final bool oneDay = widget.absence.hasWindow;
    final List<AbsenceProblem> problems = AbsenceRules.validateChange(
      widget.absence,
      _from,
      oneDay ? _from : _to,
      widget.today,
    );
    final DateTime first = DateTime.utc(widget.today.year, widget.today.month, widget.today.day);
    final DateTime last = DateTime.utc(first.year, first.month, first.day + 365);
    return AppDialog(
      title: DoctorsStrings.absChangeTitle.tr(args: <String>[widget.doctorName]),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          Text(
            DoctorsStrings.absChangeHint.tr(),
            style: context.type.body.copyWith(color: c.textSecondary),
          ),
          if (_fromMovable)
            AppDateField(
              key: const ValueKey<String>('absence_change_from'),
              controller: _fromText,
              label: (oneDay ? DoctorsStrings.absDay : DoctorsStrings.absFirstDay).tr(),
              firstDate: first,
              lastDate: last,
              onDateParsed: (DateTime? d) => setState(() => _from = d == null ? _from : _day(d)),
            ),
          if (!oneDay)
            AppDateField(
              key: const ValueKey<String>('absence_change_to'),
              controller: _toText,
              label: DoctorsStrings.absLastDay.tr(),
              firstDate: first,
              lastDate: last,
              onDateParsed: (DateTime? d) => setState(() => _to = d == null ? _to : _day(d)),
            ),
          for (final AbsenceProblem p in problems)
            Text(
              absenceProblemText(p),
              key: ValueKey<String>('absence_change_problem_${p.name}'),
              style: context.type.caption.copyWith(color: c.danger),
            ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('absence_change_save'),
          label: DoctorsStrings.absChangeSave.tr(),
          onPressed: problems.isEmpty
              ? () => Navigator.of(context).pop((_from, oneDay ? _from : _to))
              : null,
        ),
      ],
    );
  }
}

/// The toast after "Change dates" or "End absence".
String absenceNoticeText(AbsenceNotice n) => switch (n) {
  AbsenceDatesChanged(:final int affected) => DoctorsStrings.absChanged.counted(affected),
  AbsenceEndedNotice() => DoctorsStrings.absEnded.tr(),
};
