import 'package:equatable/equatable.dart';
import 'package:synapse/features/automation/domain/entities/flow.dart';
import 'package:synapse/features/automation/domain/entities/flow_coach_data.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';
import 'package:synapse/features/automation/domain/rules/flow_graph.dart';

/// Something a step can name (a tag, a role, another flow, a person) with its words in both languages.
class EditorOption extends Equatable {
  const EditorOption({required this.id, required this.nameEn, this.nameAr, this.detail});

  final String id;
  final String nameEn;
  final String? nameAr;

  /// A second line (a person's phone, a flow's state).
  final String? detail;

  String nameIn(String lang) =>
      lang == 'ar' && (nameAr?.trim().isNotEmpty ?? false) ? nameAr!.trim() : nameEn;

  @override
  List<Object?> get props => <Object?>[id, nameEn, nameAr, detail];
}

/// Everything the flow editor reads from this PC: the flow, its versions, the steps of the version it edits, what
/// the steps can name, and what the coach needs (connection, limits, the rules that start it, other flows' links).
class FlowEditorData extends Equatable {
  const FlowEditorData({
    required this.flow,
    this.versions = const <FlowVersionEntity>[],
    this.graph = const FlowGraph(),
    this.templates = const <MessageTemplateEntity>[],
    this.archivedTemplates = const <MessageTemplateEntity>[],
    this.tags = const <EditorOption>[],
    this.roles = const <EditorOption>[],
    this.flows = const <EditorOption>[],
    this.connected = false,
    this.weeklyCap = 4,
    this.freeWindowHours = 72,
    this.testNumbers = const <String>[],
    this.startEvents = const <String>[],
    this.gotoGraph = const <String, Set<String>>{},
    this.liveGraph = const FlowGraph(),
    this.olderId,
    this.olderGraph = const FlowGraph(),
    this.coach = const FlowCoachData(),
  });

  final FlowEntity flow;
  final List<FlowVersionEntity> versions;

  /// The steps of [FlowEntity.editVersionId] (empty for a new flow).
  final FlowGraph graph;
  final List<MessageTemplateEntity> templates;

  /// Archived templates: never offered in the pickers, still read by the coach (a step may name one that a newer
  /// approved version replaced, which the server then sends instead).
  final List<MessageTemplateEntity> archivedTemplates;
  final List<EditorOption> tags;
  final List<EditorOption> roles;

  /// The clinic's other flows (for "Go to flow").
  final List<EditorOption> flows;
  final bool connected;
  final int weeklyCap;
  final int freeWindowHours;
  final List<String> testNumbers;
  final List<String> startEvents;
  final Map<String, Set<String>> gotoGraph;

  /// The steps of the live version (where "Move people" sends them).
  final FlowGraph liveGraph;

  /// The older version with the most people inside, and its steps (null when nobody waits on an older version).
  final String? olderId;
  final FlowGraph olderGraph;

  /// Prices and the flow's numbers for the coach's estimate and suggestions.
  final FlowCoachData coach;

  FlowVersionEntity? versionById(String? id) {
    for (final FlowVersionEntity v in versions) {
      if (v.id == id) {
        return v;
      }
    }
    return null;
  }

  @override
  List<Object?> get props => <Object?>[
    flow,
    versions,
    graph,
    templates,
    archivedTemplates,
    tags,
    roles,
    flows,
    connected,
    weeklyCap,
    freeWindowHours,
    testNumbers,
    startEvents,
    gotoGraph,
    liveGraph,
    olderId,
    olderGraph,
    coach,
  ];
}
