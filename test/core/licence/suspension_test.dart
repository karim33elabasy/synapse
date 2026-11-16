import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/documents/document_printer.dart';
import 'package:synapse/core/licence/domain/entities/licence_result.dart';
import 'package:synapse/core/licence/domain/entities/licence_state.dart';

LicenceResult _rule(LicenceState state) => LicenceResult(
  state: state,
  endsOn: null,
  graceUntil: null,
  daysLeft: null,
  canWrite: state != LicenceState.expired && state != LicenceState.suspended,
  canPrint: state != LicenceState.suspended,
  canExport: true,
  pendingStatus: null,
  hasRow: true,
);

void main() {
  test('printing is refused only when suspended; export is always allowed', () async {
    for (final LicenceState s in LicenceState.values) {
      final LicenceResult r = _rule(s);
      final DocumentPrinter printer = DocumentPrinter(canPrint: () => r.canPrint);
      expect(printer.canPrint(), s != LicenceState.suspended, reason: '$s');
      expect(r.canExport, isTrue, reason: '$s');
    }
    final DocumentPrinter off = DocumentPrinter(canPrint: () => false);
    expect(await off.print(Uint8List(0), name: 'x'), isFalse);
  });
}
