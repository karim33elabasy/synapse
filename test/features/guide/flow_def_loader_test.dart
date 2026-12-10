import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/guide/domain/flow_def.dart';

/// The shipped definition loads, every text exists in English, the server's list of required steps
/// matches, and a broken file is refused (specs/013 T009).
void main() {
  final FlowDefs defs = FlowDefs.parse(File('assets/guide/flows.json').readAsStringSync());
  final Map<String, dynamic> en =
      jsonDecode(File('assets/translations/en.json').readAsStringSync()) as Map<String, dynamic>;

  bool hasKey(String key) {
    Object? node = en;
    for (final String part in key.split('.')) {
      if (node is! Map<String, dynamic> || !node.containsKey(part)) {
        return false;
      }
      node = node[part];
    }
    // A plural entry (one / other ...) is text too.
    return node is String || (node is Map<String, dynamic> && node.containsKey('other'));
  }

  test('the shipped flows load and every text and hint has English', () {
    expect(defs.flows, isNotEmpty);
    for (final FlowDef f in defs.flows) {
      expect(hasKey(f.titleKey), isTrue, reason: f.titleKey);
      if (f.descKey != null) {
        expect(hasKey(f.descKey!), isTrue, reason: f.descKey);
      }
      for (final StepDef s in f.steps) {
        for (final StepDef x in <StepDef>[s, if (s.alt != null) s.alt!]) {
          expect(hasKey(x.textKey), isTrue, reason: x.textKey);
          expect(hasKey(x.hintKey), isTrue, reason: x.hintKey);
        }
      }
    }
  });

  test('required steps match the server list (_guide_required_steps)', () {
    final String sql = File(
      'supabase/migrations/20261201100000_guide_marks.sql',
    ).readAsStringSync();
    final Set<String> server = RegExp(r"'([a-z_]+\.[a-z_]+)'")
        .allMatches(sql.substring(sql.indexOf('_guide_required_steps()')))
        .map((RegExpMatch m) => m.group(1)!)
        .toSet();
    expect(defs.requiredSteps.difference(server), isEmpty);
  });

  test('a broken definition is refused', () {
    String one(Map<String, Object?> step) => jsonEncode(<String, Object?>{
      'version': 1,
      'flows': <Object?>[
        <String, Object?>{
          'key': 'x',
          'trigger': 'day_start',
          'subject': 'member_day',
          'title': 't',
          'urgency': 1,
          'steps': <Object?>[step],
        },
      ],
    });
    const Map<String, Object?> ok = <String, Object?>{
      'key': 'a',
      'text': 't',
      'hint': 'h',
      'condition': 'cash_day_open',
      'action': 'open_day',
    };
    expect(() => FlowDefs.parse(one(ok)), returnsNormally);
    expect(
      () => FlowDefs.parse(one(<String, Object?>{...ok, 'condition': 'nope'})),
      throwsFormatException,
    );
    expect(
      () => FlowDefs.parse(one(<String, Object?>{...ok, 'condition': 'manual', 'required': true})),
      throwsFormatException,
    );
    expect(
      () => FlowDefs.parse(one(<String, Object?>{...ok, 'action': 'fly'})),
      throwsFormatException,
    );
    expect(
      () => FlowDefs.parse(one(<String, Object?>{...ok, 'colour': 'red'})),
      throwsFormatException,
    );
  });
}
