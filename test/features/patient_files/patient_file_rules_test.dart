import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/patient_files/domain/patient_file.dart';

PatientFile _f(
  String id, {
  PatientFilePhase? phase,
  String? pairOf,
  String mime = 'image/jpeg',
  String title = 'Panoramic',
}) => PatientFile(
  id: id,
  contactId: 'c1',
  kind: PatientFileKind.photo,
  title: title,
  mime: mime,
  sizeBytes: 1000,
  storageKey: 'o/patients/c1/$id.jpg',
  createdAt: '2026-11-11T09:00:00Z',
  phase: phase,
  pairOf: pairOf,
);

void main() {
  test('the file lives under the clinic, the patient and its own id', () {
    expect(PatientFileRules.storageKey('org', 'pat', 'file', 'jpg'), 'org/patients/pat/file.jpg');
  });

  test('an after photo pairs with the before photo it names, nothing else does', () {
    final List<PatientFile> files = <PatientFile>[
      _f('a', phase: PatientFilePhase.after, pairOf: 'b'),
      _f('b', phase: PatientFilePhase.before),
      _f('lonely', phase: PatientFilePhase.after, pairOf: 'gone'),
      _f('plain'),
    ];
    final List<PhotoPair> pairs = PatientFileRules.pairs(files);
    expect(pairs, hasLength(1));
    expect(pairs.single.before.id, 'b');
    expect(pairs.single.after.id, 'a');
  });

  test('the clinic storage warns from 80 percent and is full at the limit', () {
    expect(PatientFileRules.storageLevel(79, 100), StorageLevel.ok);
    expect(PatientFileRules.storageLevel(80, 100), StorageLevel.near);
    expect(PatientFileRules.storageLevel(100, 100), StorageLevel.full);
    expect(PatientFileRules.storageLevel(5, 0), StorageLevel.ok);
    expect(PatientFileRules.fits(90, 100, 10), isTrue);
    expect(PatientFileRules.fits(90, 100, 11), isFalse);
  });

  test('the file name is safe on every system and keeps the right ending', () {
    expect(_f('x', title: 'Pano: left/right?').fileName, 'Pano_left_right_.jpg');
    expect(_f('x', mime: 'application/pdf', title: 'Consent').fileName, 'Consent.pdf');
    expect(PatientFileRules.tidyTitle('  a   b  '), 'a b');
  });
}
