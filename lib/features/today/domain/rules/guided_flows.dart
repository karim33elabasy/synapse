import 'package:equatable/equatable.dart';
import 'package:synapse/core/strings/today_strings.dart';
import 'package:synapse/features/today/domain/entities/today_entities.dart';

/// What a step's button does.
enum GuidedAction { openFile, collect, openQueue, recordVisit, bookNext, openDay, closeDay, none }

enum GuidedFlowKind { arrived, left, start, end }

class GuidedStep extends Equatable {
  const GuidedStep({
    required this.id,
    required this.textKey,
    required this.args,
    required this.action,
    required this.done,
    this.contactId,
    this.appointmentId,
    this.doctorId,
    this.skippable = true,
  });

  /// `<flow>:<ticket>:<step>`: the key of the tick kept on this PC.
  final String id;
  final String textKey;
  final List<String> args;
  final GuidedAction action;
  final bool done;
  final String? contactId;
  final String? appointmentId;
  final String? doctorId;
  final bool skippable;

  @override
  List<Object?> get props => <Object?>[
    id,
    textKey,
    args,
    action,
    done,
    contactId,
    appointmentId,
    doctorId,
    skippable,
  ];
}

class GuidedFlow extends Equatable {
  const GuidedFlow({
    required this.id,
    required this.kind,
    required this.titleKey,
    required this.titleArgs,
    required this.steps,
  });

  final String id;
  final GuidedFlowKind kind;
  final String titleKey;
  final List<String> titleArgs;
  final List<GuidedStep> steps;

  bool get complete => steps.every((GuidedStep s) => s.done);

  GuidedStep? get next {
    for (final GuidedStep s in steps) {
      if (!s.done) {
        return s;
      }
    }
    return null;
  }

  @override
  List<Object?> get props => <Object?>[id, kind, titleKey, titleArgs, steps];
}

/// The two fixed guided flows of a visit plus start and end of day (specs/006 research R11). Pure: steps come from
/// live data, and a step is done when its condition holds or the receptionist ticked or skipped it.
abstract class GuidedFlows {
  /// How long after arriving a patient's flow stays on the panel.
  static const Duration arrivedWindow = Duration(hours: 2);

  static List<GuidedFlow> of({
    required TodayData data,
    required Set<String> ticked,
    required bool dayOpen,
    required DateTime now,
    required String Function(int minor) money,
  }) {
    final List<GuidedFlow> flows = <GuidedFlow>[];
    bool tick(String id) => ticked.contains(id);

    // Start of the day: nothing else can be taken without it.
    if (!dayOpen) {
      flows.add(
        GuidedFlow(
          id: 'start',
          kind: GuidedFlowKind.start,
          titleKey: TodayStrings.flowStart,
          titleArgs: const <String>[],
          steps: <GuidedStep>[
            GuidedStep(
              id: 'start::open',
              textKey: TodayStrings.stepOpenDay,
              args: const <String>[],
              action: GuidedAction.openDay,
              done: tick('start::open'),
              skippable: false,
            ),
          ],
        ),
      );
    }

    for (final TodayTicket t in data.tickets) {
      final bool recent =
          t.arrivedAt != null && now.toUtc().difference(t.arrivedAt!.toUtc()) <= arrivedWindow;
      if (recent && (t.status == 'waiting' || t.status == 'called' || t.status == 'in_room')) {
        final String p = 'arrived:${t.id}';
        flows.add(
          GuidedFlow(
            id: p,
            kind: GuidedFlowKind.arrived,
            titleKey: TodayStrings.flowArrived,
            titleArgs: <String>[t.patientName],
            steps: <GuidedStep>[
              GuidedStep(
                id: '$p:phone',
                textKey: TodayStrings.stepPhone,
                args: const <String>[],
                action: GuidedAction.openFile,
                done: tick('$p:phone'),
                contactId: t.contactId,
              ),
              GuidedStep(
                id: '$p:fee',
                textKey: TodayStrings.stepFee,
                args: <String>[money(t.owedMinor > 0 ? t.owedMinor : 0)],
                action: GuidedAction.collect,
                done: t.owedMinor <= 0 || tick('$p:fee'),
                contactId: t.contactId,
              ),
              GuidedStep(
                id: '$p:queue',
                textKey: TodayStrings.stepQueue,
                args: <String>['${t.ticketNo}', t.doctorName],
                action: GuidedAction.openQueue,
                done: t.status == 'in_room' || tick('$p:queue'),
                doctorId: t.doctorId,
              ),
            ],
          ),
        );
      }
      if (t.status == 'done') {
        final String p = 'left:${t.id}';
        final GuidedFlow flow = GuidedFlow(
          id: p,
          kind: GuidedFlowKind.left,
          titleKey: TodayStrings.flowLeft,
          titleArgs: <String>[t.patientName],
          steps: <GuidedStep>[
            GuidedStep(
              id: '$p:visit',
              textKey: TodayStrings.stepVisit,
              args: const <String>[],
              action: GuidedAction.recordVisit,
              done: t.hasVisit || tick('$p:visit'),
              contactId: t.contactId,
              appointmentId: t.appointmentId,
              doctorId: t.doctorId,
            ),
            GuidedStep(
              id: '$p:rest',
              textKey: TodayStrings.stepRest,
              args: <String>[money(t.owedMinor > 0 ? t.owedMinor : 0)],
              action: GuidedAction.collect,
              done: t.owedMinor <= 0 || tick('$p:rest'),
              contactId: t.contactId,
            ),
            GuidedStep(
              id: '$p:next',
              textKey: TodayStrings.stepNext,
              args: const <String>[],
              action: GuidedAction.bookNext,
              done: t.nextBooked || tick('$p:next'),
              contactId: t.contactId,
            ),
          ],
        );
        if (!flow.complete) {
          flows.add(flow);
        }
      }
    }

    // End of the day: after the last working period ends, with a day still open.
    final int? end = data.lastWorkingEndMinutes;
    if (dayOpen && end != null && data.nowMinutes >= end) {
      flows.add(
        GuidedFlow(
          id: 'end',
          kind: GuidedFlowKind.end,
          titleKey: TodayStrings.flowEnd,
          titleArgs: const <String>[],
          steps: <GuidedStep>[
            GuidedStep(
              id: 'end::waiting',
              textKey: TodayStrings.stepWaiting,
              args: <String>['${data.waitingTotal}'],
              action: GuidedAction.openQueue,
              done: data.waitingTotal == 0 || tick('end::waiting'),
            ),
            const GuidedStep(
              id: 'end::close',
              textKey: TodayStrings.stepCloseDay,
              args: <String>[],
              action: GuidedAction.closeDay,
              done: false,
              skippable: false,
            ),
          ],
        ),
      );
    }
    return flows.where((GuidedFlow f) => !f.complete).toList();
  }
}
