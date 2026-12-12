import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/patients/domain/rules/name_similarity.dart';

void main() {
  bool same(String a, String b, {DateTime? ab, DateTime? bb}) =>
      NameSimilarity.likely(a, b, typedBirth: ab, otherBirth: bb);

  test('the same name in another spelling is likely the same person', () {
    expect(same('أحمد محمد علي', 'احمد محمد علي'), isTrue, reason: 'alef forms');
    expect(same('منى إبراهيم', 'مني ابراهيم'), isTrue, reason: 'ya / alef');
    expect(same('فاطمة حسن', 'فاطمه حسن'), isTrue, reason: 'ta-marbuta');
    expect(same('عبد الله سعيد', 'عبدالله سعيد'), isTrue, reason: 'عبد ال spacing');
    expect(same('عبد الرحمن خالد', 'عبدالرحمن خالد'), isTrue);
    expect(same('عبدالله سعيد', 'عبد الله   سعيد'), isTrue);
    expect(same('Karim Adel', 'karim  ADEL'), isTrue);
  });

  test('a middle name left out or another order still meets', () {
    expect(same('كريم عادل', 'كريم محمد عادل'), isTrue);
    expect(same('كريم محمد عادل', 'عادل كريم محمد'), isTrue, reason: 'word order');
    expect(same('محمد علي حسن', 'محمد علي إبراهيم'), isTrue, reason: '2 of 3 names');
  });

  test('different people are not flagged', () {
    expect(same('كريم عادل', 'كريم سامي'), isFalse, reason: 'only the first name');
    expect(same('منى علي', 'منى حسن'), isFalse);
    expect(same('أحمد', 'أحمد محمد'), isFalse, reason: 'one common first name is not enough');
    expect(same('', 'كريم عادل'), isFalse);
  });

  test('a single word only matches the same single word', () {
    expect(same('منى', 'مني'), isTrue);
    expect(same('منى', 'منى علي'), isFalse);
  });

  test('when both dates of birth are known they must agree', () {
    final DateTime a = DateTime(1990, 5, 1);
    expect(same('كريم عادل', 'كريم عادل', ab: a, bb: DateTime(1990, 5, 1)), isTrue);
    expect(same('كريم عادل', 'كريم عادل', ab: a, bb: DateTime(2001, 2, 3)), isFalse);
    expect(same('كريم عادل', 'كريم عادل', ab: a), isTrue, reason: 'one date unknown: name decides');
  });

  test('tokens drop the article, ibn and punctuation', () {
    expect(NameSimilarity.tokens('عبد الله بن محمد'), NameSimilarity.tokens('عبدالله محمد'));
    expect(NameSimilarity.tokens('عبد الله بن محمد').length, 2);
    expect(NameSimilarity.tokens('الحسن، أحمد.'), <String>['حسن', 'احمد']);
  });
}
