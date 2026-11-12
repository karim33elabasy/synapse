import 'package:equatable/equatable.dart';

enum QueueMoveAction {
  move('move'),
  urgent('urgent'),
  notUrgent('not_urgent'),
  calledLater('called_later'),
  undoArrival('undo_arrival');

  const QueueMoveAction(this.value);
  final String value;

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

  @override
  List<Object?> get props => <Object?>[id, ticketId, action, reasonCode, reasonText, movedBy, at];
}
