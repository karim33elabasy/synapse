import 'package:synapse/core/licence/domain/trusted_clock.dart';
import 'package:synapse/core/utils/clock_service.dart';

/// The app's single clock (review D item 23): every record is stamped with the trusted time (the PC time
/// corrected by the server's offset, never below the highest time already seen), not the raw Windows
/// clock. Until the trusted clock is attached at start-up it reads the PC time.
class TrustedClockService implements ClockService {
  TrustedClockService({this._pc = const SystemClockService()});

  final ClockService _pc;
  TrustedClock? _trusted;

  /// The trusted clock, once loaded (start-up attaches it right after reading its saved values).
  TrustedClock? get trusted => _trusted;

  // ignore: use_setters_to_change_properties
  void attach(TrustedClock clock) => _trusted = clock;

  /// The PC's own time, uncorrected: what the trusted clock is built on, and evidence when it is wrong.
  DateTime pcNow() => _pc.now();

  @override
  DateTime now() => _trusted?.now() ?? _pc.now();

  /// The PC clock's state; fine until the trusted clock is attached.
  ClockCheck get check => _trusted?.check ?? ClockCheck.fine;
}
