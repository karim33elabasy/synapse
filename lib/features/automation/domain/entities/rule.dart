import 'package:equatable/equatable.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';

/// A rule's state (`rules.state`). Setting it to active asks the server to check it (`activate_rule`).
enum RuleState {
  draft('draft'),
  active('active'),
  paused('paused');

  const RuleState(this.code);

  final String code;

  static RuleState fromCode(String? code) =>
      values.firstWhere((RuleState s) => s.code == code, orElse: () => draft);
}

/// One action of a rule (`rules.actions[]`): its type and its parameters as stored (`tag_id`, `days`, `flow_id`,
/// `grade`, `item_id`, `stage`, `title_en`, `title_ar`, `role_id`, `member_id`, `text_en`, `text_ar`).
class RuleAction extends Equatable {
  const RuleAction({required this.type, this.params = const <String, Object?>{}});

  factory RuleAction.fromJson(Map<String, Object?> j) => RuleAction(
    type: '${j['type'] ?? ''}',
    params: <String, Object?>{
      for (final MapEntry<String, Object?> e in j.entries)
        if (e.key != 'type') e.key: e.value,
    },
  );

  final String type;
  final Map<String, Object?> params;

  /// A text parameter, or null when empty.
  String? text(String key) {
    final Object? v = params[key];
    final String s = v == null ? '' : '$v'.trim();
    return s.isEmpty ? null : s;
  }

  int? number(String key) {
    final Object? v = params[key];
    return v is num ? v.toInt() : int.tryParse('${v ?? ''}');
  }

  /// A copy with [key] set (null removes it).
  RuleAction withParam(String key, Object? value) => RuleAction(
    type: type,
    params: <String, Object?>{
      for (final MapEntry<String, Object?> e in params.entries)
        if (e.key != key) e.key: e.value,
      if (value != null && '$value'.trim().isNotEmpty) key: value,
    },
  );

  Map<String, Object?> toJson() => <String, Object?>{'type': type, ...params};

  @override
  List<Object?> get props => <Object?>[type, params];
}

/// A rule of the clinic (specs/017 data-model "rules"), as this PC has it.
class RuleEntity extends Equatable {
  const RuleEntity({
    required this.id,
    required this.key,
    required this.eventKey,
    this.nameEn,
    this.nameAr,
    this.descriptionEn,
    this.descriptionAr,
    this.owner = 'clinic',
    this.priority = 5,
    this.state = RuleState.draft,
    this.eventItemId,
    this.conditions = const <String, Object?>{'all': <Object?>[]},
    this.actions = const <RuleAction>[],
    this.activationProblem,
    this.fired30d = 0,
    this.lastFiredAt,
  });

  final String id;
  final String key;
  final String? nameEn;
  final String? nameAr;
  final String? descriptionEn;
  final String? descriptionAr;

  /// `clinic`, `synapse` or `system`: the clinic's rules run first.
  final String owner;
  final int priority;
  final RuleState state;
  final String eventKey;

  /// The service or diagnosis a treatment event must carry (null: any).
  final String? eventItemId;
  final Map<String, Object?> conditions;
  final List<RuleAction> actions;

  /// The server's refusal of an activation (`unknown_event`, `bad_conditions`, `bad_actions`).
  final String? activationProblem;
  final int fired30d;
  final DateTime? lastFiredAt;

  String nameIn(String lang) {
    final String en = nameEn?.trim() ?? '';
    final String ar = nameAr?.trim() ?? '';
    if (lang == 'ar' && ar.isNotEmpty) {
      return ar;
    }
    return en.isNotEmpty ? en : (ar.isNotEmpty ? ar : key);
  }

  @override
  List<Object?> get props => <Object?>[
    id,
    key,
    nameEn,
    nameAr,
    descriptionEn,
    descriptionAr,
    owner,
    priority,
    state,
    eventKey,
    eventItemId,
    conditions,
    actions,
    activationProblem,
    fired30d,
    lastFiredAt,
  ];
}

/// What a rule's actions and conditions can name, from this PC: tags, roles, members, flows (with their state),
/// services and diagnoses, and the quick-reply buttons of the clinic's messages (key → words).
class RuleOptions extends Equatable {
  const RuleOptions({
    this.tags = const <EditorOption>[],
    this.roles = const <EditorOption>[],
    this.members = const <EditorOption>[],
    this.flows = const <EditorOption>[],
    this.items = const <EditorOption>[],
    this.buttons = const <String, String>{},
  });

  final List<EditorOption> tags;
  final List<EditorOption> roles;
  final List<EditorOption> members;

  /// Every flow that is not archived; [EditorOption.detail] is its state.
  final List<EditorOption> flows;

  /// Services and diagnoses; [EditorOption.detail] is `service` or `diagnosis`.
  final List<EditorOption> items;
  final Map<String, String> buttons;

  @override
  List<Object?> get props => <Object?>[tags, roles, members, flows, items, buttons];
}

/// "How many would this affect?" and the coach's "who would enter" (`rule_preview_conditions`, `flow_preview`):
/// who matches now (a flow: who is inside now), the last 30 days, and their WhatsApp states and permission.
class EntryPreview extends Equatable {
  const EntryPreview({
    required this.last30,
    this.now,
    this.confirmed = 0,
    this.unknown = 0,
    this.none = 0,
    this.noPermission = 0,
  });

  factory EntryPreview.fromJson(Map<String, Object?> j, {String nowKey = 'now'}) {
    int n(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
    final Object? w = j['whatsapp'];
    final Map<Object?, Object?> wa = w is Map ? w : const <Object?, Object?>{};
    return EntryPreview(
      now: j[nowKey] == null ? null : n(j[nowKey]),
      last30: n(j['last_30']),
      confirmed: n(wa['confirmed']),
      unknown: n(wa['unknown']),
      none: n(wa['none']),
      noPermission: n(wa['no_permission']),
    );
  }

  final int? now;
  final int last30;
  final int confirmed;
  final int unknown;
  final int none;
  final int noPermission;

  @override
  List<Object?> get props => <Object?>[now, last30, confirmed, unknown, none, noPermission];
}

/// The answer of entering a selection by hand (`engine_enter_many`).
class EnterManyResult extends Equatable {
  const EnterManyResult({this.entered = 0, this.waiting = 0, this.skipped = 0});

  final int entered;

  /// Over the flow's daily limit: they enter on the next night.
  final int waiting;
  final int skipped;

  @override
  List<Object?> get props => <Object?>[entered, waiting, skipped];
}

/// A bell note of a rule or a flow step (`events` "engine_notify") for this member or their role.
class EngineNote extends Equatable {
  const EngineNote({
    required this.id,
    required this.at,
    this.contactId,
    this.textEn,
    this.textAr,
    this.fromEn,
    this.fromAr,
  });

  final String id;
  final DateTime at;
  final String? contactId;
  final String? textEn;
  final String? textAr;

  /// The rule's or the flow's name.
  final String? fromEn;
  final String? fromAr;

  String? textIn(String lang) => lang == 'ar' ? (textAr ?? textEn) : (textEn ?? textAr);

  String fromIn(String lang) => (lang == 'ar' ? (fromAr ?? fromEn) : (fromEn ?? fromAr)) ?? '';

  @override
  List<Object?> get props => <Object?>[id, at, contactId, textEn, textAr, fromEn, fromAr];
}
