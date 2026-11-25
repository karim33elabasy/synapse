// Hairline © Lucas Marques, MIT. Ported from @lucasmarkes/hairline 0.5.1 (src/core/stage.ts,
// src/intensity.ts): the frame loop all figures share, the self-playing tour, and the contract
// between a figure and the widget that shows it. Pure Dart, no Flutter widgets: the parity
// test drives it with a virtual clock.

import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:synapse/core/widgets/hairline/hairline_geometry.dart';
import 'package:synapse/core/widgets/hairline/hairline_motion.dart';
import 'package:synapse/core/widgets/hairline/hairline_scene.dart';

/// A figure's per-frame work: advance by [dt] seconds at time [now] (ms); true while it still moves.
typedef HairlineTick = bool Function(double dt, double now);

/// One figure (or tour) registered with the loop. A board sleeps once its tick says it is at
/// rest and wakes on the next pointer event; a board that is not visible is skipped.
class HairlineBoard {
  HairlineBoard._(this._loop, this.tick);

  final HairlineLoop _loop;
  final HairlineTick tick;
  bool vis = true;
  bool awake = true;
  bool _gone = false;

  void wake() {
    if (!_gone) {
      _loop._wake(this);
    }
  }

  void unregister() {
    if (_gone) return;
    _gone = true;
    _loop._boards.remove(this);
  }
}

/// The shared animation-frame loop: every awake, visible board is ticked once per frame with
/// the time since the last frame (at most 50 ms); the loop asks for another frame only while
/// some board is still moving.
class HairlineLoop {
  HairlineLoop({required this.timeMs, this.onFrameWanted});

  /// The current time in milliseconds.
  final double Function() timeMs;

  /// Called when a frame is needed and none is pending (the widget starts its ticker).
  void Function()? onFrameWanted;

  final List<HairlineBoard> _boards = <HairlineBoard>[];
  bool _pending = false;
  double _last = 0;

  bool get hasBoards => _boards.isNotEmpty;

  /// True while a frame is pending (something moves or just woke).
  bool get frameWanted => _pending;

  HairlineBoard register(HairlineTick tick) {
    final HairlineBoard b = HairlineBoard._(this, tick);
    _boards.add(b);
    _wake(b);
    tick(0, timeMs());
    return b;
  }

  void _wake(HairlineBoard b) {
    b.awake = true;
    if (!_pending) {
      _last = timeMs();
      _pending = true;
      onFrameWanted?.call();
    }
  }

  /// One animation frame at the current time. Returns true when another frame is wanted.
  bool frame() {
    final double now = timeMs();
    final double dt = math.min(0.05, math.max(0, (now - _last) / 1000));
    _last = now;
    bool any = false;
    for (final HairlineBoard b in List<HairlineBoard>.of(_boards)) {
      if (b.vis && b.awake) {
        b.awake = b.tick(dt, now);
        any = any || b.awake;
      }
    }
    _pending = any;
    return any;
  }
}

/// How a figure answers the pointer, once mounted. Coordinates are in the 400 × 320 view box.
abstract class HairlineEngine {
  void pointerMove(double x, double y);
  void pointerLeave();

  /// The figure's intensity parameter changed (already mapped by [HairlineFigureSpec.parameter]).
  void setValue(double v);

  void dispose();
}

/// What a figure needs from the widget that shows it.
class HairlineEnv {
  HairlineEnv({
    required this.scene,
    required this.loop,
    required this.isReduced,
    this.keepFades = false,
  });

  final HairlineScene scene;
  final HairlineLoop loop;

  /// Reads whether motion is reduced (springs snap, tours stand still); read on every use.
  final bool Function() isReduced;

  /// Keep the loop running while a colour transition is still under way (the widget does; the
  /// parity test does not, so its engine sees exactly the original's ticks).
  final bool keepFades;

  bool get reduced => isReduced();
  double get now => loop.timeMs();

  bool stepS(HairlineSpring s, double dt) => s.step(dt, reduced: reduced);
  double tval(HairlineTween t, double now) => t.value(now, reduced: reduced);
  void tset(HairlineTween t, double to, double now, double delay) =>
      t.set(to, now, delay, reduced: reduced);
  bool tdone(HairlineTween t, double now) => t.done(now, reduced: reduced);

  final List<HairlineBoard> _boards = <HairlineBoard>[];

  /// Registers a figure's tick; the scene is told to repaint after every tick.
  HairlineBoard register(HairlineTick tick) {
    final HairlineBoard b = loop.register((double dt, double now) {
      final bool moving = tick(dt, now);
      scene.changed();
      return keepFades ? (moving || scene.fading(now)) : moving;
    });
    _boards.add(b);
    return b;
  }

  /// Hides or shows the figure (a route that is not on top, a tab that is not selected): hidden
  /// boards are skipped by the loop; showing wakes them.
  void setVisible(bool visible) {
    for (final HairlineBoard b in _boards) {
      b.vis = visible;
      if (visible) b.wake();
    }
  }

  /// Wakes every board (the motion setting changed).
  void wakeAll() {
    for (final HairlineBoard b in _boards) {
      b.wake();
    }
  }

  /// Sets the caption (the original's `read.textContent`).
  void read(String text) => scene.caption = text;
}

/// A figure: its id, default and parameter table, the pointer-driven tour and how to mount it.
abstract class HairlineFigureSpec {
  const HairlineFigureSpec();

  String get id;

  /// The default intensity of this figure in the app.
  double get defaultIntensity => 0.5;

  /// `[low, mid, high]` of the intensity table.
  List<double> get table;

  /// The stops of the self-playing tour; `null` is a rest.
  List<Offset?> get tour => hairlineLap;

  /// Maps an intensity (0..1) to the figure's own parameter, as `parameter()` of the original.
  double parameter(double intensity) {
    final double i = intensity.isFinite ? clampD(intensity, 0, 1) : 0.5;
    final double lo = table[0];
    final double mid = table[1];
    final double hi = table[2];
    final double v = i <= 0.5 ? lo + i / 0.5 * (mid - lo) : mid + (i - 0.5) / 0.5 * (hi - mid);
    return (v * 1e3).roundToDouble() / 1e3;
  }

  /// Draws the figure into [env].scene and returns the engine that keeps it up to date.
  HairlineEngine mount(HairlineEnv env, double value);
}

/// The default tour: a lap round the middle of the figure.
const List<Offset?> hairlineLap = <Offset?>[
  Offset(128, 150),
  Offset(200, 118),
  Offset(272, 150),
  Offset(200, 206),
  null,
];

const double _travel = 900;
const double _dwell = 1200;
const double _rest = 1800;
const double _resume = 1200;
const double _stagger = 450;

/// Walks a figure through its answer on its own, in a loop, until the pointer or focus arrives;
/// it resumes after they leave. Under reduced motion it does not move at all.
class HairlineTour {
  HairlineTour(this._env, this._engine, this.stops) {
    _wait = _resume + _stagger * (_started++ % 4);
    _board = _env.register(_tick);
  }

  static int _started = 0;

  final HairlineEnv _env;
  final HairlineEngine _engine;
  final List<Offset?> stops;
  late final HairlineBoard _board;

  int _i = 0;
  late double _wait;
  double _t = -1;
  Offset? _at;
  Offset _origin = const Offset(200, 320);
  bool _hand = false;
  bool _keys = false;

  Offset _entry(Offset s) {
    final double dx = s.dx - 200;
    final double dy = s.dy - 160;
    if (dx == 0 && dy == 0) return const Offset(200, 320);
    final double k = math.min(
      dx != 0 ? (dx > 0 ? 200 : -200) / dx : double.infinity,
      dy != 0 ? (dy > 0 ? 160 : -160) / dy : double.infinity,
    );
    return Offset(200 + dx * k, 160 + dy * k);
  }

  void _leave() {
    _at = null;
    _t = -1;
    _engine.pointerLeave();
  }

  bool _tick(double dt, double now) {
    if (_hand || _keys || stops.isEmpty) return false;
    if (_env.reduced) {
      if (_at != null) _leave();
      return false;
    }
    if (_wait > 0) {
      _wait -= dt * 1e3;
      return true;
    }
    final Offset? stop = stops[_i];
    if (stop == null) {
      if (_at != null) _leave();
      _i = (_i + 1) % stops.length;
      _wait = _rest;
      return true;
    }
    if (_t < 0) {
      _origin = _at ?? _entry(stop);
      _t = 0;
    }
    _t = math.min(_travel, _t + dt * 1e3);
    final double k = easeLift(_t / _travel);
    final Offset at = Offset(
      _origin.dx + (stop.dx - _origin.dx) * k,
      _origin.dy + (stop.dy - _origin.dy) * k,
    );
    _at = at;
    _engine.pointerMove(at.dx, at.dy);
    if (_t < _travel) return true;
    _i = (_i + 1) % stops.length;
    _t = -1;
    _wait = _dwell;
    return true;
  }

  void _take() {
    _at = null;
    _t = -1;
  }

  void _give() {
    if (_hand || _keys) return;
    _i = 0;
    _t = -1;
    _wait = _resume;
    _board.wake();
  }

  /// The pointer arrived (or a finger touched): the tour lets go.
  void hold() {
    _hand = true;
    _take();
  }

  /// The pointer left: the tour resumes after a short while.
  void release() {
    if (!_hand) return;
    _hand = false;
    _give();
  }

  void focusIn() {
    _keys = true;
    _take();
  }

  void focusOut() {
    if (_keys) {
      _keys = false;
      _give();
    }
  }

  void stop() {
    _board.unregister();
    if (_at != null) _leave();
  }
}
