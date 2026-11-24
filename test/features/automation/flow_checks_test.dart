import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/automation/domain/rules/flow_checks.dart';

// The cases of supabase/tests/017_engine.test.sql group 3 (3.21-3.24), plus the other coach codes.
const CheckTemplate _utility = CheckTemplate(
  id: 'remind',
  isSession: false,
  sendable: true,
  category: 'utility',
  body: 'Hello {{patient_name}}',
  fallbacks: <String, String>{'patient_name': 'there'},
);
const CheckTemplate _marketing = CheckTemplate(
  id: 'promo',
  isSession: false,
  sendable: true,
  category: 'marketing',
  body: 'Hello {{patient_name}}',
  fallbacks: <String, String>{'patient_name': 'there'},
);
const CheckTemplate _draft = CheckTemplate(
  id: 'later',
  isSession: false,
  sendable: false,
  category: 'utility',
);

FlowCheckInput _flow(
  List<CheckStep> steps, {
  String kind = 'sales',
  String? goal = 'appointment_booked',
  bool replyStops = true,
  List<String> startEvents = const <String>[],
  int weeklyCap = 4,
}) => FlowCheckInput(
  flowId: 'f1',
  kind: kind,
  replyStops: replyStops,
  firstStepId: steps.isEmpty ? null : steps.first.id,
  steps: steps,
  goalEvent: goal,
  templates: const <String, CheckTemplate>{
    'remind': _utility,
    'promo': _marketing,
    'later': _draft,
  },
  connected: true,
  weeklyCap: weeklyCap,
  startEvents: startEvents,
);

Set<String> _codes(List<FlowProblem> p) => p.map((FlowProblem x) => x.code.code).toSet();

void main() {
  test('3.21 SMS with no ready fallback blocks activation', () {
    final List<FlowProblem> p = FlowChecks.check(
      _flow(const <CheckStep>[
        CheckStep(id: 'm1', kind: 'message', method: 'sms', templateId: 'remind'),
      ]),
    );
    expect(p, contains(const FlowProblem(FlowCheckCode.methodNotReady, 'm1')));
    expect(FlowChecks.blocks(p), isTrue);
  });

  test('3.23 warnings: marketing in care, no goal, not from a treatment', () {
    final List<FlowProblem> p = FlowChecks.check(
      _flow(
        const <CheckStep>[
          CheckStep(id: 'm1', kind: 'message', method: 'wa_auto', templateId: 'promo'),
        ],
        kind: 'care',
        goal: null,
      ),
    );
    expect(_codes(p), <String>{'marketing_in_care', 'no_goal', 'care_not_from_treatment'});
    expect(FlowChecks.blocks(p), isFalse);
  });

  test('3.24 a circle with no wait blocks', () {
    final List<FlowProblem> p = FlowChecks.check(
      _flow(const <CheckStep>[
        CheckStep(
          id: 'b1',
          kind: 'branch',
          next: 'b1',
          elseId: 'e1',
          condition: <String, Object?>{
            'all': <Object?>[
              <String, Object?>{'field': 'replied', 'op': 'is', 'value': true},
            ],
          },
        ),
        CheckStep(id: 'e1', kind: 'end'),
      ]),
    );
    expect(_codes(p), contains('loop'));
  });

  test('a template not approved falls back to a manual send: ready, with a warning', () {
    final List<FlowProblem> p = FlowChecks.check(
      _flow(
        const <CheckStep>[
          CheckStep(
            id: 'm1',
            kind: 'message',
            method: 'wa_auto',
            fallback1: 'wa_manual',
            templateId: 'later',
          ),
        ],
        kind: 'care',
        startEvents: <String>['service_recorded'],
      ),
    );
    expect(_codes(p), <String>{'manual_replies_elsewhere'});
    expect(FlowChecks.blocks(p), isFalse);
  });

  test(
    'malformed steps, a missing fallback text, no reply stop, too many messages, after the free window',
    () {
      final List<FlowProblem> p = FlowChecks.check(
        _flow(
          const <CheckStep>[
            CheckStep(
              id: 'w0',
              kind: 'wait',
              waitKind: 'duration',
              waitMinutes: 73 * 60,
              next: 'm1',
            ),
            CheckStep(
              id: 'm1',
              kind: 'message',
              method: 'wa_auto',
              templateId: 'remind',
              next: 'm2',
            ),
            CheckStep(
              id: 'm2',
              kind: 'message',
              method: 'wa_auto',
              templateId: 'remind',
              next: 'b1',
            ),
            CheckStep(id: 'b1', kind: 'branch', next: 'm2', elseId: 'gone'),
          ],
          replyStops: false,
          weeklyCap: 1,
        ),
      );
      expect(p, contains(const FlowProblem(FlowCheckCode.malformed, 'b1')));
      expect(p, contains(const FlowProblem(FlowCheckCode.afterFreeWindow, 'm1')));
      expect(_codes(p), containsAll(<String>['no_reply_stop', 'over_weekly_cap']));
      expect(_codes(p), isNot(contains('loop')), reason: 'the circle goes through a message');
    },
  );

  test('no first step is malformed', () {
    expect(FlowChecks.check(_flow(const <CheckStep>[])), const <FlowProblem>[
      FlowProblem(FlowCheckCode.malformed),
    ]);
  });
}
