import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';

void main() {
  test('write permissions are the ones that change data', () {
    expect(Permission.writes, contains(Permission.billingCollect));
    expect(Permission.writes, contains(Permission.patientsCreate));
  });

  test('views, clinic settings, devices, sync discard and audit stay available', () {
    for (final Permission p in <Permission>[
      Permission.patientsView,
      Permission.settingsClinic,
      Permission.devicesRegister,
      Permission.syncDiscard,
      Permission.adminViewAuditLog,
      Permission.cashOversee,
    ]) {
      expect(Permission.writes.contains(p), isFalse, reason: p.value);
    }
  });
}
