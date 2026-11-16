/// What the clock remembers between runs (the four `licence.*` device keys).
class ClockSnapshot {
  const ClockSnapshot({this.serverSeenAt, this.offsetMs = 0, this.latestSeenAt, this.runMs = 0});

  /// Server time at the last successful contact.
  final DateTime? serverSeenAt;

  /// Server time minus PC time at that contact, in milliseconds.
  final int offsetMs;

  /// The highest trusted time ever observed.
  final DateTime? latestSeenAt;

  /// Running time accumulated since the last contact.
  final int runMs;
}

/// Where the clock keeps its values (implemented over `device_settings`).
abstract interface class LicenceClockStore {
  Future<ClockSnapshot> load();
  Future<void> save(ClockSnapshot snapshot);
}

/// A clock the PC cannot cheat (research R6): never goes backwards, and counts days offline from
/// both the wall clock and the running time, whichever is larger.
class TrustedClock {
  TrustedClock({required this._pcNow, required this._store, Duration Function()? runElapsed})
    : _runElapsed = runElapsed ?? _stopwatch();

  /// A tolerance below which a lower PC time is not reported as a wrong clock.
  static const Duration wrongClockTolerance = Duration(minutes: 10);

  final DateTime Function() _pcNow;
  final LicenceClockStore _store;
  final Duration Function() _runElapsed;

  DateTime? _serverSeenAt;

  /// Server time at the last successful contact (null until the first one).
  DateTime? get serverSeenAt => _serverSeenAt;
  int _offsetMs = 0;
  DateTime? _latestSeenAt;
  int _runBaseMs = 0;
  int _runMarkMs = 0;
  bool _loaded = false;

  static Duration Function() _stopwatch() {
    final Stopwatch sw = Stopwatch()..start();
    return () => sw.elapsed;
  }

  Future<void> load() async {
    final ClockSnapshot s = await _store.load();
    _serverSeenAt = s.serverSeenAt?.toUtc();
    _offsetMs = s.offsetMs;
    _latestSeenAt = s.latestSeenAt?.toUtc();
    _runBaseMs = s.runMs;
    _runMarkMs = _runElapsed().inMilliseconds;
    _loaded = true;
  }

  DateTime get _pcPlusOffset => _pcNow().toUtc().add(Duration(milliseconds: _offsetMs));

  /// The trusted time: the PC time plus the offset, never below the highest time seen.
  DateTime now() {
    final DateTime candidate = _pcPlusOffset;
    final DateTime? latest = _latestSeenAt;
    if (latest == null || candidate.isAfter(latest)) {
      _latestSeenAt = candidate;
      return candidate;
    }
    return latest;
  }

  int get runMs => _runBaseMs + (_runElapsed().inMilliseconds - _runMarkMs).clamp(0, 1 << 62);

  /// The PC clock was set back by more than ten minutes since the highest time seen.
  bool get clockLooksWrong {
    final DateTime? latest = _latestSeenAt;
    if (latest == null) {
      return false;
    }
    return _pcPlusOffset.isBefore(latest.subtract(wrongClockTolerance));
  }

  /// Whole clinic days since the last contact: the larger of the calendar-day gap and the running
  /// time. 0 when the PC has never been in contact (no basis to count from).
  int offlineDays(DateTime today, {required DateTime Function(DateTime) clinicDay}) {
    final DateTime? seen = _serverSeenAt;
    if (seen == null) {
      return 0;
    }
    final int wall = today.difference(clinicDay(seen)).inDays;
    final int run = Duration(milliseconds: runMs).inDays;
    final int days = wall > run ? wall : run;
    return days < 0 ? 0 : days;
  }

  /// Saves `latest_seen_at` and the running counter. Called every minute and on close.
  Future<void> persist() async {
    if (!_loaded) {
      return;
    }
    now();
    await _store.save(_snapshot());
  }

  /// A successful contact: the server time wins, the offset is recomputed, the counter resets.
  Future<void> recordContact(DateTime serverNow) async {
    final DateTime server = serverNow.toUtc();
    _serverSeenAt = server;
    _offsetMs = server.difference(_pcNow().toUtc()).inMilliseconds;
    final DateTime? latest = _latestSeenAt;
    _latestSeenAt = latest == null || server.isAfter(latest) ? server : latest;
    _runBaseMs = 0;
    _runMarkMs = _runElapsed().inMilliseconds;
    _loaded = true;
    await _store.save(_snapshot());
  }

  ClockSnapshot _snapshot() => ClockSnapshot(
    serverSeenAt: _serverSeenAt,
    offsetMs: _offsetMs,
    latestSeenAt: _latestSeenAt,
    runMs: runMs,
  );
}
