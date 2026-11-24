import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_coach_panel.dart';
import 'package:synapse/features/automation/domain/catalogue/catalogue_entry.dart';
import 'package:synapse/features/automation/domain/catalogue/steps.dart';
import 'package:synapse/features/automation/domain/entities/flow_coach_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_step.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';
import 'package:synapse/features/automation/domain/rules/cost_estimate.dart';
import 'package:synapse/features/automation/domain/rules/flow_check_input.dart';
import 'package:synapse/features/automation/domain/rules/flow_checks.dart';
import 'package:synapse/features/automation/domain/rules/flow_suggestions.dart';
import 'package:synapse/features/automation/presentation/flows/manager/flow_editor_cubit.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/editor_dialogs.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/flow_labels.dart';
import 'package:synapse/features/automation/presentation/messages/widgets/template_labels.dart';

/// The flow editor's coach (specs/017 US6, ui-contract "Coach panel"): the problems of `flow_checks.dart` with
/// **Show** and the one-click fix of a step with no ready method; the planning estimate per person from Meta's price
/// table with its date (members with automation.manage only; never money spent, which stays off Automation); who
/// would enter; the selected step's explanation from the catalogue; suggestions from the flow's numbers.
abstract final class FlowCoach {
  static AppCoachPanel panel({
    required FlowEditorState s,
    required bool canManage,
    required String lang,
    required void Function(StepDraft step) onShow,
    required void Function(StepDraft step) onReplace,
  }) {
    final FlowEditorData d = s.data!;
    final Map<String, int> numbers = s.graph.numbers();
    final _Estimate? cost = canManage ? _estimate(s, numbers, lang) : null;
    final StepDraft? selected = s.selectedId == null ? null : s.graph.steps[s.selectedId];
    final CatalogueEntry? entry = FlowStepKinds.byKey(selected?.kind);
    return AppCoachPanel(
      problems: <AppCoachProblem>[
        for (final FlowProblem p in s.problems)
          _problem(p, s, d, numbers, canManage, onShow, onReplace),
      ],
      costs: cost?.lines ?? const <AppCoachCost>[],
      perPerson: cost?.perPerson,
      priceTip: cost?.tip,
      who: s.who == null
          ? null
          : AppCoachWho(
              now: s.who!.now,
              last30: s.who!.last30,
              confirmed: s.who!.confirmed,
              unknown: s.who!.unknown,
              none: s.who!.none,
              noPermission: s.who!.noPermission,
            ),
      whoOffline: !s.online,
      explanation: entry == null
          ? null
          : AppCoachExplanation(
              title: entry.name.tr(),
              description: entry.description.tr(),
              example: entry.example.tr(),
              when: entry.when?.tr(),
            ),
      suggestions: <String>[
        for (final FlowSuggestion x in FlowSuggestions.of(d.coach.steps, d.coach.sides))
          suggestion(x, <String, int>{
            for (final StepDraft st in s.graph.steps.values)
              if (numbers[st.id] != null) st.key: numbers[st.id]!,
          }),
        if (s.dirty) AutomationStrings.flowUnsaved.tr(),
      ],
    );
  }

  /// A suggestion in words; [numbers] gives the step number of a step key in the version shown.
  static String suggestion(FlowSuggestion x, Map<String, int> numbers) {
    String step() => '${numbers[x.stepKey] ?? '–'}';
    String side(String? code) =>
        (code == 'b' ? AutomationStrings.laneB : AutomationStrings.laneA).tr();
    return switch (x.kind) {
      FlowSuggestionKind.abWinner => AutomationStrings.coachSuggestAb.tr(
        args: <String>[
          side(x.winner),
          '${x.winnerReplied}',
          '${x.winnerBooked}',
          '${x.loserReplied}',
          '${x.loserBooked}',
          side(x.loser),
        ],
      ),
      FlowSuggestionKind.dropOff => AutomationStrings.coachSuggestDrop.tr(
        args: <String>[step(), '${x.percent}'],
      ),
      FlowSuggestionKind.readNoReply => AutomationStrings.coachSuggestRead.tr(
        args: <String>[step(), '${x.percent}'],
      ),
    };
  }

  static AppCoachProblem _problem(
    FlowProblem p,
    FlowEditorState s,
    FlowEditorData d,
    Map<String, int> numbers,
    bool canManage,
    void Function(StepDraft step) onShow,
    void Function(StepDraft step) onReplace,
  ) {
    final StepDraft? step = p.stepId == null ? null : s.graph.steps[p.stepId];
    final (StepDraft, String)? fix =
        step != null && canManage && p.code == FlowCheckCode.methodNotReady
        ? FlowCheckInputs.withReadyFallback(step, d)
        : null;
    return AppCoachProblem(
      text: EditorDialogs.line(p, numbers),
      blocks: p.severity == CheckSeverity.block,
      onShow: step == null ? null : () => onShow(step),
      fixLabel: fix == null
          ? null
          : (fix.$2 == 'wa_manual'
                    ? AutomationStrings.coachFixManual
                    : AutomationStrings.coachFixCall)
                .tr(),
      onFix: fix == null ? null : () => onReplace(fix.$1),
    );
  }

  /// The estimate per person (each message step once) from the price table valid today; null with no message step.
  static _Estimate? _estimate(FlowEditorState s, Map<String, int> numbers, String lang) {
    final FlowEditorData d = s.data!;
    final FlowCoachData c = d.coach;
    final List<CostStep> steps = FlowCheckInputs.costSteps(d, s.graph, s.problems);
    if (steps.isEmpty) {
      return null;
    }
    final DateTime? today = c.today;
    final DateTime? updated = today == null
        ? null
        : CostEstimate.updatedOn(c.prices, c.country, today);
    if (today == null || updated == null) {
      return _Estimate(
        lines: const <AppCoachCost>[],
        perPerson: AppFormat.emptyValue,
        tip: AutomationStrings.coachPriceUnknown.tr(args: <String>[c.country]),
      );
    }
    final FlowCost cost = CostEstimate.forFlow(
      steps: steps,
      prices: c.prices,
      country: c.country,
      today: today,
      peoplePerMonth: 0,
      freeServiceUsed: c.freeServiceUsed,
    );
    final Map<String, CostStep> byId = <String, CostStep>{
      for (final CostStep x in steps) x.stepId: x,
    };
    return _Estimate(
      lines: <AppCoachCost>[
        for (final StepCost x in cost.steps)
          AppCoachCost(
            label: AutomationStrings.coachCostStep.tr(
              args: <String>[
                '${numbers[x.stepId] ?? '–'}',
                _what(byId[x.stepId]!, s.graph.steps[x.stepId]),
              ],
            ),
            amount: x.free ? null : _usd(x.usdMicro),
          ),
      ],
      perPerson: _usd(cost.perPersonUsdMicro),
      tip: AutomationStrings.coachPriceTip.tr(
        args: <String>[c.country, AppFormat.date(updated, lang)],
      ),
    );
  }

  /// "Utility", "Utility · inside the free window" or the method when nothing goes through Meta.
  static String _what(CostStep x, StepDraft? step) {
    if (x.byHand) {
      return FlowLabels.method(step?.text(FlowStepsCols.method));
    }
    final String word = TemplateLabels.category(TemplateCategory.fromCode(x.category));
    return x.insideFreeWindow ? AutomationStrings.coachInWindow.tr(args: <String>[word]) : word;
  }

  static String _usd(int usdMicro) => '\$${TemplateLabels.usd(usdMicro)}';
}

class _Estimate {
  const _Estimate({required this.lines, required this.perPerson, required this.tip});

  final List<AppCoachCost> lines;
  final String perPerson;
  final String tip;
}
