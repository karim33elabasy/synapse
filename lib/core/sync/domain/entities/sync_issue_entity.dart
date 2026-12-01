import 'package:equatable/equatable.dart';

/// One record written in a change the clinic did not accept: which table, what was done to it and
/// the fields that were being saved (shown to a person on this PC only).
class SyncIssueChange extends Equatable {
  const SyncIssueChange({
    required this.table,
    required this.op,
    required this.recordId,
    this.fields = const <String, String>{},
  });

  /// The table's name (`appointments`, `payments`, ...).
  final String table;

  /// `PUT` (added), `PATCH` (changed) or `DELETE` (removed).
  final String op;
  final String recordId;

  /// Column name to the value that was being saved, as text.
  final Map<String, String> fields;

  @override
  List<Object?> get props => <Object?>[table, op, recordId, fields];
}

/// One change the clinic could not accept, kept on this PC ("Needs attention").
class SyncIssueEntity extends Equatable {
  const SyncIssueEntity({
    required this.id,
    required this.kind,
    required this.reasonCode,
    required this.madeAt,
    required this.attempts,
    this.patientCode,
    this.patientName,
    this.memberId,
    this.memberName,
    this.serverCode,
    this.changes = const <SyncIssueChange>[],
    this.amountMinor,
    this.onDate,
    this.repeats = 1,
    this.lastAt,
  });

  final String id;

  /// `contact_new`, `contact_change`, `event`, `audit` or `other`.
  final String kind;

  /// One of the reason codes in `SyncReasons`; each has its own words.
  final String reasonCode;

  /// The short code the clinic gave (`not_allowed`, `42501`, `device_revoked`), for support.
  final String? serverCode;
  final DateTime? madeAt;
  final int attempts;

  /// What it is about, kept on this PC only.
  final String? patientCode;
  final String? patientName;
  final String? memberId;
  final String? memberName;

  /// The records the change wrote, in order; empty for an item parked before they were kept.
  final List<SyncIssueChange> changes;

  /// An amount in the change (in minor units), when it has one.
  final int? amountMinor;

  /// The day or time the change is about (an appointment's start, a payment's day), as written.
  final String? onDate;

  /// How many times this same change was refused and parked again (kept as one item).
  final int repeats;

  /// When it was last refused again, when that is later than [madeAt].
  final DateTime? lastAt;

  bool get isNewPatient => kind == 'contact_new';

  SyncIssueChange? get first => changes.isEmpty ? null : changes.first;

  /// The main table of the change; the patient table for an item without kept records.
  String get table =>
      first?.table ??
      switch (kind) {
        'contact_new' || 'contact_change' => 'contacts',
        'event' => 'events',
        'audit' => 'audit_log',
        _ => '',
      };

  /// `PUT`, `PATCH` or `DELETE`; derived from the kind for an item without kept records.
  String get op => first?.op ?? (kind == 'contact_new' ? 'PUT' : 'PATCH');

  String? get recordId => first?.recordId;

  /// The latest time anything happened to this item.
  DateTime? get latestAt => lastAt ?? madeAt;

  @override
  List<Object?> get props => <Object?>[
    id,
    kind,
    reasonCode,
    serverCode,
    madeAt,
    attempts,
    patientCode,
    patientName,
    memberId,
    memberName,
    changes,
    amountMinor,
    onDate,
    repeats,
    lastAt,
  ];
}

/// Items that say the same thing (same table, same action, same reason), shown as one row with a count.
class SyncIssueGroup extends Equatable {
  const SyncIssueGroup({required this.key, required this.issues});

  final String key;

  /// Newest first.
  final List<SyncIssueEntity> issues;

  SyncIssueEntity get latest => issues.first;

  List<String> get ids => <String>[for (final SyncIssueEntity i in issues) i.id];

  /// How many times the change was refused, counting each repeat of one item.
  int get count => issues.fold<int>(0, (int n, SyncIssueEntity i) => n + i.repeats);

  DateTime? get latestAt => latest.latestAt;

  /// The people who made them, without repeats, in order of first appearance.
  List<String> get memberNames => <String>[
    ...<String>{
      for (final SyncIssueEntity i in issues)
        if ((i.memberName ?? '').isNotEmpty) i.memberName!,
    },
  ];

  @override
  List<Object?> get props => <Object?>[key, issues];
}

/// Groups [items] by table, action, reason and the clinic's own code, newest group first. Pure.
List<SyncIssueGroup> groupSyncIssues(List<SyncIssueEntity> items) {
  final Map<String, List<SyncIssueEntity>> by = <String, List<SyncIssueEntity>>{};
  for (final SyncIssueEntity i in items) {
    final String key = '${i.table}|${i.op}|${i.reasonCode}|${i.serverCode ?? ''}';
    (by[key] ??= <SyncIssueEntity>[]).add(i);
  }
  int newest(SyncIssueEntity a, SyncIssueEntity b) {
    final DateTime? x = a.latestAt;
    final DateTime? y = b.latestAt;
    if (x == null || y == null) {
      return x == null && y == null ? a.id.compareTo(b.id) : (x == null ? 1 : -1);
    }
    final int c = y.compareTo(x);
    return c != 0 ? c : a.id.compareTo(b.id);
  }

  final List<SyncIssueGroup> groups = <SyncIssueGroup>[
    for (final MapEntry<String, List<SyncIssueEntity>> e in by.entries)
      SyncIssueGroup(key: e.key, issues: e.value..sort(newest)),
  ]..sort((SyncIssueGroup a, SyncIssueGroup b) => newest(a.latest, b.latest));
  return groups;
}
