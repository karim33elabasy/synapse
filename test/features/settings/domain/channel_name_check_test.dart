import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/settings/domain/rules/channel_name_check.dart';

/// F32: a connected page or number whose name does not look like the clinic's is warned about.
void main() {
  bool differs(String clinic, String? page) => ChannelNameCheck.looksDifferent(clinic, page);

  test('the same name, spelling variants and added words are not a mismatch', () {
    expect(differs('Elmagd', 'Elmagd Dental Clinic'), isFalse);
    expect(differs('عيادة المجد', 'المجد لطب الأسنان'), isFalse);
    expect(differs('عيادة د. أحمد سمير', 'د/ احمد سمير للأسنان'), isFalse);
    expect(differs('Clinic Al Noor', 'Alnoor Medical Center'), isFalse);
    expect(differs('عيادة الأمل', 'عياده الامل'), isFalse);
  });

  test('a page with another name is a mismatch', () {
    expect(differs('Elmagd', 'Cairo Pizza House'), isTrue);
    expect(differs('عيادة المجد', 'مطعم الشرق'), isTrue);
  });

  test('nothing to compare means no warning', () {
    expect(differs('Elmagd', null), isFalse);
    expect(differs('', 'Cairo Pizza House'), isFalse);
    expect(differs('Elmagd', ''), isFalse);
    expect(differs('عيادة', 'Dental Clinic'), isFalse);
  });
}
