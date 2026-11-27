import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/rules/queue_flow.dart';
import 'package:synapse/features/queue/domain/rules/step_history.dart';

/// The step in reception's words ("called", "marked arrived"…).
String stepWord(StepKind k) => switch (k) {
  StepKind.arrived => DeskStrings.deskStepArrived,
  StepKind.called => DeskStrings.deskStepCalled,
  StepKind.wentIn => DeskStrings.deskStepWentIn,
  StepKind.done => DeskStrings.deskStepDone,
  StepKind.notHere => DeskStrings.deskStepNotHere,
  StepKind.left => DeskStrings.deskStepLeft,
  StepKind.calledLater => DeskStrings.deskStepCalledLater,
  StepKind.doctorChanged => DeskStrings.deskStepDoctorChanged,
}.tr();

/// Where the patient goes back to ("booked, not arrived yet", "waiting, in the same place"…).
String backWord(LastStep s) => switch (s.backTo) {
  TicketStatus.undone => DeskStrings.deskBackBooked,
  TicketStatus.waiting => DeskStrings.deskBackWaiting,
  TicketStatus.called => DeskStrings.deskBackCalled,
  TicketStatus.inRoom => DeskStrings.deskBackInRoom,
  TicketStatus.done => DeskStrings.deskBackDone,
  TicketStatus.left => DeskStrings.deskBackLeft,
}.tr();

/// "Undo last step" on [t], any time today: says what the last step was and where the patient goes
/// back to, and on "Undo" runs [undo]. [load] reads the last step now; a null result (nothing to
/// undo, or it changed) shows "already changed". [undo] returns false on a failure the caller
/// shows itself.
Future<void> confirmUndoStep(
  BuildContext context, {
  required TicketEntity t,
  required Future<LastStep?> Function() load,
  required Future<bool> Function(LastStep step) undo,
}) async {
  final LastStep? step = await load();
  if (!context.mounted) {
    return;
  }
  if (step == null) {
    // Nothing to undo: "Undo last step" never goes past the arrival (review E); a wrong arrival is
    // taken back with "Undo arrival" and a reason.
    AppToast.show(
      context,
      message: DeskStrings.deskUndoStepNone.tr(args: <String>[ticketLabel(t)]),
      tone: AppTone.info,
    );
    return;
  }
  final String name = ticketLabel(t);
  final bool ok = await showAppConfirm(
    context,
    title: DeskStrings.deskUndoLastTitle.tr(args: <String>[name]),
    body: DeskStrings.deskUndoLastBody.tr(args: <String>[stepWord(step.kind), backWord(step)]),
    confirmLabel: DeskStrings.deskUndoLastConfirm.tr(),
    cancelLabel: CommonStrings.cancel.tr(),
  );
  if (!ok || !context.mounted) {
    return;
  }
  if (await undo(step) && context.mounted) {
    AppToast.show(
      context,
      message: DeskStrings.deskUndoLastDone.tr(args: <String>[name, backWord(step)]),
      tone: AppTone.success,
    );
  }
}
