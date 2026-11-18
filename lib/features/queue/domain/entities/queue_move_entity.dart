import 'package:equatable/equatable.dart';

enum QueueMoveAction {
  move('move'),
  urgent('urgent'),
  notUrgent('not_urgent'),
  calledLater('called_later'),
  undoArrival('undo_arrival'),

  // The day's steps, each kept with what the ticket was before it (`snapshot`), so the last one
  // can be undone at any time today.
  called('called'),
  wentIn('went_in'),
  done('done'),
  notHere('not_here'),
  left('left'),
  doctorChanged('doctor_changed'),

  /// A correction: the step named by `undoes` was reverted (or, with no `undoes`, the stage the
  /// ticket was found in).
  stepUndone('step_undone');

  const QueueMoveAction(this.value);
  final String value;

  /// Routine steps: kept for "Undo last step", not listed in "Changes today".
  static const Set<QueueMoveAction> routine = <QueueMoveAction>{called, wentIn, done};

  static QueueMoveAction fromValue(Object? v) =>
      QueueMoveAction.values.firstWhere((QueueMoveAction a) => a.value == v, orElse: () => move);
}

/// One recorded change to the queue, kept for the owner (specs/004 data-model §5).
class QueueMoveEntity extends Equatable {
  const QueueMoveEntity({
    required this.id,
    required this.ticketId,
    required this.action,
    required this.movedBy,
    required this.at,
    this.reasonCode,
    this.reasonText,
    this.ticketNo,
    this.patientName,
    this.movedByName,
    this.snapshot,
    this.undoes,
  });

  final String id;
  final String ticketId;
  final QueueMoveAction action;
  final String? reasonCode;
  final String? reasonText;
  final String movedBy;
  final DateTime at;
  final String? ticketNo;
  final String? patientName;
  final String? movedByName;

  /// For a step: `{"from": {the ticket's columns before}, "to": "<status after>"}`; null for the
  /// rows written before steps were kept.
  final Map<String, Object?>? snapshot;

  /// For [QueueMoveAction.stepUndone]: the step row it reverted.
  final String? undoes;

  @override
  List<Object?> get props => <Object?>[
    id,
    ticketId,
    action,
    reasonCode,
    reasonText,
    movedBy,
    at,
    snapshot,
    undoes,
  ];
}
