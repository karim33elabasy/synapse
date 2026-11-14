import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/sync/data/clinic_watch.dart';

import '../../helpers/in_memory_secure_store.dart';

void main() {
  group('ClinicWatch', () {
    test('a deleted clinic wipes the PC once, with the clinic name', () async {
      final List<String> wiped = <String>[];
      final ClinicWatch watch = ClinicWatch(
        clinicExists: (String _) async => false,
        wipe: (String name) async => wiped.add(name),
      );
      expect(await watch.check(orgId: 'org-1', orgName: 'Clinic C'), isTrue);
      expect(wiped, <String>['Clinic C']);
    });

    test('a clinic that still exists, or an unknown answer, never wipes', () async {
      int wipes = 0;
      for (final bool? answer in <bool?>[true, null]) {
        final ClinicWatch watch = ClinicWatch(
          clinicExists: (String _) async => answer,
          wipe: (String _) async => wipes++,
        );
        expect(await watch.check(orgId: 'org-1', orgName: 'C'), isFalse);
      }
      expect(wipes, 0);
    });

    test('checks do not overlap', () async {
      final Completer<bool?> answer = Completer<bool?>();
      int asked = 0;
      int wipes = 0;
      final ClinicWatch watch = ClinicWatch(
        clinicExists: (String _) {
          asked++;
          return answer.future;
        },
        wipe: (String _) async => wipes++,
      );
      final Future<bool> first = watch.check(orgId: 'org-1', orgName: 'C');
      expect(await watch.check(orgId: 'org-1', orgName: 'C'), isFalse);
      answer.complete(false);
      expect(await first, isTrue);
      expect(asked, 1);
      expect(wipes, 1);
    });

    test('a failing wipe is reported as not done', () async {
      final ClinicWatch watch = ClinicWatch(
        clinicExists: (String _) async => false,
        wipe: (String _) async => throw StateError('disk'),
      );
      expect(await watch.check(orgId: 'org-1', orgName: 'C'), isFalse);
    });
  });

  group('ClinicClosedNotice', () {
    test('is kept across a restart and cleared once the PC is set up again', () async {
      final InMemorySecureStore store = InMemorySecureStore();
      await ClinicClosedNotice(store: store).show('Clinic C');

      final ClinicClosedNotice restarted = ClinicClosedNotice(store: store);
      await restarted.load();
      expect(restarted.clinic.value, 'Clinic C');

      await restarted.clear();
      final ClinicClosedNotice again = ClinicClosedNotice(store: store);
      await again.load();
      expect(again.clinic.value, isNull);
    });
  });
}
