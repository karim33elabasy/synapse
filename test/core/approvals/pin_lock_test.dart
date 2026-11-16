import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/approvals/data/pin_lock.dart';

import '../../helpers/fake_clock.dart';
import '../../helpers/test_database.dart';

void main() {
  late TestDatabase t;
  late FakeClockService clock;
  late PinLock lock;

  setUp(() async {
    t = await TestDatabase.open();
    clock = FakeClockService(DateTime.utc(2026, 11, 16, 9));
    lock = PinLock(db: t.db, clock: clock);
  });
  tearDown(() => t.dispose());

  test('the fifth wrong PIN locks the approver for 15 minutes, then it opens', () async {
    expect(await lock.recordFailure('m1'), 4);
    expect(await lock.recordFailure('m1'), 3);
    expect(await lock.recordFailure('m1'), 2);
    expect(await lock.recordFailure('m1'), 1);
    expect(await lock.lockedUntil('m1'), isNull);
    expect(await lock.recordFailure('m1'), 0);
    expect(await lock.lockedUntil('m1'), DateTime.utc(2026, 11, 16, 9, 15));
    clock.current = DateTime.utc(2026, 11, 16, 9, 14);
    expect(await lock.lockedUntil('m1'), isNotNull);
    clock.current = DateTime.utc(2026, 11, 16, 9, 15);
    expect(await lock.lockedUntil('m1'), isNull);
    expect(await lock.recordFailure('m1'), 4);
  });

  test('a right PIN clears the count, and other approvers are not touched', () async {
    await lock.recordFailure('m1');
    await lock.recordFailure('m1');
    await lock.recordSuccess('m1');
    expect(await lock.recordFailure('m1'), 4);
    expect(await lock.recordFailure('m2'), 4);
  });
}
