/// What the clock remembers between runs (the four `licence.*` device keys).
class ClockSnapshot {
  const ClockSnapshot({
    this.serverSeenAt,
    this.offsetMs = 0,
    this.latestSeenAt,
    this.runMs = 0,
    this.totalRunMs = 0,
  });

  /// Server time at the last successful contact.
  final DateTime? serverSeenAt;

  /// Server time minus PC time at that contact, in milliseconds.
  final int offsetMs;

  /// The highest trusted time ever observed.
  final DateTime? latestSeenAt;

  /// Running time accumulated since the last contact.
  final int runMs;

  /// Running time ever, never reset (review D item 9).
  final int totalRunMs;
}

/// What the clock knows about the PC's own date and time (review D item 23).
enum ClockStatus {
  /// Within [TrustedClock.skewLimit] of the server, or never compared yet.
  ok,

  /// The PC clock is ahead of the server by more than the limit.
  ahead,

  /// The PC clock is behind the server by more than the limit.
  behind,

  /// The PC clock was set back (while the app ran, or below the highest time already seen).
  setBack,
}

/// The PC clock's state and how far off it is, in whole minutes (at least 1 when not [ClockStatus.ok]).
class ClockCheck {
  const ClockCheck(this.status, [this.minutes = 0]);

  static const ClockCheck fine = ClockCheck(ClockStatus.ok);

  final ClockStatus status;
  final int minutes;

  bool get isWrong => status != ClockStatus.ok;

  @override
  bool operator ==(Object other) =>
      other is ClockCheck && other.status == status && other.minutes == minutes;

  @override
  int get hashCode => Object.hash(status, minutes);

  @override
  String toString() => 'ClockCheck($status, $minutes)';
}

/// Where the clock keeps its values (implemented over `device_settings`).
abstract interface class LicenceClockStore {
  Future<ClockSnapshot> load();
  Future<void> save(ClockSnapshot snapshot);
}

/// A clock the PC cannot cheat (research R6): never goes backwards, and counts days offline from
/// both the wall clock and the running time, whichever is larger. Since review D item 23 it is the app's
/// only clock: `TrustedClockService` stamps every record with [now], and [check] says when the PC's own
/// date and time are wrong (the app then pauses money, the cash day, approvals and check-in).
class TrustedClock {
  TrustedClock({required this._pcNow, required this._store, Duration Function()? runElapsed})
    : _runElapsed = runElapsed ?? _stopwatch();

  /// A tolerance below which a lower PC time is not reported as a wrong clock.
  static const Duration wrongClockTolerance = Duration(minutes: 10);

  /// How far the PC clock may be from the server's before sensitive actions pause (review D item 23).
  static const Duration skewLimit = Duration(minutes: 5);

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
  int _totalBaseMs = 0;
  int _totalMarkMs = 0;
  bool _loaded = false;

  // The PC time and the running time at the last anchor (load or contact): a PC clock moved while the
  // app runs shows as a difference between the two.
  int _wallMarkMs = 0;
  int _monoMarkMs = 0;
  bool _offsetMeasured = false;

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
    _totalBaseMs = s.totalRunMs;
    _totalMarkMs = _runMarkMs;
    _offsetMeasured = s.serverSeenAt != null;
    _mark();
    _loaded = true;
  }

  void _mark() {
    _wallMarkMs = _pcNow().toUtc().millisecondsSinceEpoch;
    _monoMarkMs = _runElapsed().inMilliseconds;
  }

  /// Whether the PC's date and time can be trusted for money, the cash day, approvals and check-in.
  ///
  /// * Online the server tells: the offset at the last contact (server minus PC) beyond [skewLimit] is
  ///   [ClockStatus.ahead] or [ClockStatus.behind]; it clears at the next contact after the clock is fixed.
  /// * Offline only a clock set back is detectable: the PC time ran slower than the running time (a sleep
  ///   makes it run faster, so forward moves are judged online), or it is below the highest time seen.
  ClockCheck get check {
    final int limit = skewLimit.inMilliseconds;
    // Moved while running: PC time elapsed minus running time elapsed since the anchor.
    final int drift =
        (_pcNow().toUtc().millisecondsSinceEpoch - _wallMarkMs) -
        (_runElapsed().inMilliseconds - _monoMarkMs);
    final DateTime? latest = _latestSeenAt;
    final int belowLatest = latest == null ? 0 : latest.difference(_pcPlusOffset).inMilliseconds;
    final int back = drift < 0 ? -drift : 0;
    if (back > limit || belowLatest > limit) {
      return ClockCheck(ClockStatus.setBack, _minutes(back > belowLatest ? back : belowLatest));
    }
    if (!_offsetMeasured) {
      return ClockCheck.fine;
    }
    // Server minus PC now: the measured offset, plus what the PC lost since (never what it gained).
    final int skew = _offsetMs + back;
    if (skew > limit) {
      return ClockCheck(ClockStatus.behind, _minutes(skew));
    }
    if (skew < -limit) {
      return ClockCheck(ClockStatus.ahead, _minutes(-skew));
    }
    return ClockCheck.fine;
  }

  static int _minutes(int ms) {
    final int m = (ms / 60000).round();
    return m < 1 ? 1 : m;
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

  /// The app's running time ever, in milliseconds: only grows, across restarts (saved every minute), and no
  /// clock change moves it (review D item 9: PIN waits and locks are counted in it).
  int get totalRunMs =>
      _totalBaseMs + (_runElapsed().inMilliseconds - _totalMarkMs).clamp(0, 1 << 62);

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
    _offsetMeasured = true;
    final DateTime? latest = _latestSeenAt;
    // A PC that was ahead raised the highest time seen above the real time; the server's word resets it,
    // so stamps follow the real time again instead of freezing until it catches up.
    _latestSeenAt =
        latest == null || server.isAfter(latest) || _offsetMs.abs() > skewLimit.inMilliseconds
        ? server
        : latest;
    _runBaseMs = 0;
    _runMarkMs = _runElapsed().inMilliseconds;
    _mark();
    _loaded = true;
    await _store.save(_snapshot());
  }

  ClockSnapshot _snapshot() => ClockSnapshot(
    serverSeenAt: _serverSeenAt,
    offsetMs: _offsetMs,
    latestSeenAt: _latestSeenAt,
    runMs: runMs,
    totalRunMs: totalRunMs,
  );
}
