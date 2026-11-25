// Hairline © Lucas Marques, MIT. The shared clock of the figures (the original's single
// requestAnimationFrame loop), as one Flutter ticker.

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/widgets/hairline/hairline_stage.dart';

/// Owns the one [Ticker] that drives every awake figure below a [HairlineClockScope]: it runs
/// only while some figure moves and stops by itself when all are at rest.
class HairlineClockHost {
  HairlineClockHost(TickerProvider vsync, {this.timeSource}) {
    _ticker = vsync.createTicker(_onTick);
    loop = HairlineLoop(timeMs: _time, onFrameWanted: _wanted);
  }

  late final Ticker _ticker;
  late final HairlineLoop loop;

  /// The time in milliseconds; real time when null.
  final double Function()? timeSource;
  final Stopwatch _watch = Stopwatch()..start();

  double _time() => timeSource?.call() ?? _watch.elapsedMicroseconds / 1000;

  void _wanted() {
    if (HairlineClockScope.debugFreeze || _ticker.isActive) {
      return;
    }
    _ticker.start();
  }

  void _onTick(Duration _) {
    if (!loop.frame()) {
      _ticker.stop();
    }
  }

  void dispose() => _ticker.dispose();
}

/// Provides one shared clock to the figures below it. Mount it once above the app (it costs
/// nothing at rest); a figure without a scope runs a clock of its own, so single widgets in tests
/// and tools still work.
class HairlineClockScope extends StatefulWidget {
  const HairlineClockScope({required this.child, this.timeSource, super.key});

  final Widget child;

  /// The time in milliseconds; real time when null (tests pass a fake).
  final double Function()? timeSource;

  /// Tests set this so that figures stay at their rest pose and never ask for a frame
  /// (goldens are deterministic; `pumpAndSettle` does not wait for a playing figure).
  static bool debugFreeze = false;

  static HairlineClockHost? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_ClockInherited>()?.host;

  @override
  State<HairlineClockScope> createState() => _HairlineClockScopeState();
}

class _HairlineClockScopeState extends State<HairlineClockScope>
    with SingleTickerProviderStateMixin {
  late final HairlineClockHost _host = HairlineClockHost(this, timeSource: widget.timeSource);

  @override
  void dispose() {
    _host.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _ClockInherited(host: _host, child: widget.child);
}

class _ClockInherited extends InheritedWidget {
  const _ClockInherited({required this.host, required super.child});

  final HairlineClockHost host;

  @override
  bool updateShouldNotify(_ClockInherited oldWidget) => oldWidget.host != host;
}
