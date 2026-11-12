import 'package:flutter/widgets.dart';
import 'package:synapse/core/auth/manager/draft_registry.dart';

/// Makes the [DraftRegistry] reachable from forms and menus. Absent in tests of single screens,
/// so every reader uses [maybeOf].
class DraftScope extends InheritedWidget {
  const DraftScope({required this.registry, required super.child, super.key});

  final DraftRegistry registry;

  static DraftRegistry? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<DraftScope>()?.registry;

  @override
  bool updateShouldNotify(DraftScope oldWidget) => registry != oldWidget.registry;
}
