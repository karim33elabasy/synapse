/// The only source of "now", so tests can control time.
abstract class ClockService {
  DateTime now();
}

class SystemClockService implements ClockService {
  const SystemClockService();

  @override
  DateTime now() => DateTime.now().toUtc();
}
