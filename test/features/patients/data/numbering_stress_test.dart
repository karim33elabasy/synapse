import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/patients_harness.dart';

void main() {
  test(
    '1,000 rapid registrations give 1,000 distinct patient numbers',
    () async {
      final PatientsHarness h = await PatientsHarness.open();
      final Set<String> codes = <String>{};
      final List<Future<String>> pending = <Future<String>>[
        for (int i = 0; i < 1000; i++) h.add('Patient $i', '01012345678').then((p) => p.code),
      ];
      codes.addAll(await Future.wait(pending));
      expect(codes.length, 1000);
      expect(codes.contains('LOC-A-001000'), isTrue);
      await h.dispose();
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
