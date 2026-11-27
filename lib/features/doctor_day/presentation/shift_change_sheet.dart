import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure_text.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/strings/time_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_clock_picker.dart';
import 'package:synapse/core/widgets/app_date_field.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_time_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/domain/entities/shift_change.dart';
import 'package:synapse/features/doctor_day/presentation/absence_actions.dart';
import 'package:synapse/features/doctor_day/presentation/manager/shift_change_cubit.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/presentation/widgets/period_dialog.dart' show clockText;

/// "Late / leaves early…" (specs/011 US4). After saving it says what moved, and opens the list of
/// the bookings that need a decision when there are any.
Future<void> showShiftChange(
  BuildContext context, {
  required AbsenceActions actions,
  required DoctorEntity doctor,
  required String branchId,
}) async {
  final ShiftSaved? saved = await showAppSideSheet<ShiftSaved>(
    context,
    width: AppSizes.sheetWide,
    builder: (BuildContext sheet) => BlocProvider<ShiftChangeCubit>(
      create: (_) =>
          ShiftChangeCubit(actions: actions, doctor: doctor, branchId: branchId)..start(),
      child: const ShiftChangeSheet(),
    ),
  );
  if (saved == null || !context.mounted) {
    return;
  }
  AppToast.show(
    context,
    message: DoctorsStrings.shiftSaved.tr(
      args: <String>['${saved.moved}', '${saved.listed}', '${saved.startsLater}'],
    ),
    tone: saved.listed > 0 ? AppTone.warning : AppTone.success,
  );
  if (saved.listed > 0 || saved.startsLater > 0 || saved.moved > 0) {
    await context.push<void>(AppRoutes.doctorAbsenceOf(saved.shiftId));
  }
}

class ShiftChangeSheet extends StatelessWidget {
  const ShiftChangeSheet({super.key});

  /// The doctor's scheduled hours that day, a little wider (late arrivals, staying late): «7» lands in them.
  ({int start, int end})? _window(ShiftChangeState s) =>
      s.hasHours ? (start: s.shiftStarts! - 60, end: s.shiftEnds! + 4 * 60) : null;

  /// The doctor's start and end, and now (today), at the top of the clock picker.
  List<TimeSuggestion> _suggestions(ShiftChangeState s) => <TimeSuggestion>[
    if (s.hasHours) ...<TimeSuggestion>[
      TimeSuggestion(
        label: TimeStrings.suggestStart.tr(args: <String>[clockText(s.shiftStarts!)]),
        minutes: s.shiftStarts!,
      ),
      TimeSuggestion(
        label: TimeStrings.suggestEnd.tr(args: <String>[clockText(s.shiftEnds! % 1440)]),
        minutes: s.shiftEnds! % 1440,
      ),
    ],
  ];

  @override
  Widget build(BuildContext context) {
    final ShiftChangeCubit cubit = context.read<ShiftChangeCubit>();
    return BlocConsumer<ShiftChangeCubit, ShiftChangeState>(
      listenWhen: (ShiftChangeState a, ShiftChangeState b) => a.saved == null && b.saved != null,
      listener: (BuildContext context, ShiftChangeState s) => Navigator.of(context).pop(s.saved),
      builder: (BuildContext context, ShiftChangeState s) {
        final AppColors c = context.colors;
        final ShiftChange? change = s.change(cubit.doctor.id, cubit.branchId);
        final ShiftProblem? problem = change?.problem;
        final String? problemText = switch (problem) {
          ShiftProblem.badStart => DoctorsStrings.shiftBadStart.tr(
            args: <String>[clockText(s.shiftStarts!), clockText(s.shiftEnds! % 1440)],
          ),
          ShiftProblem.badEnd => DoctorsStrings.shiftBadEnd.tr(
            args: <String>[clockText(s.startMin ?? s.shiftStarts!), clockText(s.shiftEnds! % 1440)],
          ),
          ShiftProblem.nothing =>
            s.startMin != null || s.endsMin != null || s.hasSaved
                ? DoctorsStrings.shiftNothing.tr()
                : null,
          ShiftProblem.noReason => DoctorsStrings.shiftReasonNeeded.tr(),
          null => null,
        };
        return AppSideSheet(
          key: const ValueKey<String>('shift_change_sheet'),
          title: DoctorsStrings.shiftTitle.tr(args: <String>[cubit.doctor.displayName]),
          closeTooltip: CommonStrings.close.tr(),
          onCloseRequested: () => Navigator.of(context).pop(),
          footer: AppButton(
            key: const ValueKey<String>('shift_change_save'),
            label: DoctorsStrings.absChangeSave.tr(),
            size: AppButtonSize.lg,
            expand: true,
            onPressed: cubit.canSave ? () => unawaited(cubit.save()) : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s16,
            children: <Widget>[
              if (s.failure != null)
                AppStatusChip(
                  label: s.failure!.text(context.locale.languageCode),
                  tone: AppTone.danger,
                ),
              _Day(today: cubit.today, day: s.day, onDay: cubit.setDay),
              Text(
                s.hasHours
                    ? DoctorsStrings.shiftHours.tr(
                        args: <String>[clockText(s.shiftStarts!), clockText(s.shiftEnds! % 1440)],
                      )
                    : (s.loaded ? DoctorsStrings.shiftNoHours.tr() : ''),
                key: const ValueKey<String>('shift_change_hours'),
                style: context.type.body.copyWith(color: c.textSecondary),
              ),
              if (s.hasHours && s.hasSaved)
                Row(
                  spacing: AppSizes.s8,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        DoctorsStrings.shiftSavedNow.tr(
                          args: <String>[
                            clockText(s.savedStart ?? s.shiftStarts!),
                            clockText((s.savedEnd ?? s.shiftEnds!) % 1440),
                          ],
                        ),
                        key: const ValueKey<String>('shift_change_saved_now'),
                        style: context.type.body.copyWith(color: c.textPrimary),
                      ),
                    ),
                    AppButton(
                      key: const ValueKey<String>('shift_change_reset'),
                      label: DoctorsStrings.shiftReset.tr(),
                      variant: AppButtonVariant.ghost,
                      onPressed: cubit.resetToSchedule,
                    ),
                  ],
                ),
              Row(
                spacing: AppSizes.s12,
                children: <Widget>[
                  Expanded(
                    child: AppTimeField(
                      key: ValueKey<String>('shift_change_start_${s.day}_${s.loaded}'),
                      label: DoctorsStrings.shiftStarts.tr(),
                      value: s.startMin,
                      window: _window(s),
                      anchor: s.shiftStarts,
                      suggestions: _suggestions(s),
                      onChanged: cubit.setStart,
                    ),
                  ),
                  Expanded(
                    child: AppTimeField(
                      key: ValueKey<String>('shift_change_end_${s.day}_${s.loaded}'),
                      label: DoctorsStrings.shiftEnds.tr(),
                      value: s.endsMin,
                      window: _window(s),
                      anchor: s.shiftEnds,
                      suggestions: _suggestions(s),
                      onChanged: cubit.setEnd,
                    ),
                  ),
                ],
              ),
              if (problemText != null && problem != ShiftProblem.noReason)
                Text(
                  problemText,
                  key: const ValueKey<String>('shift_change_bad_time'),
                  style: context.type.caption.copyWith(color: c.danger),
                ),
              if (s.crossesMidnight)
                Text(
                  DoctorsStrings.shiftAfterMidnight.tr(),
                  key: const ValueKey<String>('shift_change_after_midnight'),
                  style: context.type.caption.copyWith(color: c.textSecondary),
                ),
              Text(
                DoctorsStrings.shiftHint.tr(),
                style: context.type.caption.copyWith(color: c.textSecondary),
              ),
              AppTextField(
                key: const ValueKey<String>('shift_change_note'),
                label: DoctorsStrings.shiftReason.tr(),
                maxLength: 200,
                onChanged: cubit.setNote,
              ),
              if (problem == ShiftProblem.noReason)
                Text(
                  problemText!,
                  key: const ValueKey<String>('shift_change_reason_needed'),
                  style: context.type.caption.copyWith(color: c.textSecondary),
                ),
              if (s.preview != null) _Preview(preview: s.preview!),
            ],
          ),
        );
      },
    );
  }
}

/// Who the change touches, before saving (review B item 4; specs/011 FR-011: nothing moves).
class _Preview extends StatelessWidget {
  const _Preview({required this.preview});

  final ShiftPreview preview;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final TextStyle body = context.type.body.copyWith(color: c.textPrimary);
    final TextStyle small = context.type.caption.copyWith(color: c.textSecondary);
    String line(AffectedRow r) =>
        r.startsMin == null ? r.patientName : '${clockText(r.startsMin!)} · ${r.patientName}';
    return Column(
      key: const ValueKey<String>('shift_change_preview'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s4,
      children: <Widget>[
        Text(DoctorsStrings.shiftPreviewTitle.tr(), style: context.type.bodyStrong),
        if (preview.listed.isEmpty && preview.startsLater.isEmpty)
          Text(DoctorsStrings.shiftPreviewNone.tr(), style: small),
        if (preview.listed.isNotEmpty) ...<Widget>[
          Text(
            DoctorsStrings.shiftPreviewListed.tr(args: <String>['${preview.listed.length}']),
            key: const ValueKey<String>('shift_change_preview_listed'),
            style: body.copyWith(color: c.warning),
          ),
          for (final AffectedRow r in preview.listed) Text(line(r), style: small),
        ],
        if (preview.startsLater.isNotEmpty) ...<Widget>[
          Text(
            DoctorsStrings.shiftPreviewLater.tr(args: <String>['${preview.startsLater.length}']),
            style: body,
          ),
          for (final AffectedRow r in preview.startsLater) Text(line(r), style: small),
        ],
      ],
    );
  }
}

class _Day extends StatefulWidget {
  const _Day({required this.today, required this.day, required this.onDay});

  final DateTime today;
  final DateTime day;
  final ValueChanged<DateTime?> onDay;

  @override
  State<_Day> createState() => _DayState();
}

class _DayState extends State<_Day> {
  late final TextEditingController _text = TextEditingController(
    text: DateInput.format(widget.day),
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final DateTime t = widget.today;
    return AppDateField(
      key: const ValueKey<String>('shift_change_day'),
      controller: _text,
      label: DoctorsStrings.shiftDay.tr(),
      firstDate: DateTime.utc(t.year, t.month, t.day),
      lastDate: DateTime.utc(t.year, t.month, t.day + 90),
      onDateParsed: widget.onDay,
    );
  }
}
