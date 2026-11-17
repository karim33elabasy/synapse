import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/patients/domain/entities/channel_consent.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/rules/consent_rule.dart';
import 'package:synapse/features/patients/domain/rules/duplicate_id_rule.dart';

ChannelConsent c(ConsentChannel ch, String a, ConsentStatus s) => ChannelConsent(
  id: '$ch$a',
  channel: ch,
  address: a,
  status: s,
  source: ConsentSource.desk,
  changedAt: DateTime.utc(2026),
);

void main() {
  test('addresses: phone, phone2, email in order and distinct', () {
    final PatientEntity p = PatientEntity(
      id: 'p',
      code: 'P-1',
      fullName: 'A',
      phone: '+201000000001',
      phone2: '+201000000001',
      email: 'A@B.com',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
    expect(ConsentRule.addresses(p), <String>['+201000000001', 'a@b.com']);
  });

  test('effective: refused beats agreed beats unknown, per channel', () {
    final List<ChannelConsent> rows = <ChannelConsent>[
      c(ConsentChannel.sms, '1', ConsentStatus.agreed),
      c(ConsentChannel.sms, '2', ConsentStatus.refused),
      c(ConsentChannel.call, '1', ConsentStatus.agreed),
    ];
    expect(ConsentRule.effective(rows, ConsentChannel.sms), ConsentStatus.refused);
    expect(ConsentRule.effective(rows, ConsentChannel.call), ConsentStatus.agreed);
    expect(ConsentRule.effective(rows, ConsentChannel.email), ConsentStatus.unknown);
  });

  test('duplicate id: skips self, merged and deleted', () {
    const List<IdCandidate> rows = <IdCandidate>[
      IdCandidate(id: 'a', nationalId: '123'),
      IdCandidate(id: 'b', nationalId: '123', mergedIntoId: 'a'),
      IdCandidate(id: 'c', nationalId: '123', isDeleted: true),
      IdCandidate(id: 'd', nationalId: '123'),
      IdCandidate(id: 'e', nationalId: '999'),
    ];
    expect(DuplicateIdRule.matches('123', rows, excludeId: 'a').map((e) => e.id), <String>['d']);
    expect(DuplicateIdRule.matches('', rows), isEmpty);
  });
}
