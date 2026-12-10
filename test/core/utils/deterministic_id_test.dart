import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/utils/deterministic_id.dart';

void main() {
  final Map<String, dynamic> cases =
      jsonDecode(
            File('specs/009-full-patient-profile/contracts/merge-cases.json').readAsStringSync(),
          )
          as Map<String, dynamic>;

  test('namespace matches the shared contract', () {
    expect(DeterministicId.globalNamespace, cases['namespace']);
  });

  for (final dynamic raw in cases['uuid_pairs'] as List<dynamic>) {
    final Map<String, dynamic> row = raw as Map<String, dynamic>;
    test('global("${row['key']}")', () {
      expect(DeterministicId.global(row['key'] as String), row['uuid']);
    });
  }
}
