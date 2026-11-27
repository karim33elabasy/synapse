import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/licence/domain/trusted_clock.dart';

class _Store implements LicenceClockStore {
  ClockSnapshot snap = const ClockSnapshot();
  @override
  Future<ClockSnapshot> load() async => snap;
  @override
  Future<void> save(ClockSnapshot snapshot) async => snap = snapshot;
}

DateTime _day(DateTime t) => DateTime.utc(t.year, t.month, t.day);

void main() {
  late DateTime pc;
  late Duration run;
  late _Store store;
  late TrustedClock clock;

  Future<void> boot() async {
    clock = TrustedClock(pcNow: () => pc, store: store, runElapsed: () => run);
    await clock.load();
  }

  setUp(() async {
    pc = DateTime.utc(2026, 11, 1, 10);
    run = Duration.zero;
    store = _Store();
    await boot();
  });

  test('never goes backwards when the PC clock is set back', () async {
    await clock.recordContact(pc);
    pc = DateTime.utc(2026, 11, 2);
    final DateTime a = clock.now();
    pc = DateTime.utc(2026, 11, 1);
    expect(clock.now(), a);
    expect(clock.clockLooksWrong, isTrue);
  });

  test('a PC booting in 2010 (dead CMOS battery) does not move time back', () async {
    await clock.recordContact(pc);
    await clock.persist();
    pc = DateTime.utc(2010);
    await boot();
    expect(clock.now().year, 2026);
    expect(clock.clockLooksWrong, isTrue);
  });

  test('a small step back is not reported', () async {
    await clock.recordContact(pc);
    clock.now();
    pc = pc.subtract(const Duration(minutes: 5));
    expect(clock.clockLooksWrong, isFalse);
  });

  test('forward jump is kept until the next contact, then the server wins', () async {
    await clock.recordContact(pc);
    pc = DateTime.utc(2030);
    expect(clock.now().year, 2030);
    await clock.recordContact(DateTime.utc(2026, 11, 3));
    pc = DateTime.utc(2026, 11, 3, 0, 1);
    // Review D item 23: the server's word resets a highest time that only a wrong clock reached, so the
    // records stamped after the contact carry the real time instead of 2030.
    expect(clock.now(), DateTime.utc(2026, 11, 3));
    expect(clock.offlineDays(DateTime.utc(2026, 11, 3), clinicDay: _day), 0);
  });

  group('the PC clock check (review D item 23)', () {
    test('never compared with the server: fine', () {
      expect(clock.check, ClockCheck.fine);
    });

    test('within five minutes of the server: fine', () async {
      await clock.recordContact(pc.add(const Duration(minutes: 4)));
      expect(clock.check, ClockCheck.fine);
    });

    test('ahead of the server by more than five minutes', () async {
      await clock.recordContact(pc.subtract(const Duration(minutes: 12)));
      expect(clock.check, const ClockCheck(ClockStatus.ahead, 12));
      expect(clock.check.isWrong, isTrue);
    });

    test('behind the server; fixed and checked again: fine', () async {
      await clock.recordContact(pc.add(const Duration(hours: 2)));
      expect(clock.check, const ClockCheck(ClockStatus.behind, 120));
      pc = pc.add(const Duration(hours: 2));
      await clock.recordContact(pc);
      expect(clock.check, ClockCheck.fine);
    });

    test('set back while running, offline: seen at once', () async {
      await clock.recordContact(pc);
      run = const Duration(minutes: 1);
      pc = pc.add(const Duration(minutes: 1)).subtract(const Duration(hours: 3));
      expect(clock.check.status, ClockStatus.setBack);
      expect(clock.check.minutes, 180);
      // The stamps do not follow it back.
      expect(clock.now().isBefore(DateTime.utc(2026, 11, 1, 10)), isFalse);
    });

    test('a sleep (PC time ran ahead of the running time) is not a wrong clock', () async {
      await clock.recordContact(pc);
      pc = pc.add(const Duration(hours: 8));
      run = const Duration(minutes: 1);
      expect(clock.check, ClockCheck.fine);
    });

    test('set back before a restart: below the highest time seen', () async {
      await clock.recordContact(pc);
      pc = pc.add(const Duration(hours: 1));
      await clock.persist();
      pc = DateTime.utc(2026, 10, 1);
      await boot();
      expect(clock.check.status, ClockStatus.setBack);
    });
  });

  test('offset after contact corrects a wrong time zone', () async {
    pc = DateTime.utc(2026, 11, 1, 7);
    await clock.recordContact(DateTime.utc(2026, 11, 1, 10));
    pc = DateTime.utc(2026, 11, 1, 8);
    expect(clock.now(), DateTime.utc(2026, 11, 1, 11));
  });

  test('restart keeps latest_seen_at and the counter', () async {
    await clock.recordContact(pc);
    run = const Duration(hours: 5);
    pc = DateTime.utc(2026, 11, 1, 15);
    await clock.persist();
    await boot();
    expect(store.snap.latestSeenAt, DateTime.utc(2026, 11, 1, 15));
    expect(clock.runMs, const Duration(hours: 5).inMilliseconds);
  });

  test('offline days use the larger of calendar gap and running time', () async {
    await clock.recordContact(pc);
    expect(clock.offlineDays(DateTime.utc(2026, 11, 16), clinicDay: _day), 15);
    run = const Duration(days: 20);
    expect(clock.offlineDays(DateTime.utc(2026, 11, 2), clinicDay: _day), 20);
  });

  test('no contact yet means 0 offline days', () {
    expect(clock.offlineDays(DateTime.utc(2027), clinicDay: _day), 0);
  });

  test('contact resets the running counter', () async {
    run = const Duration(days: 3);
    await clock.recordContact(pc);
    expect(clock.runMs, 0);
  });
}
