import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_reason_dialog.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';

/// Confirm / Decline of a website request that holds a place (specs/024 FR-034a), the same two answers as the
/// Desk's request line. Decline asks for a reason (3+ letters). [onAnswer] does the work and says how it went.
class RequestAnswerButtons extends StatelessWidget {
  const RequestAnswerButtons({required this.appointment, required this.onAnswer, super.key});

  final AppointmentEntity appointment;
  final Future<void> Function({required bool confirm, String? reason}) onAnswer;

  Future<void> _decline(BuildContext context) async {
    final String? reason = await showAppReasonDialog(
      context,
      title: DeskStrings.deskWebRequestDeclineTitle.tr(),
      body: appointment.patientName,
      presets: const <String>[],
      confirmLabel: DeskStrings.deskWebRequestDecline.tr(),
      cancelLabel: CommonStrings.cancel.tr(),
      typedLabel: DeskStrings.deskWebRequestReason.tr(),
    );
    if (reason == null || reason.trim().length < 3) {
      return;
    }
    await onAnswer(confirm: false, reason: reason.trim());
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSizes.s8,
      runSpacing: AppSizes.s8,
      children: <Widget>[
        AppButton(
          key: ValueKey<String>('request_confirm_${appointment.id}'),
          label: DeskStrings.deskWebRequestConfirm.tr(),
          onPressed: () => onAnswer(confirm: true),
        ),
        AppButton(
          key: ValueKey<String>('request_decline_${appointment.id}'),
          label: DeskStrings.deskWebRequestDecline.tr(),
          variant: AppButtonVariant.secondary,
          onPressed: () => _decline(context),
        ),
      ],
    );
  }
}
