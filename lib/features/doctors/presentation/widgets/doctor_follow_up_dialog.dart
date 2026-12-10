import 'dart:async';

import 'package:dartz/dartz.dart' show Either, Unit;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/booking/presentation/widgets/follow_up_fields.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/params/doctor_params.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/doctors/presentation/doctor_actions.dart';

/// The doctor's own follow-up rule: like the specialty (the default), or its own (doctor → specialty →
/// clinic, the first one set wins).
Future<void> showDoctorFollowUpDialog(
  BuildContext context, {
  required DoctorEntity doctor,
  required DoctorActions actions,
  String? inheritHint,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (_) =>
        _DoctorFollowUpDialog(doctor: doctor, actions: actions, inheritHint: inheritHint),
  );
}

/// One plain line for the profile: what the doctor's rule is ([inForce]: the rule in force when the doctor
/// follows the specialty or the clinic, so the line says the real rule, not only «زي التخصص»).
String doctorFollowUpSummary(DoctorEntity doctor, {FollowUpPolicy? inForce}) {
  final FollowUpPolicy? p = FollowUpPolicy.fromMap(doctor.followUp) ?? inForce;
  if (p == null) {
    return BookingStrings.fuInheritSpecialty.tr();
  }
  final String mode = switch (p.mode) {
    FollowUpMode.auto => BookingStrings.fuAuto,
    FollowUpMode.doctorDecides => BookingStrings.fuDoctor,
    FollowUpMode.none => BookingStrings.fuNone,
  }.tr();
  if (p.mode == FollowUpMode.none) {
    return mode;
  }
  final String fee = switch (p.fee) {
    FollowUpFee.free => BookingStrings.fuFeeFree,
    FollowUpFee.paid => BookingStrings.fuFeePaid,
    FollowUpFee.full => BookingStrings.fuFeeFull,
  }.tr();
  return '$mode · ${BookingStrings.fuSummaryDays.counted(p.days)} · $fee';
}

class _DoctorFollowUpDialog extends StatefulWidget {
  const _DoctorFollowUpDialog({required this.doctor, required this.actions, this.inheritHint});

  final DoctorEntity doctor;
  final DoctorActions actions;

  /// What «زي التخصص» means right now (the specialty's or the clinic's rule, with its numbers).
  final String? inheritHint;

  @override
  State<_DoctorFollowUpDialog> createState() => _DoctorFollowUpDialogState();
}

class _DoctorFollowUpDialogState extends State<_DoctorFollowUpDialog> {
  late FollowUpPolicy? _policy = FollowUpPolicy.fromMap(widget.doctor.followUp);
  bool _valid = true;
  bool _busy = false;

  Future<void> _save() async {
    final SetDoctorFollowUpUsecase? save = widget.actions.setFollowUpUsecase;
    if (save == null) {
      return;
    }
    if (!_valid) {
      AppToast.show(context, message: BookingStrings.settingsInvalid.tr(), tone: AppTone.danger);
      return;
    }
    setState(() => _busy = true);
    final Either<Failure, Unit> r = await save(
      params: SetDoctorFollowUpParams(
        id: widget.doctor.id,
        policy: _policy?.toMap(),
        member: widget.actions.member,
      ),
    );
    if (!mounted) {
      return;
    }
    r.fold(
      (Failure f) {
        setState(() => _busy = false);
        AppToast.show(context, message: f.messageKey.tr(), tone: AppTone.danger);
      },
      (_) {
        AppToast.show(context, message: BookingStrings.settingsSaved.tr(), tone: AppTone.success);
        Navigator.of(context).pop();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: BookingStrings.fuDoctorTitle.tr(args: <String>[widget.doctor.displayName]),
      body: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: FollowUpFields(
            initial: _policy,
            inheritLabel: BookingStrings.fuInheritSpecialty.tr(),
            inheritHint: widget.inheritHint ?? BookingStrings.fuInheritSpecialtyHint.tr(),
            enabled: !_busy,
            onChanged: (FollowUpPolicy? p, {required bool valid}) {
              _policy = p;
              _valid = valid;
            },
          ),
        ),
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.back.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('doctor_follow_up_save'),
          label: BookingStrings.settingsSave.tr(),
          isLoading: _busy,
          onPressed: _busy ? null : () => unawaited(_save()),
        ),
      ],
    );
  }
}
