import 'dart:async';

/// Locks the app after the clinic's idle time (FR-011). Any pointer or key event calls
/// [poke]; when nothing happens for [minutes] the timer fires [onIdle] once.
class ActivityMonitor {
  // ignore: prefer_initializing_formals
  ActivityMonitor({required this.onIdle, int minutes = defaultMinutes}) : _minutes = minutes;

  static const int defaultMinutes = 15;

  final void Function() onIdle;

  int _minutes;
  bool _running = false;
  Timer? _timer;

  int get minutes => _minutes;

  bool get isRunning => _running;

  /// The idle time changed (the Owner edited it and this PC synced): applies from now.
  void setMinutes(int minutes) {
    _minutes = minutes < 1 ? 1 : (minutes > 30 ? 30 : minutes);
    if (_running) {
      _restart();
    }
  }

  /// Start counting (somebody is unlocked).
  void start() {
    _running = true;
    _restart();
  }

  /// Stop counting (the screen is locked or nobody is signed in).
  void stop() {
    _running = false;
    _timer?.cancel();
    _timer = null;
  }

  /// Something happened: the idle time starts again.
  void poke() {
    if (_running) {
      _restart();
    }
  }

  void _restart() {
    _timer?.cancel();
    _timer = Timer(Duration(minutes: _minutes), () {
      _timer = null;
      if (_running) {
        _running = false;
        onIdle();
      }
    });
  }

  void dispose() => stop();
}
