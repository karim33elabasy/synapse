/// What Ctrl+Z / Undo did to the last desk action (review E item 11).
enum UndoKind {
  /// The whole action was reversed.
  done,

  /// This member has no action on this PC to undo (or it was already undone).
  nothing,

  /// The last action is older than [QueueSteps.actionUndoWindow]: use the patient's own correction.
  tooOld,

  /// A patient of the action was changed since (here or on another PC): nothing was changed.
  changed,
}

class UndoOutcome {
  const UndoOutcome(this.kind, {this.action = '', this.tickets = const <String>[]});

  final UndoKind kind;

  /// The step that started the action (`queue_moves.action` of its first row), e.g. `done`, `called`.
  final String action;

  /// The ticket numbers it touched (K-1, K-2), for "Undid: Next · K-1, K-2".
  final List<String> tickets;

  bool get ok => kind == UndoKind.done;
}
