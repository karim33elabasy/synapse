import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/permission_catalogue.dart';

void main() {
  test('every Permission enum value is in the catalogue', () {
    for (final Permission p in Permission.values) {
      expect(PermissionCatalogue.byKey.containsKey(p.value), isTrue, reason: p.value);
    }
  });

  test('validate flags unknown keys and missing dependencies', () {
    expect(PermissionCatalogue.validate(<String>{'patients.view'}), isNull);
    expect(PermissionCatalogue.validate(<String>{'nope'}), isA<UnknownKey>());
    final PermissionProblem? p = PermissionCatalogue.validate(<String>{'billing.void'});
    expect(p, isA<MissingDependency>());
    expect((p! as MissingDependency).needs, 'billing.collect');
  });
}
