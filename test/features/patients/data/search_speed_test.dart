import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/utils/dev_tools.dart';
import 'package:synapse/features/dev_gallery/data/datasources/sample_data_datasource.dart';

import '../../../helpers/patients_harness.dart';

/// SC-003: with 20,000 patients, results appear within 0.3 seconds of the last key press.
/// This measures the database part (the 150 ms typing pause is added on top by the screen).
void main() {
  test(
    'search over 20,000 patients answers well inside the 300 ms budget',
    () async {
      DevTools.debugOverride = true;
      final PatientsHarness h = await PatientsHarness.open();
      final Stopwatch load = Stopwatch()..start();
      await LocalSampleDataDatasource(db: h.t.db).load(count: 20000);
      load.stop();
      await h.add('Real Person', '01012345678');

      final List<String> queries = <String>[
        'a',
        'احمد',
        'ahmed',
        'محمد علي',
        '010',
        '5678',
        'smp-0199',
        'zzzz',
      ];
      int worst = 0;
      for (final String q in queries) {
        final Stopwatch sw = Stopwatch()..start();
        final list = await h.ds.watchPatients(query: q, limit: 50).first;
        sw.stop();
        worst = worst < sw.elapsedMilliseconds ? sw.elapsedMilliseconds : worst;
        // ignore: avoid_print
        print('search "$q": ${sw.elapsedMilliseconds} ms, ${list.length} rows');
      }
      final Stopwatch recent = Stopwatch()..start();
      await h.ds.watchPatients(query: '', limit: 50).first;
      recent.stop();
      // ignore: avoid_print
      print(
        'loaded 20,000 in ${load.elapsedMilliseconds} ms; recent list ${recent.elapsedMilliseconds} ms; worst search $worst ms',
      );
      expect(worst, lessThan(300));
      expect(recent.elapsedMilliseconds, lessThan(300));
      DevTools.debugOverride = null;
      await h.dispose();
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
