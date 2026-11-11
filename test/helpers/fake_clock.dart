import 'package:synapse/core/utils/clock_service.dart';

class FakeClockService implements ClockService {
  FakeClockService(this.current);

  DateTime current;

  @override
  DateTime now() => current;
}
