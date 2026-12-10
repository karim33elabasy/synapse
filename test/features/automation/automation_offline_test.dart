import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/automation/data/local_flows_datasource.dart';
import 'package:synapse/features/automation/domain/entities/flow.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_step.dart';
import 'package:synapse/features/automation/domain/params/flow_params.dart';
import 'package:synapse/features/automation/domain/rules/flow_check_input.dart';
import 'package:synapse/features/automation/domain/rules/flow_checks.dart';
import 'package:synapse/features/automation/domain/rules/flow_graph.dart';

import '../../helpers/test_database.dart';

/// T030 (specs/017 US4, research R32): flows are edited and switched on with no connection; the server checks the
/// activation when the change arrives and, on a step with no ready method, sends the flow back with
/// `activation_problem`, which the flows list and the rail's "needs attention" count show. The coach named the same
/// problem before saving. A real local database, never connected.
void main() {
  late TestDatabase t;
  late LocalFlowsDatasource flows;

  setUp(() async {
    t = await TestDatabase.open();
    flows = LocalFlowsDatasource(db: t.db, identity: const TemporaryIdentity(), clock: t.clock);
  });
  tearDown(() => t.dispose());

  // One message step sent by SMS, with no fallback: SMS is not ready (R7), so the flow cannot send.
  const FlowGraph smsOnly = FlowGraph(
    firstId: 'step-sms',
    steps: <String, StepDraft>{
      'step-sms': StepDraft(
        id: 'step-sms',
        key: 'm1',
        kind: 'message',
        fields: <String, Object?>{
          FlowStepsCols.method: 'sms',
          FlowStepsCols.templateId: 'tpl-ready',
        },
      ),
    },
  );

  test(
    'offline edit and activation; the server refusal comes back as activation_problem',
    () async {
      expect((await t.db.watchConnection().first).connected, isFalse);
      // An approved template the step sends (synced earlier).
      await t.db.writeTransaction(
        (DbTransaction tx) => tx.insert(Tables.messageTemplates, <String, Object?>{
          'id': 'tpl-ready',
          MessageTemplatesCols.key: 'crown_ready',
          MessageTemplatesCols.version: 1,
          MessageTemplatesCols.kind: 'template',
          MessageTemplatesCols.category: 'utility',
          MessageTemplatesCols.language: 'ar',
          MessageTemplatesCols.status: 'approved',
          MessageTemplatesCols.body: 'Your crown is ready',
          MessageTemplatesCols.buttons: '[]',
          MessageTemplatesCols.variableFallbacks: '{}',
        }),
      );

      // Edited offline: settings, then the steps (a draft version).
      final String id = await flows.saveSettings(
        const FlowSettingsParams(
          nameEn: 'Crown after root canal',
          nameAr: 'تاج بعد علاج العصب',
          kind: FlowKind.care,
          goalEvent: 'appointment_booked',
        ),
      );
      await flows.saveSteps(id, smsOnly);

      // The coach names the problem before anything is saved as active (the device's copy of check_flow).
      final FlowEditorData d = await flows.watchEditor(id).first;
      final List<FlowProblem> coach = FlowChecks.check(FlowCheckInputs.of(d, smsOnly));
      expect(
        coach
            .where((FlowProblem p) => p.severity == CheckSeverity.block)
            .map((FlowProblem p) => p.code),
        contains(FlowCheckCode.methodNotReady),
      );

      // Switched on offline anyway: kept locally and queued for the server.
      await flows.setState(FlowStateParams(flowId: id, state: FlowState.active));
      FlowEntity f = (await flows.watchFlows().first).singleWhere((FlowEntity x) => x.id == id);
      expect(f.state, FlowState.active);
      expect(f.hasProblem, isFalse);
      final String queued = (await t.db.getAll('SELECT data FROM ps_crud'))
          .map((DbRow r) => r['data'])
          .join();
      expect(queued, contains('"type":"${Tables.flows}"'));
      expect(queued, contains('"state":"active"'));

      // Reconnect: the server's activation check refuses it (merge_row's state trigger keeps the flow a draft and
      // names the problem); its row comes back down and replaces the local one.
      await t.db.writeTransaction(
        (DbTransaction tx) => tx.update(Tables.flows, id, <String, Object?>{
          FlowsCols.state: FlowState.draft.code,
          FlowsCols.activationProblem: FlowCheckCode.methodNotReady.code,
        }),
      );
      f = (await flows.watchFlows().first).singleWhere((FlowEntity x) => x.id == id);
      expect(f.state, FlowState.draft);
      expect(f.problemCodes, <String>[FlowCheckCode.methodNotReady.code]);
      expect(f.hasProblem, isTrue);
      // "Needs attention": the rail's badge and the list's problem line count it.
      expect(await flows.watchProblemCount().first, 1);
    },
  );
}
