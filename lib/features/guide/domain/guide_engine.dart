import 'package:synapse/features/desk/domain/do_now.dart';
import 'package:synapse/features/guide/domain/flow_def.dart';
import 'package:synapse/features/guide/domain/guide_card.dart';
import 'package:synapse/features/guide/domain/guide_facts.dart';
import 'package:synapse/features/guide/domain/registry/guide_conditions.dart';
import 'package:synapse/features/guide/domain/registry/guide_triggers.dart';

/// The guided steps engine (specs/013 research R2): flows × facts → the cards of "Next steps".
/// Pure and synchronous; it runs on every change of the desk's live data.
abstract class GuideEngine {
  /// The most entries the list shows before "+n more" (FR-017).
  static const int cap = 30;

  static List<GuideCard> build(FlowDefs defs, GuideFacts f) {
    final List<GuideCard> out = <GuideCard>[];
    for (final FlowDef flow in defs.flows) {
      if (flow.canTurnOff && f.settings.flowOff(flow.key)) {
        continue;
      }
      // While practising, only the practice card guides (research R9).
      if (f.practice != null &&
          !(f.practice!.ended) &&
          flow.key != 'practice' &&
          !flow.key.startsWith('att_')) {
        continue;
      }
      for (final GuideSubject s in GuideTriggers.of(flow.trigger, f)) {
        final GuideCard? card = _card(flow, s, f);
        if (card != null) {
          out.add(card);
        }
      }
    }
    return order(_groupLongWaits(out));
  }

  static GuideCard? _card(FlowDef flow, GuideSubject s, GuideFacts f) {
    final List<GuideStep> steps = <GuideStep>[];
    for (final StepDef def in flow.steps) {
      final GuideStep? step = _step(flow, def, s, f);
      if (step != null) {
        steps.add(step);
      }
    }
    if (steps.isEmpty) {
      return null;
    }
    final bool finished = steps.every(
      (GuideStep x) => x.state == GuideStepState.done || x.state == GuideStepState.skipped,
    );
    if (finished) {
      return null;
    }
    return GuideCard(
      flow: flow.key,
      subject: s,
      titleKey: flow.titleKey,
      titleArgs: <String>[for (final String a in flow.titleArgs) s.values[a] ?? ''],
      steps: steps,
      urgency: s.urgent ? 0 : flow.urgency,
    );
  }

  static GuideStep? _step(FlowDef flow, StepDef def, GuideSubject s, GuideFacts f) {
    if (!def.required && f.settings.stepOff(flow.key, def.key)) {
      return null;
    }
    if (def.appliesWhen != null && !GuideConditions.applies(def.appliesWhen!, f, s)) {
      return null;
    }
    StepDef use = def;
    if (!f.access.can(def.needs)) {
      final StepDef? alt = def.alt;
      if (alt != null && f.access.can(alt.needs)) {
        use = alt;
      } else if (f.access.othersOnDuty.contains(def.needs)) {
        // Someone else on duty does it; this member is not shown the step.
        return null;
      } else {
        return GuideStep(
          key: def.key,
          textKey: def.textKey,
          args: _args(def, s),
          hintKey: def.hintKey,
          action: def.action,
          state: GuideConditions.done(def.condition, f, s)
              ? GuideStepState.done
              : GuideStepState.askRole,
          required: def.required,
          role: def.needs,
        );
      }
    }
    final GuideMark? mark = f.marks[GuideMark.keyOf(flow.key, use.key, s.id)];
    final GuideStepState state;
    if (!use.manual && GuideConditions.done(use.condition, f, s)) {
      state = GuideStepState.done;
    } else if (mark != null && !(mark.skipped && use.required)) {
      // A required step is never skipped: such a mark (refused by the server too) is ignored.
      state = mark.skipped ? GuideStepState.skipped : GuideStepState.done;
    } else if (use.manual && def != use && GuideConditions.done(def.condition, f, s)) {
      // The alternative ("send to the cashier") is done once the real step is (the fee is paid).
      state = GuideStepState.done;
    } else {
      state = GuideStepState.todo;
    }
    return GuideStep(
      key: use.key,
      textKey: use.textKey,
      args: _args(use, s),
      hintKey: use.hintKey,
      action: use.action,
      state: state,
      required: use.required,
      manual: use.manual,
    );
  }

  static List<String> _args(StepDef d, GuideSubject s) => <String>[
    for (final String a in d.args) s.values[a] ?? '',
  ];

  /// Long waits of one doctor become one line, standing for all of them (FR-017).
  static List<GuideCard> _groupLongWaits(List<GuideCard> cards) {
    final Map<String, int> byDoctor = <String, int>{};
    final Map<String, int> firstAt = <String, int>{};
    final List<GuideCard> out = <GuideCard>[];
    for (final GuideCard c in cards) {
      final DoNowItem? i = c.item;
      if (i != null && i.kind == DoNowKind.longWait && i.doctorId != null) {
        final String d = i.doctorId!;
        byDoctor[d] = (byDoctor[d] ?? 0) + 1;
        if (!firstAt.containsKey(d)) {
          firstAt[d] = out.length;
          out.add(c);
        } else {
          final int at = firstAt[d]!;
          // Keep the patient who has waited longest as the line's subject.
          if (c.subject.since.isBefore(out[at].subject.since)) {
            out[at] = c;
          }
        }
        continue;
      }
      out.add(c);
    }
    return <GuideCard>[
      for (final GuideCard c in out)
        if (c.item?.kind == DoNowKind.longWait && (byDoctor[c.item!.doctorId] ?? 1) > 1)
          GuideCard(
            flow: c.flow,
            subject: c.subject,
            titleKey: c.titleKey,
            titleArgs: c.titleArgs,
            steps: c.steps,
            urgency: c.urgency,
            groupCount: byDoctor[c.item!.doctorId]!,
          )
        else
          c,
    ];
  }

  /// Urgency first, then the desk's own rank for attention lines, then the oldest cause (FR-014).
  static List<GuideCard> order(List<GuideCard> cards) {
    final List<GuideCard> l = List<GuideCard>.of(cards);
    l.sort((GuideCard a, GuideCard b) {
      final int u = a.urgency.compareTo(b.urgency);
      if (u != 0) {
        return u;
      }
      final DoNowItem? ia = a.item;
      final DoNowItem? ib = b.item;
      if (ia != null && ib != null) {
        final int r = doNowOrder(ia, ib);
        if (r != 0) {
          return r;
        }
      }
      return a.subject.since.compareTo(b.subject.since);
    });
    return l;
  }
}
