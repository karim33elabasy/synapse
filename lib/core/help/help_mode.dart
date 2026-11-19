import 'package:flutter/widgets.dart';
import 'package:get_it/get_it.dart';

/// "Help is on" for the signed-in member (specs/013 R7). While it is on, the shared widgets show
/// their `help` text as an always-visible line instead of only behind the info icon.
///
/// Set by the Help switch (`HelpCubit`); read through [HelpModeBuilder].
class HelpMode extends ValueNotifier<bool> {
  HelpMode([super.value = false]);

  /// The app's HelpMode, or null when none is registered (widget tests): Help counts as off.
  static HelpMode? get maybe {
    final GetIt getIt = GetIt.instance;
    return getIt.isRegistered<HelpMode>() ? getIt<HelpMode>() : null;
  }
}

/// Rebuilds [builder] when Help turns on or off. Help is off when no [HelpMode] is registered.
class HelpModeBuilder extends StatelessWidget {
  const HelpModeBuilder({required this.builder, super.key});

  final Widget Function(BuildContext context, bool helpOn) builder;

  @override
  Widget build(BuildContext context) {
    final HelpMode? mode = HelpMode.maybe;
    if (mode == null) {
      return builder(context, false);
    }
    return ValueListenableBuilder<bool>(
      valueListenable: mode,
      builder: (BuildContext context, bool on, _) => builder(context, on),
    );
  }
}
