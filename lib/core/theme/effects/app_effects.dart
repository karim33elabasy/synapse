import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/settings/domain/effects_setting.dart';
import 'package:synapse/core/settings/manager/effects_cubit.dart';
import 'package:synapse/core/theme/effects/effects_governor.dart';

/// The effects level and the motion switch in force below it. Read it only through
/// `AppEffects.of(context)`; never choose a look from a platform check (specs/020 FR-016).
class AppEffects extends InheritedWidget {
  const AppEffects({
    required this.level,
    required this.reduceMotion,
    required super.child,
    super.key,
  });

  final EffectsLevel level;

  /// True when the system asks for less motion or this PC switched "Reduce motion" on.
  final bool reduceMotion;

  /// Real background blur on floating layers: Full only, and never while motion is reduced.
  bool get blurAllowed => level == EffectsLevel.full && !reduceMotion;

  /// The ambient light pools on the canvas: Full and Light.
  bool get ambientAllowed => level != EffectsLevel.off;

  /// What an app without a scope gets (tests of single widgets): Full, motion on.
  static const AppEffects fallback = AppEffects(
    level: EffectsLevel.full,
    reduceMotion: false,
    child: SizedBox.shrink(),
  );

  static AppEffects? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppEffects>();

  static AppEffects of(BuildContext context) => maybeOf(context) ?? fallback;

  /// Reduced motion: the scope's value, or the system's own flag outside a scope.
  static bool reduceMotionOf(BuildContext context) {
    final AppEffects? scope = maybeOf(context);
    if (scope != null) {
      return scope.reduceMotion;
    }
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  @override
  bool updateShouldNotify(AppEffects oldWidget) =>
      oldWidget.level != level || oldWidget.reduceMotion != reduceMotion;
}

/// Resolves the effects level and the motion switch for the whole app: the hand choice of this
/// PC wins, otherwise the level Automatic found. While the setting is Automatic it also runs
/// the frame governor and tells [EffectsCubit] when this PC cannot keep up.
class EffectsScope extends StatefulWidget {
  const EffectsScope({required this.child, super.key});

  final Widget child;

  @override
  State<EffectsScope> createState() => _EffectsScopeState();
}

class _EffectsScopeState extends State<EffectsScope> {
  EffectsCubit? _cubit;
  final EffectsGovernor _governor = EffectsGovernor();

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _cubit = _find(context);
  }

  /// Null in tests and tools that mount the app without the cubit: the scope then runs at Full.
  static EffectsCubit? _find(BuildContext context) {
    try {
      return context.read<EffectsCubit>();
    } on Object {
      return null;
    }
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    super.dispose();
  }

  void _onTimings(List<FrameTiming> timings) {
    final EffectsCubit? cubit = _cubit;
    if (cubit == null || cubit.isClosed || cubit.state.setting != EffectsSetting.auto) {
      return;
    }
    _governor.syncLevel(cubit.state.autoLevel);
    final AppLifecycleState? life = WidgetsBinding.instance.lifecycleState;
    final bool focused = life == null || life == AppLifecycleState.resumed;
    final GovernorStep? step = _governor.onTimings(timings, focused: focused);
    if (step != null) {
      cubit.recordAuto(step.level, step.reason);
    }
  }

  @override
  Widget build(BuildContext context) {
    final EffectsCubit? cubit = _cubit;
    if (cubit == null) {
      return AppEffects(
        level: EffectsLevel.full,
        reduceMotion: MediaQuery.disableAnimationsOf(context),
        child: widget.child,
      );
    }
    return BlocBuilder<EffectsCubit, EffectsState>(
      bloc: cubit,
      builder: (BuildContext context, EffectsState state) {
        return AppEffects(
          level: state.level,
          reduceMotion: MediaQuery.disableAnimationsOf(context) || state.reduceMotion,
          child: widget.child,
        );
      },
    );
  }
}
