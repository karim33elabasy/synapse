import 'dart:async';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/approvals/presentation/ask_approval.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/strings/money_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_date_field.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_time_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/booking/domain/rules/doctor_choice.dart';
import 'package:synapse/features/desk/presentation/widgets/call_dialog.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/domain/entities/day_board.dart';
import 'package:synapse/features/doctor_day/domain/rules/absence_planner.dart';
import 'package:synapse/features/doctor_day/domain/rules/late_planner.dart';
import 'package:synapse/features/doctor_day/presentation/doctor_day_actions.dart';
import 'package:synapse/features/doctor_day/presentation/manager/doctor_today_cubit.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/day_status_look.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/presentation/widgets/period_dialog.dart' show clockText;

/// "Dr X today" (specs/011, first slice): the quick actions for one doctor of the Today view.
Future<void> showDoctorToday(
  BuildContext context, {
  required DoctorDayActions actions,
  required DoctorEntity doctor,
  required String branchId,
  required List<DoctorEntity> others,
  required DayBoard board,
  required VoidCallback onOpenProfile,
  required VoidCallback onOpenWeek,
  List<String> allBranchIds = const <String>[],
  Map<String, String> branchNames = const <String, String>{},
  int? shiftStartMin,
  int? shiftEndMin,
}) {
  return showAppSideSheet<void>(
    context,
    width: AppSizes.sheetWide,
    builder: (BuildContext sheet) => BlocProvider<DoctorTodayCubit>(
      create: (_) => DoctorTodayCubit(
        actions: actions,
        doctor: doctor,
        branchId: branchId,
        others: others,
        board: board,
        allBranchIds: allBranchIds,
        shiftStartMin: shiftStartMin,
        shiftEndMin: shiftEndMin,
      )..start(),
      child: DoctorTodaySheet(
        canManage: actions.canManage,
        others: others,
        branchNames: branchNames,
        onClose: () => Navigator.of(sheet).pop(),
        onOpenProfile: () {
          Navigator.of(sheet).pop();
          onOpenProfile();
        },
        onOpenWeek: () {
          Navigator.of(sheet).pop();
          onOpenWeek();
        },
      ),
    ),
  );
}

class DoctorTodaySheet extends StatelessWidget {
  const DoctorTodaySheet({
    required this.canManage,
    required this.others,
    required this.onClose,
    required this.onOpenProfile,
    required this.onOpenWeek,
    this.branchNames = const <String, String>{},
    super.key,
  });

  final bool canManage;
  final List<DoctorEntity> others;

  /// Branch names by id, shown on the rows of an absence at all his branches.
  final Map<String, String> branchNames;
  final VoidCallback onClose;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenWeek;

  @override
  Widget build(BuildContext context) {
    final DoctorTodayCubit cubit = context.read<DoctorTodayCubit>();
    return BlocConsumer<DoctorTodayCubit, DoctorTodayState>(
      listenWhen: (DoctorTodayState a, DoctorTodayState b) =>
          (b.failure != null && a.failure != b.failure) || a.saved != b.saved,
      listener: (BuildContext context, DoctorTodayState s) {
        if (s.failure != null) {
          AppToast.show(context, message: s.failure!.messageKey.tr(), tone: AppTone.danger);
        } else {
          AppToast.show(context, message: DoctorsStrings.saved.tr(), tone: AppTone.success);
        }
      },
      builder: (BuildContext context, DoctorTodayState s) {
        final _Names names = _Names(<DoctorEntity>[cubit.doctor, ...others, ...cubit.allDoctors]);
        return switch (s.mode) {
          TodaySheetMode.menu => AppSideSheet(
            key: const ValueKey<String>('doctor_today_sheet'),
            title: DeskStrings.deskDoctorToday.tr(args: <String>[cubit.doctor.displayName]),
            closeTooltip: CommonStrings.close.tr(),
            onCloseRequested: onClose,
            child: _Menu(
              state: s,
              canManage: canManage,
              onOpenProfile: onOpenProfile,
              onOpenWeek: onOpenWeek,
            ),
          ),
          TodaySheetMode.stopBookings => _StopBookings(state: s, onClose: onClose),
          TodaySheetMode.absence => _Absence(
            state: s,
            names: names,
            branchNames: branchNames,
            onClose: onClose,
          ),
          TodaySheetMode.late => _Late(state: s, names: names, onClose: onClose),
          TodaySheetMode.done => _CallList(state: s, names: names, onClose: onClose),
        };
      },
    );
  }
}

/// Doctor names by id, for the rows and the call list.
class _Names {
  _Names(List<DoctorEntity> doctors)
    : _byId = <String, String>{for (final DoctorEntity d in doctors) d.id: d.displayName};

  final Map<String, String> _byId;

  String of(String? id) => id == null ? '' : (_byId[id] ?? '');
}

class _Menu extends StatelessWidget {
  const _Menu({
    required this.state,
    required this.canManage,
    required this.onOpenProfile,
    required this.onOpenWeek,
  });

  final DoctorTodayState state;
  final bool canManage;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenWeek;

  @override
  Widget build(BuildContext context) {
    final DoctorTodayCubit cubit = context.read<DoctorTodayCubit>();
    final AppColors c = context.colors;
    final DoctorDayStatus? status = state.board.statusOf(cubit.doctor.id);
    final (String, AppTone)? look = dayKindLook(status);
    final (String, AppTone)? late = dayLateLook(status);
    final DoctorDayLoad load = state.board.loadOf(cubit.doctor.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s12,
      children: <Widget>[
        Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            if (look != null)
              AppStatusChip(
                key: const ValueKey<String>('doctor_today_status'),
                label: look.$1,
                tone: look.$2,
              ),
            if (late != null)
              AppStatusChip(
                key: const ValueKey<String>('doctor_today_late'),
                label: late.$1,
                tone: late.$2,
              ),
            Text(
              DoctorsStrings.dayLoad.tr(args: <String>['${load.booked}', '${load.waiting}']),
              style: context.type.body.copyWith(color: c.textSecondary),
            ),
            if (load.inRoomName != null)
              Text(
                '${DeskStrings.deskInRoom.tr()}: ${load.inRoomName}',
                style: context.type.body.copyWith(color: c.textSecondary),
              ),
          ],
        ),
        if (canManage) ...<Widget>[
          _ActionRow(
            key: const ValueKey<String>('day_act_stop'),
            icon: AppIcons.lock,
            title: DoctorsStrings.dayActStop.tr(),
            subtitle: DoctorsStrings.dayActStopHint.tr(),
            onPressed: cubit.openStopBookings,
          ),
          if (status == null || !status.isAbsent)
            _ActionRow(
              key: const ValueKey<String>('day_act_late'),
              icon: AppIcons.clock,
              title: DoctorsStrings.dayActLate.tr(),
              subtitle: DoctorsStrings.dayActLateHint.tr(),
              onPressed: () => unawaited(cubit.openLate()),
            ),
          _ActionRow(
            key: const ValueKey<String>('day_act_leaving'),
            icon: AppIcons.warning,
            title: DoctorsStrings.dayActLeaving.tr(),
            subtitle: DoctorsStrings.dayActLeavingHint.tr(),
            danger: true,
            onPressed: () => unawaited(cubit.openAbsence(emergency: true)),
          ),
          _ActionRow(
            key: const ValueKey<String>('day_act_absent'),
            icon: AppIcons.calendar,
            title: DoctorsStrings.dayActAbsent.tr(),
            subtitle: DoctorsStrings.dayActLeavingHint.tr(),
            onPressed: () => unawaited(cubit.openAbsence(emergency: false)),
          ),
          if (status != null)
            _ActionRow(
              key: const ValueKey<String>('day_act_back'),
              icon: AppIcons.checkCircle,
              title: DoctorsStrings.dayActBack.tr(),
              onPressed: state.busy
                  ? null
                  : () => unawaited(
                      cubit.saveStatus(cubit.statusOf(DayStatusKind.available, keepLate: false)),
                    ),
            ),
        ],
        _ActionRow(
          key: const ValueKey<String>('day_act_profile'),
          icon: AppIcons.user,
          title: DoctorsStrings.dayActProfile.tr(),
          onPressed: onOpenProfile,
        ),
        _ActionRow(
          key: const ValueKey<String>('day_act_week'),
          icon: AppIcons.clock,
          title: DoctorsStrings.dayActWeek.tr(),
          onPressed: onOpenWeek,
        ),
      ],
    );
  }
}

/// One large action of the sheet: icon, title and a short line under it.
class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.title,
    required this.onPressed,
    this.subtitle,
    this.danger = false,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool danger;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final Color tint = danger ? c.danger : c.primary;
    return AppPressable(
      onPressed: onPressed,
      radius: AppSizes.r8,
      semanticLabel: title,
      builder: (BuildContext context, PressState p) => Container(
        padding: const EdgeInsets.all(AppSizes.s16),
        decoration: BoxDecoration(
          color: p.hovered ? c.surfaceSunken : c.surface,
          borderRadius: BorderRadius.circular(AppSizes.r8),
          border: Border.all(color: c.border),
        ),
        child: Row(
          spacing: AppSizes.s12,
          children: <Widget>[
            Icon(icon, size: AppSizes.s24, color: p.enabled ? tint : c.textSecondary),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSizes.s4,
                children: <Widget>[
                  Text(title, style: context.type.subtitle.copyWith(color: c.textPrimary)),
                  if (subtitle != null)
                    Text(subtitle!, style: context.type.caption.copyWith(color: c.textSecondary)),
                ],
              ),
            ),
            Icon(AppIcons.chevronEnd(context), size: AppSizes.s16, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _StopBookings extends StatefulWidget {
  const _StopBookings({required this.state, required this.onClose});

  final DoctorTodayState state;
  final VoidCallback onClose;

  @override
  State<_StopBookings> createState() => _StopBookingsState();
}

class _StopBookingsState extends State<_StopBookings> {
  late DayStatusKind _kind;
  final TextEditingController _max = TextEditingController();
  int? _leaves;

  @override
  void initState() {
    super.initState();
    final DoctorTodayCubit cubit = context.read<DoctorTodayCubit>();
    final DoctorDayStatus? s = widget.state.board.statusOf(cubit.doctor.id);
    _kind = switch (s?.kind) {
      DayStatusKind.limited => DayStatusKind.limited,
      DayStatusKind.leavesAt => DayStatusKind.leavesAt,
      _ => DayStatusKind.closed,
    };
    _max.text = s?.maxBookings == null ? '' : '${s!.maxBookings}';
    _leaves = s?.leavesAtMin;
  }

  @override
  void dispose() {
    _max.dispose();
    super.dispose();
  }

  int? get _maxValue {
    final int? v = int.tryParse(_max.text.trim());
    return v == null || v < 1 || v > 500 ? null : v;
  }

  bool get _ready => switch (_kind) {
    DayStatusKind.limited => _maxValue != null,
    DayStatusKind.leavesAt => _leaves != null,
    _ => true,
  };

  @override
  Widget build(BuildContext context) {
    final DoctorTodayCubit cubit = context.read<DoctorTodayCubit>();
    final int booked = widget.state.board.loadOf(cubit.doctor.id).booked;
    return AppSideSheet(
      key: const ValueKey<String>('doctor_stop_sheet'),
      title: DoctorsStrings.dayActStop.tr(),
      closeTooltip: CommonStrings.close.tr(),
      onCloseRequested: widget.onClose,
      footer: Row(
        spacing: AppSizes.s8,
        children: <Widget>[
          AppButton(
            label: CommonStrings.back.tr(),
            variant: AppButtonVariant.secondary,
            size: AppButtonSize.lg,
            onPressed: cubit.back,
          ),
          Expanded(
            child: AppButton(
              key: const ValueKey<String>('day_stop_save'),
              label: CommonStrings.save.tr(),
              size: AppButtonSize.lg,
              expand: true,
              onPressed: !_ready || widget.state.busy
                  ? null
                  : () => unawaited(
                      cubit.saveStatus(cubit.statusOf(_kind, max: _maxValue, leavesAtMin: _leaves)),
                    ),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          AppSegmented<DayStatusKind>(
            segments: <AppSegment<DayStatusKind>>[
              AppSegment<DayStatusKind>(
                value: DayStatusKind.closed,
                label: DoctorsStrings.dayStopNone.tr(),
              ),
              AppSegment<DayStatusKind>(
                value: DayStatusKind.limited,
                label: DoctorsStrings.dayStopMax.tr(),
              ),
              AppSegment<DayStatusKind>(
                value: DayStatusKind.leavesAt,
                label: DoctorsStrings.dayStopLeaves.tr(),
              ),
            ],
            value: _kind,
            help: DoctorsStrings.dayStopHelp.tr(),
            onChanged: (DayStatusKind k) => setState(() => _kind = k),
          ),
          if (_kind == DayStatusKind.limited)
            AppTextField(
              key: const ValueKey<String>('day_stop_max'),
              controller: _max,
              kind: AppTextFieldKind.number,
              label: DoctorsStrings.dayStopMaxLabel.tr(),
              hint: DoctorsStrings.dayStopMaxHint.tr(args: <String>['$booked']),
              autofocus: true,
              onChanged: (_) => setState(() {}),
            ),
          if (_kind == DayStatusKind.leavesAt)
            AppTimeField(
              key: const ValueKey<String>('day_stop_leaves'),
              value: _leaves,
              label: DoctorsStrings.dayStopLeaves.tr(),
              autofocus: true,
              onChanged: (int? m) => setState(() => _leaves = m),
            ),
        ],
      ),
    );
  }
}

/// One choice in a select: a label and the decision (null = "as for all").
class _Choice {
  const _Choice(this.label, this.decision);

  final String label;
  final PatientDecision? decision;

  @override
  bool operator ==(Object other) => other is _Choice && other.decision == decision;

  @override
  int get hashCode => decision.hashCode;
}

String _placeText(BuildContext context, FreePlace p) =>
    '${AppFormat.date(p.day, context.locale.languageCode)} · ${clockText(p.startsMin)}';

String _doctorText(DoctorOption o, DateTime today) {
  final String name = o.doctor.displayName;
  if (o.freeDay == today && o.freeMin != null) {
    return DoctorsStrings.dayDoctorFree.tr(args: <String>[name, clockText(o.freeMin!)]);
  }
  if ((o.waiting ?? 0) > 0) {
    return DoctorsStrings.dayDoctorWaiting.tr(args: <String>[name, '${o.waiting}']);
  }
  return name;
}

/// What a decision will do, in plain words.
String _planText(BuildContext context, PatientDecision? d, _Names names) {
  if (d == null) {
    return DoctorsStrings.dayRowNoChoice.tr();
  }
  return switch (d.kind) {
    DecisionKind.otherDoctor => DoctorsStrings.dayRowTo.tr(args: <String>[names.of(d.doctorId)]),
    DecisionKind.sameDoctorLater => DoctorsStrings.dayRowTo.tr(
      args: <String>[d.place == null ? '' : _placeText(context, d.place!)],
    ),
    DecisionKind.cancel => DoctorsStrings.dayDecCancel.tr(),
    DecisionKind.sendHome => DoctorsStrings.dayDecHome.tr(),
  };
}

/// The choices for a booking still to come: another doctor today, the same doctor later, cancel.
List<_Choice> _bookingChoicesOf(BuildContext context, DoctorTodayState s, DateTime today) =>
    <_Choice>[
      for (final DoctorOption o in s.candidates)
        _Choice(
          '${DoctorsStrings.dayDecOther.tr()}: ${_doctorText(o, today)}',
          PatientDecision(kind: DecisionKind.otherDoctor, doctorId: o.doctor.id),
        ),
      for (final FreePlace p in s.places.take(8))
        _Choice(
          '${DoctorsStrings.dayDecLater.tr()}: ${_placeText(context, p)}',
          PatientDecision(kind: DecisionKind.sameDoctorLater, place: p),
        ),
      _Choice(DoctorsStrings.dayDecCancel.tr(), const PatientDecision(kind: DecisionKind.cancel)),
    ];

/// The choices of one booking still to come. A booking of another day or branch moves to a doctor
/// free on that same day there ("Another doctor, same day").
List<_Choice> _rowChoicesOf(
  BuildContext context,
  DoctorTodayState s,
  AffectedPatient p,
  List<_Choice> here,
) {
  if (AbsencePlanner.dayKey(p) == s.hereKey) {
    return here;
  }
  final DateTime day = DateTime.parse(p.appointment.date);
  return <_Choice>[
    for (final DoctorOption o in s.doctorsFor(p))
      _Choice(
        '${(p.isWaiting ? DoctorsStrings.dayDecOtherQueue : DoctorsStrings.dayDecOtherSameDay).tr()}: '
        '${_doctorText(o, day)}',
        PatientDecision(kind: DecisionKind.otherDoctor, doctorId: o.doctor.id),
      ),
    ...here.where((_Choice x) => x.decision?.kind != DecisionKind.otherDoctor),
  ];
}

/// An amount with its currency, digits left to right.
String _moneyText(int minor, String currency) {
  final String? key = MoneyStrings.symbolKey(currency);
  final String amount = MoneyFormat.amount(Money(minor, CurrencyCode.of(currency)));
  return '\u2066$amount\u2069 ${key == null ? currency : key.tr()}';
}

String _when(AffectedPatient p) {
  final int? starts = p.appointment.startsMin;
  if (starts != null) {
    return clockText(starts);
  }
  final int? no = p.appointment.bookingNo ?? p.ticket?.bookingNo;
  if (no != null) {
    return '#$no';
  }
  return p.ticket?.ticketNo ?? '';
}

class _Absence extends StatefulWidget {
  const _Absence({
    required this.state,
    required this.names,
    required this.branchNames,
    required this.onClose,
  });

  final DoctorTodayState state;
  final _Names names;
  final Map<String, String> branchNames;
  final VoidCallback onClose;

  @override
  State<_Absence> createState() => _AbsenceState();
}

class _AbsenceState extends State<_Absence> {
  final TextEditingController _text = TextEditingController();
  final TextEditingController _until = TextEditingController();
  bool _pickUntil = false;

  @override
  void initState() {
    super.initState();
    _pickUntil = widget.state.untilDate != null;
  }

  @override
  void dispose() {
    _text.dispose();
    _until.dispose();
    super.dispose();
  }

  String _reasonLabel(DayAbsenceReason r) => switch (r) {
    DayAbsenceReason.emergency => DoctorsStrings.dayReasonEmergency.tr(),
    DayAbsenceReason.sick => DoctorsStrings.dayReasonSick.tr(),
    DayAbsenceReason.other => DoctorsStrings.dayReasonOther.tr(),
  };

  /// The words written on every change ("Doctor absent – emergency").
  String _written(DoctorTodayState s) {
    final String why = s.reason == DayAbsenceReason.other || s.reasonText.trim().isNotEmpty
        ? (s.reasonText.trim().isEmpty ? _reasonLabel(s.reason) : s.reasonText.trim())
        : _reasonLabel(s.reason);
    final String out = DoctorsStrings.dayWritten.tr(args: <String>[why]);
    return out.length > 200 ? out.substring(0, 200) : out;
  }

  List<_Choice> _waitingChoices(DoctorTodayState s, DateTime today) => <_Choice>[
    for (final DoctorOption o in s.candidates)
      _Choice(
        '${DoctorsStrings.dayDecOtherQueue.tr()}: ${_doctorText(o, today)}',
        PatientDecision(kind: DecisionKind.otherDoctor, doctorId: o.doctor.id),
      ),
    _Choice(DoctorsStrings.dayDecHome.tr(), const PatientDecision(kind: DecisionKind.sendHome)),
  ];

  @override
  Widget build(BuildContext context) {
    final DoctorTodayCubit cubit = context.read<DoctorTodayCubit>();
    final DoctorTodayState s = widget.state;
    final AppColors c = context.colors;
    final DateTime today = cubit.now.date;
    final List<(AffectedPatient, PatientDecision?)> plan = s.plan;
    final List<(AffectedPatient, PatientDecision?)> here = <(AffectedPatient, PatientDecision?)>[
      for (final (AffectedPatient, PatientDecision?) r in plan)
        if (r.$1.isWaiting) r,
    ];
    final List<(AffectedPatient, PatientDecision?)> coming = <(AffectedPatient, PatientDecision?)>[
      for (final (AffectedPatient, PatientDecision?) r in plan)
        if (!r.$1.isWaiting) r,
    ];
    final int decided = plan.where(((AffectedPatient, PatientDecision?) r) => r.$2 != null).length;
    final bool needsText = s.reason == DayAbsenceReason.other && s.reasonText.trim().isEmpty;
    final List<_Choice> bookingChoices = _bookingChoicesOf(context, s, today);
    final List<_Choice> waitingChoices = _waitingChoices(s, today);
    final bool ranged = s.untilDate != null;
    final String toComeLabel = (ranged ? DoctorsStrings.dayToComeRange : DoctorsStrings.dayToCome)
        .tr(args: <String>['${coming.length}']);
    return AppSideSheet(
      key: const ValueKey<String>('doctor_absence_sheet'),
      title: (s.emergency ? DoctorsStrings.dayActLeaving : DoctorsStrings.dayActAbsent).tr(),
      closeTooltip: CommonStrings.close.tr(),
      onCloseRequested: widget.onClose,
      footer: Row(
        spacing: AppSizes.s8,
        children: <Widget>[
          AppButton(
            label: CommonStrings.back.tr(),
            variant: AppButtonVariant.secondary,
            size: AppButtonSize.lg,
            onPressed: s.busy ? null : cubit.back,
          ),
          Expanded(
            child: AppButton(
              key: const ValueKey<String>('day_absence_apply'),
              label: s.affected.isEmpty
                  ? DoctorsStrings.dayApplyNone.tr()
                  : DoctorsStrings.dayApply.tr(args: <String>['$decided']),
              size: AppButtonSize.lg,
              variant: AppButtonVariant.danger,
              expand: true,
              onPressed: s.busy || needsText ? null : () => unawaited(cubit.apply(_written(s))),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          AppSegmented<DayAbsenceReason>(
            label: DoctorsStrings.dayReason.tr(),
            segments: <AppSegment<DayAbsenceReason>>[
              for (final DayAbsenceReason r in DayAbsenceReason.values)
                AppSegment<DayAbsenceReason>(value: r, label: _reasonLabel(r)),
            ],
            value: s.reason,
            onChanged: cubit.setReason,
          ),
          AppTextField(
            key: const ValueKey<String>('day_absence_text'),
            controller: _text,
            label: DoctorsStrings.dayReasonText.tr(),
            optionalTag: s.reason == DayAbsenceReason.other ? null : PatientsStrings.optional.tr(),
            maxLength: 120,
            onChanged: cubit.setReasonText,
          ),
          AppSegmented<bool>(
            key: const ValueKey<String>('day_absence_how_long'),
            label: DoctorsStrings.dayHowLong.tr(),
            segments: <AppSegment<bool>>[
              AppSegment<bool>(value: false, label: DoctorsStrings.dayTodayOnly.tr()),
              AppSegment<bool>(value: true, label: DoctorsStrings.dayUntil.tr()),
            ],
            value: _pickUntil,
            onChanged: (bool v) {
              setState(() => _pickUntil = v);
              if (!v) {
                _until.clear();
                unawaited(cubit.setUntil(null));
              }
            },
          ),
          if (_pickUntil)
            AppDateField(
              key: const ValueKey<String>('day_absence_until'),
              controller: _until,
              label: DoctorsStrings.dayUntilLabel.tr(),
              help: DoctorsStrings.dayRangeTooLong.tr(),
              firstDate: DateTime.utc(today.year, today.month, today.day + 1),
              lastDate: DateTime.utc(today.year, today.month, today.day + DoctorTodayCubit.maxDays),
              onDateParsed: (DateTime? d) => unawaited(cubit.setUntil(d)),
            ),
          if (cubit.doctorBranchIds.length > 1)
            AppSegmented<bool>(
              key: const ValueKey<String>('day_absence_where'),
              label: DoctorsStrings.dayWhere.tr(),
              segments: <AppSegment<bool>>[
                AppSegment<bool>(value: false, label: DoctorsStrings.dayThisBranch.tr()),
                AppSegment<bool>(value: true, label: DoctorsStrings.dayAllBranches.tr()),
              ],
              value: s.allBranches,
              onChanged: cubit.setAllBranches,
            ),
          if (s.affected.isEmpty)
            Text(
              DoctorsStrings.dayAffectedNone.tr(),
              key: const ValueKey<String>('day_absence_none'),
              style: context.type.body.copyWith(color: c.textSecondary),
            )
          else ...<Widget>[
            Text(DoctorsStrings.dayForAll.tr(), style: context.type.subtitle),
            if (s.candidates.isEmpty)
              Text(
                DoctorsStrings.dayDoctorNone.tr(),
                style: context.type.caption.copyWith(color: c.textSecondary),
              ),
            if (s.placesLoaded && s.places.isEmpty)
              Text(
                DoctorsStrings.dayNoPlaces.tr(),
                style: context.type.caption.copyWith(color: c.textSecondary),
              ),
            if (coming.isNotEmpty)
              AppSelect<_Choice>(
                key: const ValueKey<String>('day_absence_all'),
                label: toComeLabel,
                items: <_Choice>[
                  ...bookingChoices.where(
                    (_Choice x) => x.decision?.kind != DecisionKind.sameDoctorLater,
                  ),
                  if (s.hasOtherDays)
                    _Choice(
                      DoctorsStrings.dayDecOtherSameDay.tr(),
                      const PatientDecision(kind: DecisionKind.otherDoctor),
                    ),
                  if (s.places.isNotEmpty)
                    _Choice(
                      DoctorsStrings.dayDecLater.tr(),
                      const PatientDecision(kind: DecisionKind.sameDoctorLater),
                    ),
                ],
                labelOf: (_Choice x) => x.label,
                value: _Choice('', s.all),
                placeholder: DoctorsStrings.dayDoctorPick.tr(),
                onChanged: (_Choice x) => cubit.setAll(x.decision!),
              ),
            if (here.isNotEmpty)
              AppSelect<_Choice>(
                key: const ValueKey<String>('day_absence_all_waiting'),
                label: DoctorsStrings.dayHereNow.tr(args: <String>['${here.length}']),
                items: waitingChoices,
                labelOf: (_Choice x) => x.label,
                value: _Choice('', s.allWaiting),
                placeholder: DoctorsStrings.dayDoctorPick.tr(),
                onChanged: (_Choice x) => cubit.setAllWaiting(x.decision!),
              ),
            if (here.isNotEmpty) ...<Widget>[
              Text(
                DoctorsStrings.dayHereNow.tr(args: <String>['${here.length}']),
                style: context.type.subtitle,
              ),
              for (final (AffectedPatient p, PatientDecision? d) in here)
                _PatientRow(
                  patient: p,
                  planned: _planText(context, d, widget.names),
                  undecided: d == null,
                  choices: <_Choice>[
                    _Choice(DoctorsStrings.dayRowSame.tr(), null),
                    ..._rowChoicesOf(context, s, p, waitingChoices),
                  ],
                  value: _Choice('', s.overrides[p.id]),
                  onChanged: (PatientDecision? x) => cubit.setOverride(p.id, x),
                ),
            ],
            if (coming.isNotEmpty) ...<Widget>[
              Text(toComeLabel, style: context.type.subtitle),
              for (final (int i, (AffectedPatient p, PatientDecision? d))
                  in coming.indexed) ...<Widget>[
                if (ranged && (i == 0 || coming[i - 1].$1.appointment.date != p.appointment.date))
                  Text(
                    AppFormat.date(DateTime.parse(p.appointment.date), context.locale.languageCode),
                    key: ValueKey<String>('day_absence_day_${p.appointment.date}'),
                    style: context.type.bodyStrong.copyWith(color: c.textSecondary),
                  ),
                _PatientRow(
                  patient: p,
                  branch: s.allBranches ? widget.branchNames[p.appointment.branchId] : null,
                  planned: _planText(context, d, widget.names),
                  undecided: d == null,
                  choices: <_Choice>[
                    _Choice(DoctorsStrings.dayRowSame.tr(), null),
                    ..._rowChoicesOf(context, s, p, bookingChoices),
                  ],
                  value: _Choice('', s.overrides[p.id]),
                  onChanged: (PatientDecision? x) => cubit.setOverride(p.id, x),
                ),
              ],
            ],
          ],
        ],
      ),
    );
  }
}

class _PatientRow extends StatelessWidget {
  const _PatientRow({
    required this.patient,
    required this.planned,
    required this.undecided,
    required this.choices,
    required this.value,
    required this.onChanged,
    this.branch,
  });

  final AffectedPatient patient;

  /// The branch name, when the list holds several branches.
  final String? branch;
  final String planned;
  final bool undecided;
  final List<_Choice> choices;
  final _Choice value;
  final ValueChanged<PatientDecision?> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    // A later place of another branch is not offered: the booking keeps its branch.
    final List<_Choice> mine = <_Choice>[
      for (final _Choice x in choices)
        if (x.decision?.place == null || x.decision!.place!.fits(patient.appointment.branchId)) x,
    ];
    return Container(
      key: ValueKey<String>('day_absence_row_${patient.id}'),
      padding: const EdgeInsets.all(AppSizes.s12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSizes.r8),
        border: Border.all(color: undecided ? c.warning : c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              Text(_when(patient), style: context.type.bodyStrong),
              Expanded(
                child: Text(
                  patient.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                ),
              ),
              if (branch != null)
                Text(branch!, style: context.type.caption.copyWith(color: c.textSecondary)),
            ],
          ),
          Text(
            planned,
            style: context.type.caption.copyWith(color: undecided ? c.warning : c.textSecondary),
          ),
          AppSelect<_Choice>(
            items: mine,
            labelOf: (_Choice x) => x.label,
            value: mine.contains(value) ? value : mine.first,
            placeholder: DoctorsStrings.dayRowSame.tr(),
            onChanged: (_Choice x) => onChanged(x.decision),
          ),
        ],
      ),
    );
  }
}

class _CallList extends StatelessWidget {
  const _CallList({required this.state, required this.names, required this.onClose});

  final DoctorTodayState state;
  final _Names names;
  final VoidCallback onClose;

  String _result(BuildContext context, AppliedChange r) {
    if (!r.done) {
      return DoctorsStrings.dayResFailed.tr(args: <String>[r.failure!.messageKey.tr()]);
    }
    return switch (r.decision.kind) {
      DecisionKind.cancel => DoctorsStrings.dayResCancelled.tr(),
      DecisionKind.sendHome => DoctorsStrings.dayResHome.tr(),
      DecisionKind.otherDoctor =>
        r.startsMin != null && !r.patient.isWaiting
            ? DoctorsStrings.dayResDoctorAt.tr(
                args: <String>[names.of(r.doctorId), clockText(r.startsMin!)],
              )
            : DoctorsStrings.dayResDoctor.tr(args: <String>[names.of(r.doctorId)]),
      DecisionKind.sameDoctorLater => DoctorsStrings.dayResLater.tr(
        args: <String>[r.decision.place == null ? '' : _placeText(context, r.decision.place!)],
      ),
    };
  }

  Future<void> _call(BuildContext context, AppliedChange r) async {
    final DoctorTodayCubit cubit = context.read<DoctorTodayCubit>();
    final CallOutcome? o = await showCallDialog(
      context,
      appointment: r.patient.appointment,
      canChangeTime: false,
      canCancel: false,
      comingLabel: DoctorsStrings.dayTold.tr(),
    );
    if (o == CallOutcome.coming) {
      unawaited(cubit.markCall(r.patient.id, CallMark.told));
    } else if (o == CallOutcome.noAnswer) {
      unawaited(cubit.markCall(r.patient.id, CallMark.noAnswer));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return AppSideSheet(
      key: const ValueKey<String>('doctor_call_list_sheet'),
      title: DoctorsStrings.dayCallTitle.tr(),
      closeTooltip: CommonStrings.close.tr(),
      onCloseRequested: onClose,
      footer: AppButton(
        key: const ValueKey<String>('day_call_done'),
        label: DoctorsStrings.dayDone.tr(),
        size: AppButtonSize.lg,
        expand: true,
        onPressed: onClose,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          Text(
            state.results.isEmpty
                ? DoctorsStrings.dayAffectedNone.tr()
                : DoctorsStrings.dayCallHint.tr(),
            style: context.type.body.copyWith(color: c.textSecondary),
          ),
          for (final AppliedChange r in state.results)
            Container(
              key: ValueKey<String>('day_call_row_${r.patient.id}'),
              padding: const EdgeInsets.all(AppSizes.s12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppSizes.r8),
                border: Border.all(color: r.done ? c.border : c.danger),
              ),
              child: Row(
                spacing: AppSizes.s12,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: AppSizes.s4,
                      children: <Widget>[
                        Text(
                          r.patient.name,
                          style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                        ),
                        if ((r.patient.phone ?? '').isNotEmpty)
                          Text(
                            r.patient.phone!,
                            textDirection: ui.TextDirection.ltr,
                            style: context.type.caption.copyWith(color: c.textSecondary),
                          ),
                        Text(
                          _result(context, r),
                          style: context.type.body.copyWith(
                            color: r.done ? c.textPrimary : c.danger,
                          ),
                        ),
                        if (state.money[r.patient.id] != null)
                          _MoneyBox(patientId: r.patient.id, money: state.money[r.patient.id]!),
                      ],
                    ),
                  ),
                  if (state.calls[r.patient.id] != null)
                    AppStatusChip(
                      label:
                          (state.calls[r.patient.id] == CallMark.told
                                  ? DoctorsStrings.dayTold
                                  : DoctorsStrings.dayNoAnswer)
                              .tr(),
                      tone: state.calls[r.patient.id] == CallMark.told
                          ? AppTone.success
                          : AppTone.warning,
                    ),
                  if ((r.patient.phone ?? '').isNotEmpty &&
                      state.calls[r.patient.id] != CallMark.told)
                    AppButton(
                      key: ValueKey<String>('day_call_${r.patient.id}'),
                      label: DoctorsStrings.dayCall.tr(),
                      icon: AppIcons.phone,
                      variant: AppButtonVariant.secondary,
                      onPressed: () => unawaited(_call(context, r)),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// "Coming late": how many minutes, the bookings that move later and the ones that no longer fit.
class _Late extends StatefulWidget {
  const _Late({required this.state, required this.names, required this.onClose});

  final DoctorTodayState state;
  final _Names names;
  final VoidCallback onClose;

  @override
  State<_Late> createState() => _LateState();
}

class _LateState extends State<_Late> {
  static const List<int> _presets = <int>[15, 30, 45, 60];

  /// The "Other" segment.
  static const int _other = -1;

  final TextEditingController _minutes = TextEditingController();
  late bool _custom;

  @override
  void initState() {
    super.initState();
    _custom = !_presets.contains(widget.state.lateMin);
    if (_custom) {
      _minutes.text = '${widget.state.lateMin}';
    }
  }

  @override
  void dispose() {
    _minutes.dispose();
    super.dispose();
  }

  bool get _valid {
    if (!_custom) {
      return true;
    }
    final int? v = int.tryParse(_minutes.text.trim());
    return v != null && v >= 1 && v <= 600;
  }

  @override
  Widget build(BuildContext context) {
    final DoctorTodayCubit cubit = context.read<DoctorTodayCubit>();
    final DoctorTodayState s = widget.state;
    final AppColors c = context.colors;
    final DateTime today = cubit.now.date;
    final LatePlan plan = cubit.latePlan;
    final List<(AffectedPatient, PatientDecision?)> noFit = cubit.latePlanNoFit(plan);
    final int moving =
        plan.shifts.length +
        noFit.where(((AffectedPatient, PatientDecision?) r) => r.$2 != null).length;
    final List<_Choice> choices = _bookingChoicesOf(context, s, today);
    final int? starts = cubit.shiftStartMin;
    return AppSideSheet(
      key: const ValueKey<String>('doctor_late_sheet'),
      title: DoctorsStrings.dayActLate.tr(),
      closeTooltip: CommonStrings.close.tr(),
      onCloseRequested: widget.onClose,
      footer: Row(
        spacing: AppSizes.s8,
        children: <Widget>[
          AppButton(
            label: CommonStrings.back.tr(),
            variant: AppButtonVariant.secondary,
            size: AppButtonSize.lg,
            onPressed: s.busy ? null : cubit.back,
          ),
          Expanded(
            child: AppButton(
              key: const ValueKey<String>('day_late_apply'),
              label: moving == 0
                  ? CommonStrings.save.tr()
                  : DoctorsStrings.dayLateApply.tr(args: <String>['$moving']),
              size: AppButtonSize.lg,
              expand: true,
              onPressed: s.busy || !_valid
                  ? null
                  : () => unawaited(
                      cubit.applyLate(
                        DoctorsStrings.dayLateWritten.tr(args: <String>['${s.lateMin}']),
                      ),
                    ),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          AppSegmented<int>(
            key: const ValueKey<String>('day_late_minutes'),
            label: DoctorsStrings.dayLateHow.tr(),
            segments: <AppSegment<int>>[
              for (final int m in _presets)
                AppSegment<int>(
                  value: m,
                  label: DoctorsStrings.dayLateMin.tr(args: <String>['$m']),
                ),
              AppSegment<int>(value: _other, label: DoctorsStrings.dayLateOther.tr()),
            ],
            value: _custom ? _other : s.lateMin,
            onChanged: (int m) {
              setState(() => _custom = m == _other);
              if (m != _other) {
                cubit.setLate(m);
              }
            },
          ),
          if (_custom)
            AppTextField(
              key: const ValueKey<String>('day_late_custom'),
              controller: _minutes,
              kind: AppTextFieldKind.number,
              label: DoctorsStrings.dayLateMinutes.tr(),
              autofocus: true,
              onChanged: (String t) {
                setState(() {});
                final int? v = int.tryParse(t.trim());
                if (v != null && v >= 1 && v <= 600) {
                  cubit.setLate(v);
                }
              },
            ),
          if (starts != null)
            Text(
              DoctorsStrings.dayLateStarts.tr(
                args: <String>[clockText((starts + s.lateMin) % (24 * 60))],
              ),
              style: context.type.body.copyWith(color: c.textSecondary),
            ),
          if (plan.shifts.isEmpty && plan.noFit.isEmpty)
            Text(
              DoctorsStrings.dayLateNone.tr(),
              key: const ValueKey<String>('day_late_none'),
              style: context.type.body.copyWith(color: c.textSecondary),
            ),
          if (plan.shifts.isNotEmpty) ...<Widget>[
            Text(
              DoctorsStrings.dayLateMoves.tr(args: <String>['${plan.shifts.length}']),
              style: context.type.subtitle,
            ),
            for (final LateShift x in plan.shifts)
              Container(
                key: ValueKey<String>('day_late_row_${x.patient.id}'),
                padding: const EdgeInsets.all(AppSizes.s12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppSizes.r8),
                  border: Border.all(color: c.border),
                ),
                child: Row(
                  spacing: AppSizes.s8,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        x.patient.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                      ),
                    ),
                    Text(
                      DoctorsStrings.dayLateFromTo.tr(
                        args: <String>[clockText(x.fromMin), clockText(x.toMin % (24 * 60))],
                      ),
                      style: context.type.bodyStrong,
                    ),
                  ],
                ),
              ),
          ],
          if (noFit.isNotEmpty) ...<Widget>[
            Text(
              DoctorsStrings.dayLateNoFit.tr(args: <String>['${noFit.length}']),
              style: context.type.subtitle,
            ),
            Text(
              DoctorsStrings.dayLateNoFitHint.tr(),
              style: context.type.caption.copyWith(color: c.textSecondary),
            ),
            AppSelect<_Choice>(
              key: const ValueKey<String>('day_late_all'),
              label: DoctorsStrings.dayForAll.tr(),
              items: <_Choice>[
                ...choices.where((_Choice x) => x.decision?.kind != DecisionKind.sameDoctorLater),
                if (s.places.isNotEmpty)
                  _Choice(
                    DoctorsStrings.dayDecLater.tr(),
                    const PatientDecision(kind: DecisionKind.sameDoctorLater),
                  ),
              ],
              labelOf: (_Choice x) => x.label,
              value: _Choice('', s.all),
              placeholder: DoctorsStrings.dayDoctorPick.tr(),
              onChanged: (_Choice x) => cubit.setAll(x.decision!),
            ),
            for (final (AffectedPatient p, PatientDecision? d) in noFit)
              _PatientRow(
                patient: p,
                planned: _planText(context, d, widget.names),
                undecided: d == null,
                choices: <_Choice>[_Choice(DoctorsStrings.dayRowSame.tr(), null), ...choices],
                value: _Choice('', s.overrides[p.id]),
                onChanged: (PatientDecision? x) => cubit.setOverride(p.id, x),
              ),
          ],
        ],
      ),
    );
  }
}

/// The money of a moved or sent-home patient who paid on arrival: give it back, keep it as credit,
/// or settle the new doctor's price difference.
class _MoneyBox extends StatelessWidget {
  const _MoneyBox({required this.patientId, required this.money});

  final String patientId;
  final MoneyCase money;

  @override
  Widget build(BuildContext context) {
    final DoctorTodayCubit cubit = context.read<DoctorTodayCubit>();
    final AppColors c = context.colors;
    final String currency = money.paid.currency;
    final String paid = _moneyText(money.paid.paidMinor, currency);
    if (money.done) {
      return AppStatusChip(
        key: ValueKey<String>('day_money_done_$patientId'),
        label: DoctorsStrings.dayMoneyDone.tr(),
        tone: AppTone.success,
      );
    }
    final int diff = money.differenceMinor;
    final String diffText = _moneyText(diff.abs(), currency);
    final bool needsManager = cubit.moneyNeedsManager;
    void go(MoneyChoice m) =>
        unawaited(needsManager ? _askManager(context, cubit, m, paid) : cubit.settle(patientId, m));
    return Container(
      key: ValueKey<String>('day_money_$patientId'),
      padding: const EdgeInsets.all(AppSizes.s12),
      decoration: BoxDecoration(
        color: c.surfaceSunken,
        borderRadius: BorderRadius.circular(AppSizes.r8),
        border: Border.all(color: c.warning),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Text(
            DoctorsStrings.dayMoneyPaid.tr(args: <String>[paid]),
            style: context.type.bodyStrong.copyWith(color: c.textPrimary),
          ),
          Text(
            money.newPriceMinor == null
                ? DoctorsStrings.dayMoneyAsk.tr()
                : DoctorsStrings.dayMoneyDiff.tr(
                    args: <String>[_moneyText(money.newPriceMinor!, currency), diffText],
                  ),
            style: context.type.body.copyWith(color: c.textPrimary),
          ),
          if (money.waiting != null)
            AppStatusChip(
              key: ValueKey<String>('day_money_waiting_$patientId'),
              label: DoctorsStrings.dayMoneyWaitingAnywhere.tr(),
              tone: AppTone.warning,
            )
          else if (needsManager)
            Text(
              DoctorsStrings.dayMoneyNeedsManager.tr(),
              key: ValueKey<String>('day_money_manager_$patientId'),
              style: context.type.caption.copyWith(color: c.textSecondary),
            ),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              if (money.newPriceMinor == null)
                AppButton(
                  key: ValueKey<String>('day_money_refund_$patientId'),
                  label: DoctorsStrings.dayMoneyRefund.tr(),
                  size: AppButtonSize.lg,
                  onPressed: money.busy ? null : () => go(MoneyChoice.refund),
                ),
              if (money.newPriceMinor != null && diff > 0)
                AppButton(
                  key: ValueKey<String>('day_money_collect_$patientId'),
                  label: DoctorsStrings.dayMoneyCollect.tr(args: <String>[diffText]),
                  size: AppButtonSize.lg,
                  onPressed: money.busy ? null : () => go(MoneyChoice.collectDifference),
                ),
              if (money.newPriceMinor != null && diff < 0)
                AppButton(
                  key: ValueKey<String>('day_money_give_back_$patientId'),
                  label: DoctorsStrings.dayMoneyGiveBack.tr(args: <String>[diffText]),
                  size: AppButtonSize.lg,
                  onPressed: money.busy ? null : () => go(MoneyChoice.refundDifference),
                ),
              AppButton(
                key: ValueKey<String>('day_money_credit_$patientId'),
                label: DoctorsStrings.dayMoneyCredit.tr(),
                variant: AppButtonVariant.secondary,
                size: AppButtonSize.lg,
                onPressed: money.busy ? null : () => go(MoneyChoice.keepCredit),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Without the right to give money back or cancel a bill: ask a manager (a request, or the
  /// manager's PIN here). Approved now, it runs; sent, it runs by itself once approved.
  Future<void> _askManager(
    BuildContext context,
    DoctorTodayCubit cubit,
    MoneyChoice choice,
    String paid,
  ) async {
    final ApprovalAsker? asker = cubit.actions.approvals;
    final List<ApprovalItem> items = cubit.moneyAsks(patientId, choice);
    if (asker == null || items.isEmpty) {
      await cubit.settle(patientId, choice);
      return;
    }
    final AskAllResult r = await asker.askAll(
      context,
      items: items,
      branchId: money.branchId,
      summary: DoctorsStrings.dayMoneyManagerSummary.tr(args: <String>[paid]),
      reason: cubit.writtenReason,
    );
    switch (r.outcome) {
      case AskOutcome.approved:
        await cubit.settle(patientId, choice, approvals: r.ids);
      case AskOutcome.sent:
        await cubit.waitForManager(patientId, choice);
      case AskOutcome.dropped:
        break;
    }
  }
}
