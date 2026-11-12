import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/sync/data/sync_controller.dart';

void main() {
  group('shouldConnect', () {
    bool should(bool registered, int members, bool configured) => SyncController.shouldConnect(
      registered: registered,
      signedInMembers: members,
      configured: configured,
    );

    test('connects when registered, someone is signed in and the build knows the service', () {
      expect(should(true, 1, true), isTrue);
      expect(should(true, 3, true), isTrue);
    });

    test('stays connected while locked: only the number of signed-in people matters', () {
      expect(should(true, 2, true), isTrue);
    });

    test('does not connect on an unregistered PC', () => expect(should(false, 1, true), isFalse));

    test(
      'disconnects when the last member signs out',
      () => expect(should(true, 0, true), isFalse),
    );

    test(
      'never connects in a build without the sync URL',
      () => expect(should(true, 1, false), isFalse),
    );
  });
}
