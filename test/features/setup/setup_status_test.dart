import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';

void main() {
  test('a new clinic has everything to do; prices and hours need all items done', () {
    const SetupStatus fresh = SetupStatus(
      regionSaved: false,
      services: 0,
      unpriced: 0,
      doctors: 0,
      doctorsWithoutHours: 0,
      staff: 1,
      bookings: 0,
      dismissed: false,
    );
    expect(fresh.doneCount, 0);
    const SetupStatus half = SetupStatus(
      regionSaved: true,
      services: 10,
      unpriced: 2,
      doctors: 3,
      doctorsWithoutHours: 1,
      staff: 2,
      bookings: 0,
      dismissed: false,
    );
    expect(half.isDone(SetupStep.services), isTrue);
    expect(half.isDone(SetupStep.prices), isFalse);
    expect(half.isDone(SetupStep.hours), isFalse);
    expect(half.isDone(SetupStep.staff), isTrue);
    expect(half.complete, isFalse);
  });
}
