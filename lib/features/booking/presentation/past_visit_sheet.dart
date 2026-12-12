import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/failure/failure_text.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_date_field.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_time_field.dart';
import 'package:synapse/features/booking/domain/params/booking_params.dart';
import 'package:synapse/features/booking/presentation/manager/past_visit_cubit.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';

/// «تسجيل زيارة فاتت»: returns the appointment made (and its doctor) for Record visit, or null.
Future<({String appointmentId, String doctorId, String branchId})?> showPastVisitSheet(
  BuildContext context, {
  required PatientSummaryEntity patient,
  required PastVisitCubit Function() createCubit,
}) {
  return showAppSideSheet<({String appointmentId, String doctorId, String branchId})>(
    context,
    builder: (BuildContext sheet) => BlocProvider<PastVisitCubit>(
      create: (_) => createCubit(),
      child: _PastVisitBody(patient: patient),
    ),
  );
}

class _PastVisitBody extends StatefulWidget {
  const _PastVisitBody({required this.patient});

  final PatientSummaryEntity patient;

  @override
  State<_PastVisitBody> createState() => _PastVisitBodyState();
}

class _PastVisitBodyState extends State<_PastVisitBody> {
  final TextEditingController _day = TextEditingController();
  final TextEditingController _reason = TextEditingController();

  @override
  void dispose() {
    _day.dispose();
    _reason.dispose();
    super.dispose();
  }

  void _save(PastVisitCubit cubit) {
    final PastVisitState s = cubit.state;
    final String lang = context.locale.languageCode;
    final String day = s.date == null ? '' : AppFormat.weekdayDate(s.date!, lang);
    unawaited(
      cubit.save(
        contactId: widget.patient.id,
        patientName: widget.patient.fullName,
        ownerTitle: BookingStrings.pastOwnerTitle.tr(args: <String>[widget.patient.fullName, day]),
        ownerNote: BookingStrings.pastOwnerNote.tr(
          args: <String>[
            cubit.member?.displayName ?? '',
            s.doctor?.displayName ?? '',
            s.reason.trim(),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PastVisitCubit, PastVisitState>(
      listenWhen: (PastVisitState a, PastVisitState b) => a.savedId != b.savedId,
      listener: (BuildContext context, PastVisitState s) {
        final PastVisitCubit cubit = context.read<PastVisitCubit>();
        Navigator.of(
          context,
        ).pop((appointmentId: s.savedId!, doctorId: s.doctor!.id, branchId: cubit.branchId));
      },
      builder: (BuildContext context, PastVisitState s) {
        final PastVisitCubit cubit = context.read<PastVisitCubit>();
        final DateTime today = cubit.today;
        return AppSideSheet(
          title: BookingStrings.pastTitle.tr(),
          closeTooltip: CommonStrings.back.tr(),
          onCloseRequested: () => Navigator.of(context).pop(),
          footer: Row(
            children: <Widget>[
              const Spacer(),
              AppButton(
                key: const ValueKey<String>('past_visit_save'),
                label: BookingStrings.pastSave.tr(),
                isLoading: s.busy,
                disabledReason: s.ready ? null : BookingStrings.pastReasonNeeded.tr(),
                onPressed: s.ready && !s.busy ? () => _save(cubit) : null,
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s16,
            children: <Widget>[
              Text(
                BookingStrings.pastIntro.tr(),
                style: context.type.body.copyWith(color: context.colors.textSecondary),
              ),
              if (s.failure != null)
                AppStatusChip(
                  label: s.failure!.text(context.locale.languageCode),
                  tone: AppTone.danger,
                ),
              Text(widget.patient.fullName, style: context.type.subtitle),
              AppSelect<DoctorEntity>(
                key: const ValueKey<String>('past_visit_doctor'),
                items: s.doctors,
                labelOf: (DoctorEntity d) => d.displayName,
                value: s.doctor,
                placeholder: BookingStrings.pastDoctor.tr(),
                label: BookingStrings.pastDoctor.tr(),
                onChanged: cubit.chooseDoctor,
              ),
              AppDateField(
                key: const ValueKey<String>('past_visit_day'),
                controller: _day,
                label: BookingStrings.pastDay.tr(),
                firstDate: DateTime.utc(
                  today.year,
                  today.month,
                  today.day - PastVisitRules.maxDaysBack,
                ),
                lastDate: DateTime.utc(today.year, today.month, today.day - 1),
                onDateParsed: cubit.chooseDate,
              ),
              AppTimeField(
                key: const ValueKey<String>('past_visit_time'),
                label: BookingStrings.pastTime.tr(),
                value: s.startsMin,
                onChanged: cubit.chooseTime,
              ),
              Wrap(
                spacing: AppSizes.s8,
                runSpacing: AppSizes.s8,
                children: <Widget>[
                  for (final String r in <String>[
                    BookingStrings.pastReasonDown,
                    BookingStrings.pastReasonPower,
                    BookingStrings.pastReasonForgot,
                  ])
                    AppChip(
                      key: ValueKey<String>('past_visit_reason_$r'),
                      label: r.tr(),
                      selected: s.reason == r.tr(),
                      onPressed: () {
                        _reason.text = r.tr();
                        cubit.setReason(r.tr());
                      },
                    ),
                ],
              ),
              AppTextField(
                key: const ValueKey<String>('past_visit_reason'),
                controller: _reason,
                label: BookingStrings.pastReason.tr(),
                help: BookingStrings.pastReasonHelp.tr(),
                maxLength: 200,
                onChanged: cubit.setReason,
              ),
            ],
          ),
        );
      },
    );
  }
}
