import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/features/automation/domain/entities/flow.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_step.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/flow_labels.dart';

import '../../helpers/pump_app.dart';

/// F71 (twin): a branch step's one-line summary reads a plural entry; it used to throw a TypeError.
void main() {
  const FlowEditorData data = FlowEditorData(
    flow: FlowEntity(id: 'f1', key: 'f1'),
  );
  StepDraft branch(String join, int n) => StepDraft(
    id: 's1',
    key: 's1',
    kind: 'branch',
    fields: <String, Object?>{
      FlowStepsCols.condition: <String, Object?>{
        join: List<Map<String, Object?>>.generate(n, (int i) => <String, Object?>{'field': 'f$i'}),
      },
    },
  );

  testWidgets('a branch with 1 and 3 conditions summarises in English', (
    WidgetTester tester,
  ) async {
    await pumpTranslatedComponent(tester, const SizedBox());
    expect(FlowLabels.summary(branch('all', 1), data, 'en'), 'If the condition holds');
    expect(FlowLabels.summary(branch('all', 3), data, 'en'), 'If all of 3 conditions hold');
    expect(FlowLabels.summary(branch('any', 3), data, 'en'), contains('3'));
    expect(FlowLabels.summary(branch('any', 3), data, 'en'), isNot(contains('{}')));
  });

  testWidgets('and in Arabic', (WidgetTester tester) async {
    await pumpTranslatedComponent(tester, const SizedBox(), locale: const Locale('ar', 'EG'));
    for (final int n in <int>[1, 2, 3, 11]) {
      final String s = FlowLabels.summary(branch('all', n), data, 'ar');
      expect(s, isNot(contains('{}')));
      expect(s.trim(), isNotEmpty);
    }
  });
}
