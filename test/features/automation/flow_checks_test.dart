import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/automation/domain/rules/flow_checks.dart';

// The cases of supabase/tests/017_engine.test.sql group 3 (3.21-3.24 and the parity cases 3.38-3.43 of T041), plus
// the other coach codes.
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
  Map<String, CheckTemplate> extra = const <String, CheckTemplate>{},
}) => FlowCheckInput(
  flowId: 'f1',
  kind: kind,
  replyStops: replyStops,
  firstStepId: steps.isEmpty ? null : steps.first.id,
  steps: steps,
  goalEvent: goal,
  templates: <String, CheckTemplate>{
    'remind': _utility,
    'promo': _marketing,
    'later': _draft,
    ...extra,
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

  test('3.38 a step on an archived version that a newer approved version replaced is ready', () {
    const CheckTemplate old = CheckTemplate(
      id: 'remind_v1',
      isSession: false,
      sendable: true,
      archived: true,
      category: 'utility',
    );
    final List<FlowProblem> p = FlowChecks.check(
      _flow(
        const <CheckStep>[
          CheckStep(id: 'm1', kind: 'message', method: 'wa_auto', templateId: 'remind_v1'),
        ],
        extra: const <String, CheckTemplate>{'remind_v1': old},
      ),
    );
    expect(_codes(p), isNot(contains('method_not_ready')));
  });

  test('3.39 an archived conversation message is not a ready way to send', () {
    const CheckTemplate chat = CheckTemplate(
      id: 'chat',
      isSession: true,
      sendable: true,
      archived: true,
    );
    final List<FlowProblem> p = FlowChecks.check(
      _flow(
        const <CheckStep>[
          CheckStep(
            id: 'm1',
            kind: 'message',
            method: 'wa_auto',
            templateId: 'later',
            sessionTemplateId: 'chat',
          ),
        ],
        extra: const <String, CheckTemplate>{'chat': chat},
      ),
    );
    expect(p, contains(const FlowProblem(FlowCheckCode.methodNotReady, 'm1')));
  });

  test('3.40 a task step with no title is malformed', () {
    final List<FlowProblem> p = FlowChecks.check(
      _flow(const <CheckStep>[CheckStep(id: 't1', kind: 'task')]),
    );
    expect(p, contains(const FlowProblem(FlowCheckCode.malformed, 't1')));
  });

  test('3.41-3.42 only an "enter this flow" service rule starts a care flow from a treatment', () {
    List<FlowProblem> care(List<String> events) => FlowChecks.check(
      _flow(
        const <CheckStep>[
          CheckStep(id: 'm1', kind: 'message', method: 'wa_auto', templateId: 'remind'),
        ],
        kind: 'care',
        startEvents: events,
      ),
    );
    // The device lists only the events of rules whose actions enter this flow (FlowsSql.startEvents).
    expect(_codes(care(const <String>[])), contains('care_not_from_treatment'));
    expect(
      _codes(care(const <String>['service_recorded'])),
      isNot(contains('care_not_from_treatment')),
    );
  });

  test('3.43 a "go to flow" circle through another flow blocks', () {
    final List<FlowProblem> p = FlowChecks.check(
      const FlowCheckInput(
        flowId: 'f1',
        kind: 'sales',
        replyStops: true,
        firstStepId: 'g1',
        goalEvent: 'appointment_booked',
        steps: const <CheckStep>[CheckStep(id: 'g1', kind: 'goto_flow', targetFlowId: 'f2')],
        gotoGraph: const <String, Set<String>>{
          'f2': <String>{'f1'},
        },
      ),
    );
    expect(p, contains(const FlowProblem(FlowCheckCode.loop)));
  });
}
