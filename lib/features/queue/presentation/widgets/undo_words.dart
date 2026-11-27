import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/features/queue/domain/entities/undo_outcome.dart';

/// The words of an undone action for its toast: "Out · K-1, K-2" (review E item 11).
String undoWhat(UndoOutcome o) {
  final String step = switch (o.action) {
    'done' => DeskStrings.deskUndoStepDone,
    'called' => DeskStrings.deskUndoStepCalled,
    'went_in' => DeskStrings.deskUndoStepWentIn,
    'left' => DeskStrings.deskUndoStepLeft,
    'not_here' => DeskStrings.deskUndoStepNotHere,
    _ => DeskStrings.deskUndoStepCalled,
  }.tr();
  return '$step · ${o.tickets.where((String t) => t.isNotEmpty).join('، ')}';
}
