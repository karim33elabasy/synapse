import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_time_field.dart';
import 'package:synapse/features/doctor_day/presentation/manager/doctor_today_cubit.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';

class StopBookingsView extends StatefulWidget {
  const StopBookingsView({required this.state, required this.onClose, super.key});

  final DoctorTodayState state;
  final VoidCallback onClose;

  @override
  State<StopBookingsView> createState() => _StopBookingsViewState();
}

class _StopBookingsViewState extends State<StopBookingsView> {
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
