import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/inbox/domain/rules/name_match.dart';

void main() {
  test('spelling variants of an Arabic name match; unrelated names do not', () {
    final List<NameMatch> r = NameMatcher.rank('أحمد محمد علي', const <NameCandidate>[
      NameCandidate(id: 'a', name: 'احمد محمد على'),
      NameCandidate(id: 'b', name: 'سارة حسن'),
      NameCandidate(id: 'c', name: 'أحمد محمود علي'),
    ]);
    expect(r.map((NameMatch m) => m.candidate.id), <String>['a', 'c']);
    expect(r.first.similarity, 1);
  });

  test('at most three, ranked by shared words then similarity', () {
    final List<NameMatch> r = NameMatcher.rank('mona ali', const <NameCandidate>[
      NameCandidate(id: '1', name: 'mona alii'),
      NameCandidate(id: '2', name: 'Mona Ali'),
      NameCandidate(id: '3', name: 'mona aly'),
      NameCandidate(id: '4', name: 'mona alia'),
    ]);
    expect(r, hasLength(3));
    expect(r.first.candidate.id, '2');
  });

  test('Jaro-Winkler matches the textbook values', () {
    expect(NameMatcher.jaroWinkler('martha', 'marhta'), closeTo(0.961, 0.001));
    expect(NameMatcher.jaroWinkler('dwayne', 'duane'), closeTo(0.84, 0.001));
    expect(NameMatcher.jaroWinkler('', 'x'), 0);
  });
}
