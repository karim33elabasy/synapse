import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/region/call_settings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/strings/queue_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_motion.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_gradient_badge.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/patients/domain/entities/patient_gender.dart';
import 'package:synapse/features/queue/domain/entities/patient_call.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';
import 'package:synapse/features/queue/domain/rules/call_sentence.dart';
import 'package:synapse/features/queue/domain/rules/queue_flow.dart';
import 'package:synapse/features/queue/presentation/manager/call_bar_cubit.dart';

CallBarCubit? _cubitOf(BuildContext context) {
  try {
    return BlocProvider.of<CallBarCubit>(context);
  } on Object {
    return null;
  }
}

/// Puts [ticket] on the call bar of this PC (no-op where the app provides no call bar, e.g. tests
/// of one screen).
void announceCall(BuildContext context, TicketEntity ticket, {String? undoToken}) {
  final CallBarCubit? c = _cubitOf(context);
  if (c != null) {
    unawaited(c.announce(ticket, undoToken: undoToken));
  }
}

/// The sentence to read aloud, in the language on screen: the owner's own sentence for that
/// language, else the app's.
String callSentenceFor(
  BuildContext context, {
  required CallSettings settings,
  required String name,
  required String doctor,
  required String ticket,
  PatientGender? gender,
  DateTime? birthDate,
  String? room,
  DateTime? today,
}) {
  final String template =
      settings.templateFor(context.locale.languageCode) ?? QueueStrings.callTemplate.tr();
  final bool child = CallSentence.isChild(birthDate, today ?? DateTime.now());
  final String title = child || gender == null
      ? ''
      : (gender == PatientGender.male ? QueueStrings.callTitleMale : QueueStrings.callTitleFemale)
            .tr();
  final String please = switch (gender) {
    PatientGender.male => QueueStrings.callPleaseMale,
    PatientGender.female => QueueStrings.callPleaseFemale,
    null => QueueStrings.callPleaseAny,
  }.tr();
  return CallSentence.fill(template, <String, String>{
    'title': title,
    'name': CallSentence.name(name, settings.nameStyle),
    'please': please,
    'doctor': doctor,
    'room': CallSentence.room(room, (String n) => QueueStrings.callRoom.tr(args: <String>[n])),
    'ticket': ticket,
  });
}

/// The call bar at the top of the Desk and the Queue: the patient just sent in, in big words for
/// reception to say aloud, newest on top (at most three). Shows nothing where no call bar is
/// provided.
///
/// [onNotHere] runs "Not here" for one call with the screen's own queue steps (a called patient
/// waits again; a patient just sent in goes back while the Undo time lasts). Null hides the button.
class CallBarHost extends StatelessWidget {
  const CallBarHost({this.onNotHere, super.key});

  final Future<void> Function(PatientCall call)? onNotHere;

  @override
  Widget build(BuildContext context) {
    final CallBarCubit? cubit = _cubitOf(context);
    if (cubit == null) {
      return const SizedBox.shrink();
    }
    return BlocBuilder<CallBarCubit, CallBarState>(
      bloc: cubit,
      builder: (BuildContext context, CallBarState s) {
        return AnimatedSize(
          duration: AppMotion.quick,
          curve: AppMotion.easeOut,
          alignment: AlignmentDirectional.topCenter,
          child: s.calls.isEmpty
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSizes.s8,
                    children: <Widget>[
                      for (int i = 0; i < s.calls.length; i++)
                        _CallCard(
                          key: ValueKey<String>('call_bar_${s.calls[i].id}'),
                          call: s.calls[i],
                          settings: s.settings,
                          big: i == 0,
                          cubit: cubit,
                          onNotHere: onNotHere,
                        ),
                    ],
                  ),
                ),
        );
      },
    );
  }
}

class _CallCard extends StatelessWidget {
  const _CallCard({
    required this.call,
    required this.settings,
    required this.big,
    required this.cubit,
    required this.onNotHere,
    super.key,
  });

  final PatientCall call;
  final CallSettings settings;
  final bool big;
  final CallBarCubit cubit;
  final Future<void> Function(PatientCall call)? onNotHere;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final CallInfo i = call.info;
    final String sentence = callSentenceFor(
      context,
      settings: settings,
      name: i.patientName,
      doctor: i.doctorName,
      ticket: i.ticketNo,
      gender: i.gender,
      birthDate: i.birthDate,
      room: i.room,
      today: call.calledAt,
    );
    final TextStyle sentenceStyle = (big ? context.type.display : context.type.title).copyWith(
      color: c.textPrimary,
    );
    final Widget buttons = Wrap(
      spacing: AppSizes.s8,
      runSpacing: AppSizes.s8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        if (call.count > 1)
          AppStatusChip(
            key: ValueKey<String>('call_count_${call.id}'),
            label: QueueStrings.callCount.tr(args: <String>['${call.count}']),
            tone: AppTone.info,
          ),
        AppButton(
          key: ValueKey<String>('call_again_${call.id}'),
          label: QueueStrings.callAgain.tr(),
          icon: AppIcons.megaphone,
          size: big ? AppButtonSize.lg : AppButtonSize.md,
          variant: AppButtonVariant.secondary,
          onPressed: () => cubit.again(call.id),
        ),
        if (onNotHere != null)
          AppButton(
            key: ValueKey<String>('call_not_here_${call.id}'),
            label: QueueStrings.callNotHere.tr(),
            icon: AppIcons.userX,
            size: big ? AppButtonSize.lg : AppButtonSize.md,
            variant: AppButtonVariant.ghost,
            onPressed: () async {
              await onNotHere!(call);
              cubit.dismiss(call.id);
            },
          ),
        AppIconButton(
          key: ValueKey<String>('call_pin_${call.id}'),
          icon: call.pinned ? AppIcons.pinOff : AppIcons.pin,
          tooltip: (call.pinned ? QueueStrings.callUnpin : QueueStrings.callPin).tr(),
          isActive: call.pinned,
          onPressed: () => cubit.togglePin(call.id),
        ),
        AppIconButton(
          key: ValueKey<String>('call_hide_${call.id}'),
          icon: AppIcons.close,
          tooltip: QueueStrings.callHide.tr(),
          onPressed: () => cubit.dismiss(call.id),
        ),
      ],
    );
    final Widget words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: AppSizes.s4,
      children: <Widget>[
        Row(
          spacing: AppSizes.s4,
          children: <Widget>[
            Icon(AppIcons.megaphone, size: AppSizes.iconDesktop, color: c.primary),
            Text(
              QueueStrings.callSayAloud.tr(),
              style: context.type.label.copyWith(color: c.primary),
            ),
          ],
        ),
        Text(sentence, key: ValueKey<String>('call_sentence_${call.id}'), style: sentenceStyle),
      ],
    );
    // "Call again" makes the card grow and settle once, so the eye goes back to it.
    return TweenAnimationBuilder<double>(
      key: ValueKey<String>('call_pulse_${call.id}_${call.count}'),
      tween: Tween<double>(begin: 0, end: 1),
      duration: AppMotion.gentle * 2,
      curve: AppMotion.emphasized,
      builder: (BuildContext context, double v, Widget? child) => Transform.scale(
        scale: 1 + 0.02 * (1 - v),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Color.lerp(c.primarySoft, c.surface, big ? 0 : 0.5),
            borderRadius: BorderRadius.circular(AppSizes.rLg),
            border: Border.all(
              color: Color.lerp(c.signal, c.primary, v) ?? c.primary,
              width: big ? 3 : 1,
            ),
          ),
          child: child,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(big ? AppSizes.s16 : AppSizes.s12),
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            // The ticket being called is the highlight of the bar: a gradient badge.
            final Widget number = KeyedSubtree(
              key: ValueKey<String>('call_ticket_${call.id}'),
              child: AppGradientBadge(text: i.ticketNo, large: big),
            );
            if (box.maxWidth < 760) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSizes.s8,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSizes.s16,
                    children: <Widget>[
                      number,
                      Expanded(child: words),
                    ],
                  ),
                  buttons,
                ],
              );
            }
            return Row(
              spacing: AppSizes.s16,
              children: <Widget>[
                number,
                Expanded(child: words),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: box.maxWidth * 0.45),
                  child: buttons,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// What "Not here ✗" does with [t]: the first time, back after the clinic's N at once; the second
/// time one question, "Put at the end of the line" or "Mark as left". Null when closed.
Future<NotHereChoice?> askNotHere(BuildContext context, TicketEntity t) async {
  if (!notHereNeedsChoice(t)) {
    return NotHereChoice.backAfterN;
  }
  return showDialog<NotHereChoice>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (BuildContext dialog) => AppDialog(
      title: DeskStrings.deskSecondMissTitle.tr(args: <String>[ticketLabel(t)]),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(dialog).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('not_here_left'),
          label: DeskStrings.deskSecondMissLeft.tr(),
          variant: AppButtonVariant.secondary,
          onPressed: () => Navigator.of(dialog).pop(NotHereChoice.left),
        ),
        AppButton(
          key: const ValueKey<String>('not_here_end'),
          label: DeskStrings.deskSecondMissEnd.tr(),
          autofocus: true,
          onPressed: () => Navigator.of(dialog).pop(NotHereChoice.end),
        ),
      ],
    ),
  );
}

/// The toast after "Not here ✗": where the patient went.
void showNotHereDone(
  BuildContext context,
  TicketEntity t,
  NotHereChoice choice,
  int afterN, {
  VoidCallback? onUndo,
}) {
  final String name = t.patientName ?? t.ticketNo;
  AppToast.show(
    context,
    message: switch (choice) {
      NotHereChoice.backAfterN => DeskStrings.deskNotHereBack.tr(args: <String>[name, '$afterN']),
      NotHereChoice.end => DeskStrings.deskNotHereEnd.tr(args: <String>[name]),
      NotHereChoice.left => DeskStrings.deskMarkedLeft.tr(),
    },
    tone: AppTone.info,
    actionLabel: onUndo == null ? null : DeskStrings.deskUndo.tr(),
    onAction: onUndo,
  );
}
