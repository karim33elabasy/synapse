import 'package:dartz/dartz.dart' show Either, Unit;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/strings/booking_policy_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/strings/time_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/utils/time_input.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_reason_dialog.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_time_field.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/domain/entities/schedule_entity.dart';
import 'package:synapse/features/doctors/domain/params/doctor_params.dart';
import 'package:synapse/features/doctors/domain/rules/period_rules.dart';
import 'package:synapse/features/doctors/presentation/doctor_actions.dart';

/// A branch the period can be put in.
class PeriodBranch {
  const PeriodBranch({required this.id, required this.name});

  final String id;
  final String name;
}

/// Adds or edits one period (specs/003 T102). Returns true when saved. Hours already in use ask for a
/// reason first; an overlap shows the other period and nothing is saved.
Future<bool> showPeriodDialog(
  BuildContext context, {
  required DoctorActions actions,
  required String doctorId,
  required ScheduleEntity schedule,
  required List<PeriodEntity> existing,
  required List<PeriodBranch> branches,
  required DateTime today,
  List<String>? doctorBranchIds,
  PeriodEntity? period,
  int? weekday,
}) async {
  final bool? saved = await showDialog<bool>(
    context: context,
    builder: (BuildContext _) => _PeriodForm(
      actions: actions,
      doctorId: doctorId,
      schedule: schedule,
      existing: existing,
      branches: branches,
      today: today,
      doctorBranchIds: doctorBranchIds,
      period: period,
      weekday: weekday,
    ),
  );
  return saved ?? false;
}

/// "5:00 pm" style text of a minute of the day, in the app's language.
String clockText(int minutes) =>
    TimeInput.clock(minutes, amLabel: TimeStrings.am.tr(), pmLabel: TimeStrings.pm.tr());

class _PeriodForm extends StatefulWidget {
  const _PeriodForm({
    required this.actions,
    required this.doctorId,
    required this.schedule,
    required this.existing,
    required this.branches,
    required this.today,
    this.doctorBranchIds,
    this.period,
    this.weekday,
  });

  final DoctorActions actions;
  final String doctorId;
  final ScheduleEntity schedule;
  final List<PeriodEntity> existing;
  final List<PeriodBranch> branches;
  final DateTime today;
  final List<String>? doctorBranchIds;
  final PeriodEntity? period;
  final int? weekday;

  @override
  State<_PeriodForm> createState() => _PeriodFormState();
}

class _PeriodFormState extends State<_PeriodForm> {
  late int _weekday = widget.period?.weekday ?? widget.weekday ?? 1;
  late int? _starts = widget.period?.startsMin;
  late int? _ends = widget.period?.endsMin;
  late String? _branchId =
      widget.period?.branchId ?? (widget.branches.length == 1 ? widget.branches.first.id : null);
  late final TextEditingController _room = TextEditingController(text: widget.period?.room ?? '');
  late final TextEditingController _label = TextEditingController(text: widget.period?.label ?? '');

  /// The period's own way of booking; '' follows the doctor's.
  late String _policy = widget.period?.policy?.wire ?? '';
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _room.dispose();
    _label.dispose();
    super.dispose();
  }

  Future<void> _save({String? reason}) async {
    // A time field commits when it loses focus; release focus first so the typed times are read.
    FocusManager.instance.primaryFocus?.unfocus();
    final int? starts = _starts;
    final int? ends = _ends;
    final String? branch = _branchId;
    if (starts == null || ends == null) {
      setState(() => _error = DoctorsStrings.periodTimeRequired.tr());
      return;
    }
    if (branch == null) {
      setState(() => _error = DoctorsStrings.validationPeriodBranch.tr());
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final Either<Failure, Unit> result = await widget.actions.savePeriodUsecase(
      params: SavePeriodParams(
        period: PeriodEntity(
          id: widget.period?.id ?? '',
          scheduleId: widget.schedule.id,
          doctorId: widget.doctorId,
          branchId: branch,
          weekday: _weekday,
          startsMin: starts,
          endsMin: ends,
          room: _room.text,
          label: _label.text,
          policy: BookingPolicy.values.where((BookingPolicy b) => b.wire == _policy).firstOrNull,
        ),
        schedule: widget.schedule,
        existing: widget.existing,
        today: widget.today,
        doctorBranchIds: widget.doctorBranchIds,
        reason: reason,
        member: widget.actions.member,
      ),
    );
    if (!mounted) {
      return;
    }
    final Failure? failure = result.fold((Failure f) => f, (_) => null);
    if (failure == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() => _saving = false);
    if (failure is ReasonRequiredFailure) {
      final String? typed = await showAppReasonDialog(
        context,
        title: DoctorsStrings.reasonTitle.tr(),
        body: DoctorsStrings.reasonBody.tr(),
        presets: <String>[
          DoctorsStrings.reasonNewContract.tr(),
          DoctorsStrings.reasonSeason.tr(),
          DoctorsStrings.reasonRequest.tr(),
          DoctorsStrings.reasonCorrection.tr(),
        ],
        confirmLabel: DoctorsStrings.reasonConfirm.tr(),
        cancelLabel: CommonStrings.cancel.tr(),
        typedLabel: CommonStrings.reasonTyped.tr(),
      );
      if (typed != null && typed.trim().isNotEmpty && mounted) {
        await _save(reason: typed);
      }
      return;
    }
    setState(() {
      _error = failure is PeriodOverlapFailure
          ? DoctorsStrings.validationPeriodOverlap.tr(
              args: <String>[
                TimeStrings.weekday(failure.other.weekday).tr(),
                clockText(failure.other.startsMin),
                clockText(failure.other.endsMin),
              ],
            )
          : failure.messageKey.tr();
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<PeriodBranch> branches = widget.branches;
    PeriodBranch? selected;
    for (final PeriodBranch b in branches) {
      if (b.id == _branchId) {
        selected = b;
      }
    }
    return AppDialog(
      title: (widget.period == null ? DoctorsStrings.periodAdd : DoctorsStrings.periodEdit).tr(),
      body: SizedBox(
        width: AppSizes.s16 * 36,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            AppSelect<int>(
              items: const <int>[1, 2, 3, 4, 5, 6, 7],
              labelOf: (int d) => TimeStrings.weekday(d).tr(),
              value: _weekday,
              placeholder: '',
              label: DoctorsStrings.periodDay.tr(),
              help: DoctorsStrings.infoPeriodDay.tr(),
              description: DoctorsStrings.descPeriodDay.tr(),
              onChanged: (int d) => setState(() => _weekday = d),
            ),
            const SizedBox(height: AppSizes.s12),
            Row(
              // The two fields line up even when one description wraps to a second line.
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Expanded(
                  child: AppTimeField(
                    key: const ValueKey<String>('period_start'),
                    value: _starts,
                    label: DoctorsStrings.periodStart.tr(),
                    help: DoctorsStrings.infoPeriodStart.tr(),
                    description: DoctorsStrings.descPeriodStart.tr(),
                    autofocus: true,
                    // «9» for a start is 9 in the morning; evening starts are typed «5», «6», «8م».
                    window: (start: 7 * 60, end: 18 * 60 + 30),
                    onChanged: (int? m) => setState(() => _starts = m),
                  ),
                ),
                const SizedBox(width: AppSizes.s16),
                Expanded(
                  child: AppTimeField(
                    key: const ValueKey<String>('period_end'),
                    value: _ends,
                    label: DoctorsStrings.periodEnd.tr(),
                    help: DoctorsStrings.infoPeriodEnd.tr(),
                    description: DoctorsStrings.descPeriodEnd.tr(),
                    // «11» after a 5 pm start is 11 pm, not 11 am.
                    window: _starts == null ? null : (start: _starts!, end: _starts! + 12 * 60),
                    anchor: _starts,
                    onChanged: (int? m) => setState(() => _ends = m),
                  ),
                ),
              ],
            ),
            if (branches.length > 1) ...<Widget>[
              const SizedBox(height: AppSizes.s12),
              AppSelect<PeriodBranch>(
                items: branches,
                labelOf: (PeriodBranch b) => b.name,
                value: selected,
                placeholder: '',
                label: DoctorsStrings.periodBranch.tr(),
                help: DoctorsStrings.infoPeriodBranch.tr(),
                description: DoctorsStrings.descPeriodBranch.tr(),
                onChanged: (PeriodBranch b) => setState(() => _branchId = b.id),
              ),
            ],
            const SizedBox(height: AppSizes.s12),
            AppSelect<String>(
              key: const ValueKey<String>('period_policy'),
              items: const <String>[
                '',
                'fixed_time',
                'mixed',
                'period',
                'booking_order',
                'walk_in',
              ],
              labelOf: (String w) => switch (w) {
                'fixed_time' => BookingPolicyStrings.bpPolicyFixed,
                'mixed' => BookingPolicyStrings.bpPolicyMixed,
                'period' => BookingPolicyStrings.bpPolicyPeriod,
                'booking_order' => BookingPolicyStrings.bpPolicyOrder,
                'walk_in' => BookingPolicyStrings.bpPolicyWalkIn,
                _ => DoctorsStrings.periodPolicyDoctor,
              }.tr(),
              value: _policy,
              placeholder: '',
              label: DoctorsStrings.periodPolicy.tr(),
              help: DoctorsStrings.infoPeriodPolicy.tr(),
              description: DoctorsStrings.descPeriodPolicy.tr(),
              onChanged: (String w) => setState(() => _policy = w),
            ),
            const SizedBox(height: AppSizes.s12),
            AppTextField(
              controller: _room,
              label: DoctorsStrings.periodRoom.tr(),
              help: DoctorsStrings.infoPeriodRoom.tr(),
              description: DoctorsStrings.descPeriodRoom.tr(),
            ),
            const SizedBox(height: AppSizes.s12),
            AppTextField(
              controller: _label,
              label: DoctorsStrings.periodLabel.tr(),
              help: DoctorsStrings.infoPeriodLabel.tr(),
              description: DoctorsStrings.descPeriodLabel.tr(),
            ),
            if (_error != null) ...<Widget>[const SizedBox(height: AppSizes.s12), Text(_error!)],
          ],
        ),
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.secondary,
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
        ),
        AppButton(
          label: DoctorsStrings.save.tr(),
          isLoading: _saving,
          onPressed: _saving ? null : () => _save(),
        ),
      ],
    );
  }
}
