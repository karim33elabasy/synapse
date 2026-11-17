import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/failure_mapper.dart';
import 'package:synapse/core/licence/data/licence_write_guard.dart';
import 'package:synapse/core/licence/domain/entities/licence_result.dart';
import 'package:synapse/core/licence/domain/entities/licence_state.dart';
import 'package:synapse/core/licence/domain/entities/licence_view.dart';

void main() {
  test('open before any view arrives', () {
    expect(() => LicenceWriteGuard().check('patients'), returnsNormally);
  });

  test('refuses once the view cannot write, and maps to a failure', () {
    final LicenceWriteGuard g = LicenceWriteGuard();
    g.update(
      const LicenceView.open().withRule(
        const LicenceResult(
          state: LicenceState.expired,
          endsOn: null,
          graceUntil: null,
          daysLeft: null,
          canWrite: false,
          canPrint: true,
          canExport: true,
          pendingStatus: null,
          hasRow: true,
        ),
      ),
    );
    expect(() => g.check('patients'), throwsA(isA<LicenceReadOnlyException>()));
    // The history trail and local bookkeeping still save, so Discard and sign-in keep working.
    for (final String t in LicenceWriteGuard.exempt) {
      expect(() => g.check(t), returnsNormally, reason: t);
    }
    expect(
      FailureMapper.map(const LicenceReadOnlyException(), StackTrace.empty),
      isA<LicenceReadOnlyFailure>(),
    );
    expect(FailureMapper.fromServerCode('licence_read_only'), isA<LicenceReadOnlyFailure>());
  });
}
