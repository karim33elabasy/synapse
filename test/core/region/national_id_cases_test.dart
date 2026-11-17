import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/region/country_profile.dart';
import 'package:synapse/core/region/national_id_check.dart';

void main() {
  final Map<String, dynamic> json =
      jsonDecode(
            File(
              'specs/009-full-patient-profile/contracts/national-id-cases.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  final List<dynamic> cases = json['cases'] as List<dynamic>;

  test('shared file has 32 cases', () => expect(cases.length, 32));

  for (final dynamic raw in cases) {
    final Map<String, dynamic> c = raw as Map<String, dynamic>;
    test('${c['country']} ${c['input']} -> ${c['result']} (${c['note']})', () {
      final CountryProfile p = CountryProfile.of(c['country'] as String);
      for (final NationalIdMode mode in NationalIdMode.values) {
        final NationalIdResult r = NationalIdCheck.check(c['input'] as String, p.nationalId, mode);
        expect(r.name, c['result']);
        if (r is NationalIdOk) {
          expect(r.normalised, c['normalised']);
          final Map<String, dynamic>? d = c['derived'] as Map<String, dynamic>?;
          if (d != null) {
            final EgyptianIdInfo info = r.info!;
            expect(info.birthDate.toIso8601String().substring(0, 10), d['birth_date']);
            expect(info.gender, d['gender']);
            expect(info.governorate, d['governorate']);
          }
        }
      }
    });
  }
}
