import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/manager/activity_monitor.dart';

void main() {
  testWidgets('fires once after the idle time, and activity restarts the count', (
    WidgetTester tester,
  ) async {
    int idle = 0;
    final ActivityMonitor m = ActivityMonitor(onIdle: () => idle++, minutes: 5)..start();
    await tester.pump(const Duration(minutes: 4, seconds: 59));
    expect(idle, 0);
    m.poke();
    await tester.pump(const Duration(minutes: 4, seconds: 59));
    expect(idle, 0, reason: 'activity restarted the count');
    await tester.pump(const Duration(seconds: 2));
    expect(idle, 1);
    await tester.pump(const Duration(minutes: 30));
    expect(idle, 1, reason: 'fires once, then waits for the next start');
  });

  testWidgets('stopped monitors never fire; a new idle time applies at once', (
    WidgetTester tester,
  ) async {
    int idle = 0;
    final ActivityMonitor m = ActivityMonitor(onIdle: () => idle++, minutes: 5);
    m.poke();
    await tester.pump(const Duration(minutes: 10));
    expect(idle, 0);
    m.start();
    m.setMinutes(1);
    await tester.pump(const Duration(seconds: 61));
    expect(idle, 1);
    m.start();
    m.stop();
    await tester.pump(const Duration(minutes: 10));
    expect(idle, 1);
  });

  test('minutes are kept between 1 and 30', () {
    final ActivityMonitor m = ActivityMonitor(onIdle: () {});
    expect(m.minutes, 15);
    m.setMinutes(0);
    expect(m.minutes, 1);
    m.setMinutes(99);
    expect(m.minutes, 30);
  });
}
