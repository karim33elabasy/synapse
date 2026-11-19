import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/member_gender.dart';
import 'package:synapse/core/utils/language_switcher.dart';
import 'package:synapse/core/utils/member_language.dart';

void main() {
  test('the account language: Egyptian by gender until the member chooses, then the choice', () {
    // Never chosen: Egyptian Arabic, spoken to the member as their gender (female when unknown).
    expect(MemberLanguage.resolve(tag: null, gender: MemberGender.male), (
      MemberGender.male,
      const Locale('ar', 'EG'),
    ));
    expect(MemberLanguage.resolve(tag: null, gender: null), (null, const Locale('ar', 'EG')));
    // The other Egyptian form wins over the gender.
    expect(MemberLanguage.resolve(tag: 'ar-EG', gender: MemberGender.male), (
      MemberGender.female,
      const Locale('ar', 'EG'),
    ));
    expect(MemberLanguage.resolve(tag: 'ar-EG-male', gender: MemberGender.female), (
      MemberGender.male,
      const Locale('ar', 'EG'),
    ));
    expect(MemberLanguage.resolve(tag: 'en', gender: MemberGender.male).$2, const Locale('en'));
    expect(MemberLanguage.resolve(tag: 'ar-SA', gender: null).$2, const Locale('ar', 'SA'));
    // Every entry of the list is stored as a code the server accepts.
    expect(AppLanguage.values.map((AppLanguage l) => l.tag), <String>[
      'ar-EG',
      'ar-EG-male',
      'ar-SA',
      'ar',
      'en',
    ]);
  });
}
