import 'dart:async';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/desk/presentation/widgets/desk_block.dart';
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
}) {
  return showDialog<CallOutcome>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (BuildContext dialog) => CallDialog(
      appointment: appointment,
      tomorrow: tomorrow,
      canChangeTime: canChangeTime,
      canCancel: canCancel,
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
    super.key,
  });

  final AppointmentEntity appointment;
  final ValueChanged<CallOutcome> onOutcome;
  final bool tomorrow;
  final bool canChangeTime;
  final bool canCancel;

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
      (widget.tomorrow ? DeskStrings.deskCallTomorrow : DeskStrings.deskCallToday).tr(),
      if (a.startsMin != null)
        deskClock(a.startsMin!)
      else if (a.bookingNo != null)
        '#${a.bookingNo}',
      ?a.doctorName,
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
          Text(when, style: context.type.subtitle.copyWith(color: c.textPrimary)),
          const SizedBox(height: AppSizes.s4),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              AppButton(
                key: const ValueKey<String>('call_coming'),
                label: DeskStrings.deskCallComing.tr(),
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
              if (widget.canChangeTime && a.startsMin != null)
                AppButton(
                  key: const ValueKey<String>('call_change'),
                  label: DeskStrings.deskCallChange.tr(),
                  size: AppButtonSize.lg,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => widget.onOutcome(CallOutcome.changeTime),
                ),
              if (widget.canCancel)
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
