import 'package:equatable/equatable.dart';

/// Care or sales (decision 3): care always goes before sales.
enum FlowKind {
  care('care'),
  sales('sales');

  const FlowKind(this.code);

  final String code;

  static FlowKind fromCode(Object? code) => code == 'care' ? care : sales;
}

/// `flows.state`.
enum FlowState {
  draft('draft'),
  active('active'),
  paused('paused'),
  archived('archived');

  const FlowState(this.code);

  final String code;

  static FlowState fromCode(Object? code) => switch (code) {
    'active' => active,
    'paused' => paused,
    'archived' => archived,
    _ => draft,
  };
}

/// `flows.report_group` (specs/019 FR-024): where the flow's results count in the Growth reports. Reminders and
/// care never count in "Synapse earned you". A run keeps the group it entered with.
enum FlowReportGroup {
  newLeads('new_leads'),
  bringBack('bring_back'),
  nextTreatment('next_treatment'),
  care('care');

  const FlowReportGroup(this.code);

  final String code;

  static FlowReportGroup fromCode(Object? code) => switch (code) {
    'new_leads' => newLeads,
    'bring_back' => bringBack,
    'next_treatment' => nextTreatment,
    _ => care,
  };
}

/// `flows.reentry`: whether a person may enter the same flow again.
enum FlowReentry {
  never('never'),
  afterDays('after_days'),
  always('always');

  const FlowReentry(this.code);

  final String code;

  static FlowReentry fromCode(Object? code) => switch (code) {
    'after_days' => afterDays,
    'always' => always,
    _ => never,
  };
}

/// One flow with the numbers its list row shows (specs/017 ui-contract "Flows list").
class FlowEntity extends Equatable {
  const FlowEntity({
    required this.id,
    required this.key,
    this.nameEn,
    this.nameAr,
    this.descriptionEn,
    this.descriptionAr,
    this.kind = FlowKind.sales,
    this.priority = 5,
    this.state = FlowState.draft,
    this.currentVersionId,
    this.draftVersionId,
    this.currentVersionNo,
    this.draftVersionNo,
    this.reentry = FlowReentry.never,
    this.reentryDays,
    this.dailyEntryCap = 200,
    this.replyStops = true,
    this.goalEvent,
    this.activationProblem,
    this.insideNow = 0,
    this.entered30 = 0,
    this.booked30 = 0,
    this.cost30UsdMicro = 0,
    this.templateProblem = false,
    this.reportGroup = FlowReportGroup.care,
  });

  final String id;
  final String key;
  final String? nameEn;
  final String? nameAr;
  final String? descriptionEn;
  final String? descriptionAr;
  final FlowKind kind;

  /// 1–10, default 5; between two flows of the same kind the higher one wins.
  final int priority;
  final FlowState state;
  final String? currentVersionId;
  final String? draftVersionId;
  final int? currentVersionNo;
  final int? draftVersionNo;
  final FlowReentry reentry;
  final int? reentryDays;
  final int dailyEntryCap;

  /// A free-text reply (or "Talk to someone") hands the person to reception; button presses never do.
  final bool replyStops;
  final String? goalEvent;

  /// The server's refusal of the last activation (problem codes, comma separated).
  final String? activationProblem;
  final int insideNow;
  final int entered30;
  final int booked30;
  final int cost30UsdMicro;

  /// A message of the live version was rejected, paused or disabled by Meta.
  final bool templateProblem;

  /// The Growth reports' group (specs/019); suggested by the server from the first rule, editable.
  final FlowReportGroup reportGroup;

  bool get hasProblem => activationProblem != null || templateProblem;

  /// The version the editor opens: the draft when there is one, else the live one.
  String? get editVersionId => draftVersionId ?? currentVersionId;

  /// The problem codes of [activationProblem].
  List<String> get problemCodes => <String>[
    for (final String c in (activationProblem ?? '').split(','))
      if (c.trim().isNotEmpty) c.trim(),
  ];

  String nameIn(String lang) {
    final String? first = lang == 'ar' ? nameAr : nameEn;
    final String? second = lang == 'ar' ? nameEn : nameAr;
    return (first?.trim().isNotEmpty ?? false) ? first!.trim() : (second?.trim() ?? key);
  }

  @override
  List<Object?> get props => <Object?>[
    id,
    key,
    nameEn,
    nameAr,
    descriptionEn,
    descriptionAr,
    kind,
    priority,
    state,
    currentVersionId,
    draftVersionId,
    currentVersionNo,
    draftVersionNo,
    reentry,
    reentryDays,
    dailyEntryCap,
    replyStops,
    goalEvent,
    activationProblem,
    insideNow,
    entered30,
    booked30,
    cost30UsdMicro,
    templateProblem,
    reportGroup,
  ];
}

/// A version of a flow and how many people are inside it now.
class FlowVersionEntity extends Equatable {
  const FlowVersionEntity({
    required this.id,
    required this.number,
    this.published = false,
    this.peopleInside = 0,
    this.runsEver = 0,
  });

  final String id;
  final int number;
  final bool published;
  final int peopleInside;

  /// Any run (a test too) has used it: it can no longer change (a new version is made instead).
  final int runsEver;

  bool get frozen => published || runsEver > 0;

  @override
  List<Object?> get props => <Object?>[id, number, published, peopleInside, runsEver];
}
