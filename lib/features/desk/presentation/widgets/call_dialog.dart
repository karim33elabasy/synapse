import 'dart:async';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/strings/task_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/desk/presentation/widgets/desk_block.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/covered_for_label.dart';
import 'package:url_launcher/url_launcher.dart';

/// What the receptionist chose after the phone call.
enum CallOutcome { coming, changeTime, cancel, noAnswer, openFile }

/// The phone call, without leaving the Desk: the number very large (a tap copies it), the booking,
/// and one big button per outcome. Returns null when it was closed with no outcome.
Future<CallOutcome?> showCallDialog(
  BuildContext context, {
  required AppointmentEntity appointment,
  bool tomorrow = false,
  bool canChangeTime = true,
  bool canCancel = true,
  String? dayLabel,
  String? reason,
  bool afterVisit = false,
  TextEditingController? note,
  String? comingLabel,
  String? headline,
  String? was,
}) {
  return showDialog<CallOutcome>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (BuildContext dialog) => CallDialog(
      appointment: appointment,
      tomorrow: tomorrow,
      canChangeTime: canChangeTime,
      canCancel: canCancel,
      dayLabel: dayLabel,
      reason: reason,
      afterVisit: afterVisit,
      note: note,
      comingLabel: comingLabel,
      headline: headline,
      was: was,
      onOutcome: (CallOutcome o) => Navigator.of(dialog).pop(o),
    ),
  );
}

class CallDialog extends StatefulWidget {
  const CallDialog({
    required this.appointment,
    required this.onOutcome,
    this.tomorrow = false,
    this.canChangeTime = true,
    this.canCancel = true,
    this.dayLabel,
    this.reason,
    this.afterVisit = false,
    this.note,
    this.comingLabel,
    this.headline,
    this.was,
    super.key,
  });

  final AppointmentEntity appointment;
  final ValueChanged<CallOutcome> onOutcome;
  final bool tomorrow;
  final bool canChangeTime;
  final bool canCancel;

  /// The booking's day when it is neither today nor tomorrow (reminder calls).
  final String? dayLabel;

  /// Why reception phones (a reminder call's reason), shown above the outcomes.
  final String? reason;

  /// A call after the visit: "Answered" instead of "Coming", no change or cancel.
  final bool afterVisit;

  /// When given, a short note is asked with the outcome (reminder calls keep it).
  final TextEditingController? note;

  /// The first outcome's words instead of "Coming" (a call about a change: "Told").
  final String? comingLabel;

  /// The line under the phone instead of the booking's day, time and doctor (a call about a
  /// change: the patient and where they are now).
  final String? headline;

  /// The booking as it was, smaller, under [headline] ("Was: Dr X · 5:00 pm").
  final String? was;

  @override
  State<CallDialog> createState() => _CallDialogState();
}

class _CallDialogState extends State<CallDialog> {
  bool _copied = false;

  /// A phone or a tablet can place the call itself; a PC cannot.
  bool get _canDial =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> _copy(String phone) async {
    await Clipboard.setData(ClipboardData(text: phone));
    if (mounted) {
      setState(() => _copied = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppointmentEntity a = widget.appointment;
    final String phone = a.patientPhone ?? '';
    final String when = <String>[
      widget.dayLabel ??
          (widget.tomorrow ? DeskStrings.deskCallTomorrow : DeskStrings.deskCallToday).tr(),
      if (a.startsMin != null)
        deskClock(a.startsMin!)
      else if (a.bookingNo != null)
        '#${a.bookingNo}',
      ?appointmentDoctorText(a),
    ].join(' · ');
    return AppDialog(
      key: const ValueKey<String>('call_dialog'),
      title: DeskStrings.deskCallTitle.tr(args: <String>[a.patientName ?? '']),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          if (phone.isEmpty)
            Text(
              DeskStrings.deskCallNoPhone.tr(),
              key: const ValueKey<String>('call_no_phone'),
              style: context.type.subtitle.copyWith(color: c.warning),
            )
          else ...<Widget>[
            AppPressable(
              key: const ValueKey<String>('call_phone'),
              semanticLabel: phone,
              onPressed: () => unawaited(_copy(phone)),
              builder: (BuildContext context, PressState s) => Container(
                padding: const EdgeInsets.all(AppSizes.s16),
                decoration: BoxDecoration(
                  color: s.hovered || s.pressed ? c.primarySoft : c.surfaceSunken,
                  borderRadius: BorderRadius.circular(AppSizes.r12),
                ),
                child: Row(
                  spacing: AppSizes.s12,
                  children: <Widget>[
                    Icon(AppIcons.phone, size: AppSizes.s32, color: c.primary),
                    Expanded(
                      // A phone number always reads left to right, also in Arabic.
                      child: Directionality(
                        textDirection: ui.TextDirection.ltr,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            phone,
                            style: context.type
                                .numeric(context.type.display)
                                .copyWith(color: c.textPrimary),
                          ),
                        ),
                      ),
                    ),
                    Icon(
                      _copied ? AppIcons.check : AppIcons.copy,
                      size: AppSizes.iconTouch,
                      color: _copied ? c.success : c.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
            Text(
              (_copied ? DeskStrings.deskCallCopied : DeskStrings.deskCallCopy).tr(),
              key: const ValueKey<String>('call_copy_hint'),
              style: context.type.caption.copyWith(color: _copied ? c.success : c.textSecondary),
            ),
            if (_canDial)
              AppButton(
                key: const ValueKey<String>('call_dial'),
                label: DeskStrings.deskCallDial.tr(),
                icon: AppIcons.phone,
                size: AppButtonSize.lg,
                variant: AppButtonVariant.soft,
                onPressed: () => unawaited(launchUrl(Uri(scheme: 'tel', path: phone))),
              ),
          ],
          Text(
            widget.headline ?? when,
            key: const ValueKey<String>('call_when'),
            style: context.type.subtitle.copyWith(color: c.textPrimary),
          ),
          if (widget.was != null)
            Text(
              widget.was!,
              key: const ValueKey<String>('call_was'),
              style: context.type.caption.copyWith(color: c.textSecondary),
            ),
          if (widget.reason != null)
            Text(
              widget.reason!,
              key: const ValueKey<String>('call_reason'),
              style: context.type.body.copyWith(color: c.textSecondary),
            ),
          if (widget.note != null)
            AppTextField(
              key: const ValueKey<String>('call_note'),
              controller: widget.note,
              label: TaskStrings.callNote.tr(),
              help: DeskStrings.callNoteHelp.tr(),
              maxLength: 500,
            ),
          const SizedBox(height: AppSizes.s4),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              AppButton(
                key: const ValueKey<String>('call_coming'),
                label:
                    widget.comingLabel ??
                    (widget.afterVisit ? TaskStrings.callAnswered : DeskStrings.deskCallComing)
                        .tr(),
                size: AppButtonSize.lg,
                autofocus: true,
                onPressed: () => widget.onOutcome(CallOutcome.coming),
              ),
              AppButton(
                key: const ValueKey<String>('call_no_answer'),
                label: DeskStrings.deskCallNoAnswer.tr(),
                size: AppButtonSize.lg,
                variant: AppButtonVariant.secondary,
                onPressed: () => widget.onOutcome(CallOutcome.noAnswer),
              ),
              if (widget.canChangeTime && !widget.afterVisit && a.startsMin != null)
                AppButton(
                  key: const ValueKey<String>('call_change'),
                  label: DeskStrings.deskCallChange.tr(),
                  size: AppButtonSize.lg,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => widget.onOutcome(CallOutcome.changeTime),
                ),
              if (widget.canCancel && !widget.afterVisit)
                AppButton(
                  key: const ValueKey<String>('call_cancel'),
                  label: DeskStrings.deskCallCancel.tr(),
                  size: AppButtonSize.lg,
                  variant: AppButtonVariant.danger,
                  onPressed: () => widget.onOutcome(CallOutcome.cancel),
                ),
            ],
          ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          key: const ValueKey<String>('call_open_file'),
          label: DeskStrings.deskCallOpenFile.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => widget.onOutcome(CallOutcome.openFile),
        ),
      ],
    );
  }
}
