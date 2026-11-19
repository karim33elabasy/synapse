import 'package:equatable/equatable.dart';
import 'package:synapse/features/desk/domain/do_now.dart';

/// Where a step stands for the member looking at it (specs/013 data-model "State of a step").
enum GuideStepState { todo, done, skipped, askRole }

/// What a card is about: the patient's ticket, the cash day, an absence, an attention item.
class GuideSubject extends Equatable {
  const GuideSubject({
    required this.id,
    required this.since,
    this.branchId,
    this.values = const <String, String>{},
    this.contactId,
    this.doctorId,
    this.appointmentId,
    this.ticketId,
    this.items = const <DoNowItem>[],
    this.urgent = false,
    this.amountMinor,
    this.count,
  });

  final String id;
  final DateTime since;
  final String? branchId;

  /// Named values shown in texts (`patient`, `doctor`, `ticket_no`, `amount`, `count`…).
  final Map<String, String> values;
  final String? contactId;
  final String? doctorId;
  final String? appointmentId;
  final String? ticketId;

  /// The desk items behind the subject (an attention line, or an absence's decide and call lines).
  final List<DoNowItem> items;
  final bool urgent;
  final int? amountMinor;
  final int? count;

  DoNowItem? itemOf(DoNowKind kind) {
    for (final DoNowItem i in items) {
      if (i.kind == kind) {
        return i;
      }
    }
    return null;
  }

  @override
  List<Object?> get props => <Object?>[
    id,
    since,
    branchId,
    values,
    contactId,
    doctorId,
    appointmentId,
    ticketId,
    items,
    urgent,
    amountMinor,
    count,
  ];
}

/// One step as the member sees it.
class GuideStep extends Equatable {
  const GuideStep({
    required this.key,
    required this.textKey,
    required this.args,
    required this.hintKey,
    required this.action,
    required this.state,
    this.required = false,
    this.manual = false,
    this.role,
  });

  final String key;
  final String textKey;
  final List<String> args;
  final String hintKey;
  final String action;
  final GuideStepState state;
  final bool required;

  /// Ticked by a person ("Confirm the phone number"): its button also ticks it.
  final bool manual;

  /// For [GuideStepState.askRole]: the permission whose holder can do it.
  final String? role;

  bool get open => state == GuideStepState.todo;

  @override
  List<Object?> get props => <Object?>[
    key,
    textKey,
    args,
    hintKey,
    action,
    state,
    required,
    manual,
    role,
  ];
}

/// One entry of "Next steps": a flow's card for a subject, or a single attention line.
class GuideCard extends Equatable {
  const GuideCard({
    required this.flow,
    required this.subject,
    required this.titleKey,
    required this.titleArgs,
    required this.steps,
    required this.urgency,
    this.groupCount = 1,
  });

  final String flow;
  final GuideSubject subject;
  final String titleKey;
  final List<String> titleArgs;
  final List<GuideStep> steps;

  /// 0 an urgent patient, 1 money and clashes … 5 information (FR-014).
  final int urgency;

  /// Long waits of one doctor shown as one line: how many patients it stands for.
  final int groupCount;

  String get id => '$flow:${subject.id}';

  /// An attention line: one desk item, shown with the desk's own row and button.
  DoNowItem? get item =>
      subject.items.length == 1 && steps.length == 1 && steps.first.action == 'attention'
      ? subject.items.first
      : null;

  int get done => steps.where((GuideStep s) => !s.open && s.state != GuideStepState.askRole).length;

  int get shown => steps.length;

  /// The step to do now (the first open one), if any.
  GuideStep? get next {
    for (final GuideStep s in steps) {
      if (s.open) {
        return s;
      }
    }
    return null;
  }

  @override
  List<Object?> get props => <Object?>[
    flow,
    subject,
    titleKey,
    titleArgs,
    steps,
    urgency,
    groupCount,
  ];
}
