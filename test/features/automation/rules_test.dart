import 'package:dartz/dartz.dart' hide State;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/features/automation/data/local_rules_datasource.dart';
import 'package:synapse/features/automation/domain/entities/next_step.dart';
import 'package:synapse/features/automation/domain/entities/rule.dart';
import 'package:synapse/features/automation/domain/params/rule_params.dart';
import 'package:synapse/features/automation/domain/rules/rule_rules.dart';
import 'package:synapse/features/automation/presentation/rules/widgets/backfill_dialog.dart';

import '../../helpers/pump_app.dart';
import '../../helpers/test_database.dart';

/// T033 and T036 (specs/017 US3): a rule's checks before saving (the same as the server's `activate_rule`), and a
/// rule written offline and switched on, as the PC uploads it through merge_row.
void main() {
  const SaveRuleParams base = SaveRuleParams(
    nameEn: 'Lead from an ad to the race',
    eventKey: 'lead_created',
    actions: <RuleAction>[
      RuleAction(type: 'enter_flow', params: <String, Object?>{'flow_id': 'flow-race'}),
    ],
  );

  SaveRuleParams with_({
    String? name,
    String? event,
    List<RuleAction>? actions,
    Map<String, Object?>? conditions,
  }) => SaveRuleParams(
    nameEn: name ?? base.nameEn,
    eventKey: event ?? base.eventKey,
    actions: actions ?? base.actions,
    conditions: conditions ?? base.conditions,
  );

  group('RuleRules.validate', () {
    test('a complete rule passes', () => expect(RuleRules.validate(base), isNull));

    test('a name, a known event and one to five complete actions are needed', () {
      expect(RuleRules.validate(with_(name: ' '))?.field, 'name');
      expect(RuleRules.validate(with_(event: 'not_an_event'))?.field, 'event');
      expect(RuleRules.validate(with_(actions: const <RuleAction>[]))?.field, 'actions');
      expect(
        RuleRules.validate(with_(actions: List<RuleAction>.filled(6, base.actions.first)))?.field,
        'actions',
      );
    });

    test('an unfinished condition is refused', () {
      expect(
        RuleRules.validate(
          with_(
            conditions: <String, Object?>{
              'all': <Object?>[
                <String, Object?>{'field': 'nope', 'op': 'in', 'value': <Object?>[]},
              ],
            },
          ),
        )?.field,
        'conditions',
      );
    });
  });

  group('RuleRules.actionComplete (activate_rule)', () {
    bool ok(String type, [Map<String, Object?> p = const <String, Object?>{}, String? event]) =>
        RuleRules.actionComplete(
          RuleAction(type: type, params: p),
          eventKey: event,
        );

    test('a rating needs its grade', () {
      expect(ok('set_score'), isFalse);
      expect(ok('set_score', <String, Object?>{'grade': 'lukewarm'}), isFalse);
      expect(ok('set_score', <String, Object?>{'grade': 'hot'}), isTrue);
    });

    test('a note needs a role or a member', () {
      expect(ok('notify', <String, Object?>{'text_en': 'Call now'}), isFalse);
      expect(ok('notify', <String, Object?>{'role_id': 'role-owner'}), isTrue);
      expect(ok('notify', <String, Object?>{'member_id': 'member-1'}), isTrue);
    });

    test('a tag with a life span between 1 and 3650 days', () {
      expect(ok('tag', <String, Object?>{'tag_id': 't'}), isTrue);
      expect(ok('tag', <String, Object?>{'tag_id': 't', 'days': 0}), isFalse);
      expect(ok('tag', <String, Object?>{'tag_id': 't', 'days': 30}), isTrue);
    });

    test('a journey takes the event\'s service on a treatment event', () {
      expect(ok('journey'), isFalse);
      expect(ok('journey', const <String, Object?>{}, 'service_recorded'), isTrue);
      expect(ok('journey', <String, Object?>{'item_id': 'crown'}), isTrue);
    });

    test('a task needs a title', () {
      expect(ok('task'), isFalse);
      expect(ok('task', <String, Object?>{'title_ar': 'اتصال'}), isTrue);
    });
  });

  group('LocalRulesDatasource (offline)', () {
    late TestDatabase t;
    late LocalRulesDatasource rules;

    setUp(() async {
      t = await TestDatabase.open();
      rules = LocalRulesDatasource(db: t.db, identity: const TemporaryIdentity(), clock: t.clock);
    });
    tearDown(() => t.dispose());

    test('a rule saved and switched on offline is queued for upload as active', () async {
      expect((await t.db.watchConnection().first).connected, isFalse);
      final String id = await rules.save(
        const SaveRuleParams(
          nameEn: 'Rate the ready ones',
          eventKey: 'service_recorded',
          eventItemId: 'item-crown',
          actions: <RuleAction>[
            RuleAction(type: 'set_score', params: <String, Object?>{'grade': 'hot'}),
            RuleAction(type: 'notify', params: <String, Object?>{'role_id': 'role-owner'}),
          ],
          priority: 7,
          activate: true,
        ),
      );
      final List<RuleEntity> list = await rules.watchRules().first;
      expect(list, hasLength(1));
      final RuleEntity r = list.single;
      expect(r.id, id);
      expect(r.state, RuleState.active);
      expect(r.priority, 7);
      expect(r.eventItemId, 'item-crown');
      expect(r.actions.map((RuleAction a) => a.type), <String>['set_score', 'notify']);
      expect(r.actions.first.text('grade'), 'hot');
      expect(RegExp(r'^[a-z][a-z0-9_]{1,40}$').hasMatch(r.key), isTrue);

      final String queued = (await t.db.getAll('SELECT data FROM ps_crud'))
          .map((DbRow r) => r['data'])
          .join();
      expect(queued, contains('"type":"${Tables.rules}"'));
      expect(queued, contains('"${RulesCols.state}":"active"'));

      await rules.setState(RuleStateParams(ruleId: id, state: RuleState.paused));
      expect((await rules.watchRules().first).single.state, RuleState.paused);
      await rules.delete(id);
      expect(await rules.watchRules().first, isEmpty);
    });

    test(
      'the backfill answer goes up with the switch-on of a service rule (decision 10)',
      () async {
        await rules.save(
          const SaveRuleParams(
            nameEn: 'After the procedure',
            eventKey: 'service_recorded',
            eventItemId: 'item-a',
            actions: <RuleAction>[
              RuleAction(type: 'enter_flow', params: <String, Object?>{'flow_id': 'flow-a'}),
            ],
            activate: true,
            backfillDays: 60,
          ),
        );
        final String queued = (await t.db.getAll('SELECT data FROM ps_crud'))
            .map((DbRow r) => r['data'])
            .join();
        expect(queued, contains('"${RulesCols.backfillDays}":60'));
      },
    );
  });

  testWidgets('the backfill question: count first, follows the period, No is the default', (
    WidgetTester tester,
  ) async {
    final List<int> asked = <int>[];
    BackfillAnswer? answer;
    await pumpTranslatedComponent(
      tester,
      Builder(
        builder: (BuildContext context) => AppButton(
          label: 'open',
          onPressed: () async => answer = await showBackfillDialog(
            context,
            count: (BackfillCountParams p) async {
              asked.add(p.days);
              return Right<Failure, int>(p.days ~/ 10);
            },
            eventKey: 'service_recorded',
            itemId: 'item-a',
            itemName: 'Procedure A',
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(
      find.text('3 patients had "Procedure A" in the last 30 days. Add them?'),
      findsOneWidget,
    );
    await tester.tap(find.text('60 days'));
    await tester.pumpAndSettle();
    expect(
      find.text('6 patients had "Procedure A" in the last 60 days. Add them?'),
      findsOneWidget,
    );
    expect(asked, <int>[30, 60]);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(answer?.days, isNull, reason: 'Enter answers No');
    expect(find.byKey(const ValueKey<String>('backfill_dialog')), findsNothing);
  });
}
