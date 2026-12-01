import 'dart:async';
import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/online_booking.dart';
import 'package:synapse/core/region/online_preset_remote.dart';
import 'package:synapse/core/region/policy_repository.dart';
import 'package:synapse/core/region/policy_resolver.dart';

/// One node of the Institution → Branch → Department → Doctor tree.
class PolicyNode extends Equatable {
  const PolicyNode({
    required this.level,
    required this.name,
    this.id,
    this.branchId,
    this.departmentId,
    this.parentKey,
    this.branchIds = const <String>[],
  });

  final PolicyLevel level;
  final String name;

  /// Branch, department or doctor id (null for the institution).
  final String? id;
  final String? branchId;
  final String? departmentId;

  /// The node this one hangs under (for the tree).
  final String? parentKey;

  /// A doctor's own branches; empty = the doctor works in every branch.
  final List<String> branchIds;

  String get key => '${level.wire}:${id ?? ''}';

  @override
  List<Object?> get props => <Object?>[
    level,
    name,
    id,
    branchId,
    departmentId,
    parentKey,
    branchIds.join(','),
  ];
}

class BookingPoliciesState extends Equatable {
  const BookingPoliciesState({
    this.loading = true,
    this.nodes = const <PolicyNode>[],
    this.rows = const <PolicyRow>[],
    this.selected,
    this.busy = false,
    this.failure,
    this.saved = 0,
    this.scoped = false,
    this.lastSpread = 0,
  });

  final bool loading;
  final List<PolicyNode> nodes;
  final List<PolicyRow> rows;
  final PolicyNode? selected;
  final bool busy;
  final Failure? failure;
  final int saved;

  /// The member's role covers only some branches (no institution or department level).
  final bool scoped;

  /// How many branches the last save set (0 = the last save was a single node).
  final int lastSpread;

  /// The branch nodes (targets of "Apply to other branches").
  List<PolicyNode> get branches =>
      nodes.where((PolicyNode n) => n.level == PolicyLevel.branch).toList();

  /// Settings in force at [n], and where each value comes from.
  BookingSettings settingsAt(PolicyNode n) {
    const PolicyResolver r = PolicyResolver();
    // Resolve with a probe doctor id that matches nothing below the node's own level.
    return r.resolve(
      rows: rows,
      branchId: n.level == PolicyLevel.branch ? n.id : n.branchId,
      doctorId: n.level == PolicyLevel.doctor ? (n.id ?? '') : '\u0000',
      departmentId: n.level == PolicyLevel.department ? n.id : n.departmentId,
    );
  }

  /// Settings [n] would have if it set nothing itself: what "Go back to following" leads to.
  BookingSettings settingsAbove(PolicyNode n) {
    const PolicyResolver r = PolicyResolver();
    return r.resolve(
      rows: rows.where((PolicyRow row) => !_at(row, n)).toList(),
      branchId: n.level == PolicyLevel.branch ? n.id : n.branchId,
      doctorId: n.level == PolicyLevel.doctor ? (n.id ?? '') : '\u0000',
      departmentId: n.level == PolicyLevel.department ? n.id : n.departmentId,
    );
  }

  /// The name of the node at [level] that [n] inherits from (its department or its branch).
  String? nameAbove(PolicyNode n, PolicyLevel level) {
    final String? id = switch (level) {
      PolicyLevel.branch => n.level == PolicyLevel.branch ? n.id : n.branchId,
      PolicyLevel.department => n.level == PolicyLevel.department ? n.id : n.departmentId,
      PolicyLevel.doctor => n.level == PolicyLevel.doctor ? n.id : null,
      PolicyLevel.institution => null,
    };
    if (id == null) {
      return null;
    }
    for (final PolicyNode x in nodes) {
      if (x.level == level && x.id == id) {
        return x.name;
      }
    }
    return null;
  }

  /// Does this node store its own value for [k]?
  bool overrides(PolicyNode n, PolicyKey k) => rows.any((PolicyRow r) => _at(r, n) && r.key == k);

  /// Lower nodes that store their own value for [k] (for apply-down "Choose").
  List<PolicyNode> overridingBelow(PolicyNode n, PolicyKey k) {
    return nodes.where((PolicyNode c) {
      if (!_isBelow(n, c)) {
        return false;
      }
      return rows.any((PolicyRow r) => _at(r, c) && r.key == k);
    }).toList();
  }

  /// The doctors [n] reaches ([n] itself for a doctor), for the online presets' fit check.
  List<PolicyNode> doctorsUnder(PolicyNode n) => n.level == PolicyLevel.doctor
      ? <PolicyNode>[n]
      : nodes.where((PolicyNode c) => c.level == PolicyLevel.doctor && _isBelow(n, c)).toList();

  String? rowIdFor(PolicyNode n, PolicyKey k) {
    for (final PolicyRow r in rows) {
      if (_at(r, n) && r.key == k) {
        return r.id;
      }
    }
    return null;
  }

  static bool _at(PolicyRow r, PolicyNode n) {
    if (r.level != n.level) {
      return false;
    }
    return switch (n.level) {
      PolicyLevel.institution => true,
      PolicyLevel.branch => r.branchId == n.id,
      // The tree edits the all-branches values; a doctor's or specialty's value for one branch is the
      // doctor's booking tab's.
      PolicyLevel.department => r.departmentId == n.id && r.branchId == null,
      PolicyLevel.doctor => r.doctorId == n.id && r.branchId == null,
    };
  }

  /// Is [c] under [up]? Matches the server's apply-down: a branch reaches its own doctors
  /// (and doctors of every branch) and the departments; a department reaches its doctors.
  static bool _isBelow(PolicyNode up, PolicyNode c) {
    return switch (up.level) {
      PolicyLevel.institution => c.level != PolicyLevel.institution,
      PolicyLevel.branch =>
        c.level == PolicyLevel.department ||
            (c.level == PolicyLevel.doctor && (c.branchIds.isEmpty || c.branchIds.contains(up.id))),
      PolicyLevel.department => c.level == PolicyLevel.doctor && c.departmentId == up.id,
      PolicyLevel.doctor => false,
    };
  }

  BookingPoliciesState copyWith({
    bool? loading,
    List<PolicyNode>? nodes,
    List<PolicyRow>? rows,
    PolicyNode? selected,
    bool? busy,
    Failure? failure,
    bool clearFailure = false,
    int? saved,
    bool? scoped,
    int? lastSpread,
  }) {
    return BookingPoliciesState(
      loading: loading ?? this.loading,
      nodes: nodes ?? this.nodes,
      rows: rows ?? this.rows,
      selected: selected ?? this.selected,
      busy: busy ?? this.busy,
      failure: clearFailure ? null : (failure ?? this.failure),
      saved: saved ?? this.saved,
      scoped: scoped ?? this.scoped,
      lastSpread: lastSpread ?? this.lastSpread,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    loading,
    nodes,
    rows.map((PolicyRow r) => '${r.id}${r.level}${r.key}${r.value}').join('|'),
    selected,
    busy,
    failure,
    saved,
    scoped,
    lastSpread,
  ];
}

/// Settings → Booking policies: the tree, the stored rows and the saves (online, `booking.settings`).
class BookingPoliciesCubit extends Cubit<BookingPoliciesState> {
  BookingPoliciesCubit({required this.repo, required this.db, this.branchScope, this.presets})
    : super(const BookingPoliciesState()) {
    _rowsSub = repo.watchRows().listen((List<PolicyRow> r) {
      if (!isClosed) {
        emit(state.copyWith(rows: r));
      }
    });
    _treeSub = db.watch(_treeSql).listen((List<DbRow> r) {
      if (!isClosed) {
        _onTree(r);
      }
    });
  }

  final PolicyRepository repo;
  final AppDatabase db;

  /// Applies an online-booking preset in one call; null leaves the preset cards inert.
  final OnlinePresetRemote? presets;

  /// Branch ids a branch manager may see; null = every branch.
  final List<String>? branchScope;

  StreamSubscription<dynamic>? _rowsSub;
  StreamSubscription<dynamic>? _treeSub;

  static final String _treeSql =
      "SELECT 'b' AS t, id, name, NULL AS department_id, NULL AS branch_ids FROM ${Tables.branches} "
      'WHERE is_active = 1 '
      "UNION ALL SELECT 'p', id, name, NULL, NULL FROM ${Tables.departments} WHERE deleted_at IS NULL "
      "UNION ALL SELECT 'd', id, name, department_id, branch_ids FROM ${Tables.doctors} "
      'WHERE deleted_at IS NULL AND is_active = 1 ORDER BY name';

  void _onTree(List<DbRow> rows) {
    final bool scoped = branchScope != null;
    // A scoped member cannot set the institution level, so the tree starts at their branches.
    final List<PolicyNode> nodes = <PolicyNode>[
      if (!scoped) const PolicyNode(level: PolicyLevel.institution, name: ''),
    ];
    final List<String> branchIds = <String>[];
    for (final DbRow r in rows) {
      if (r['t'] == 'b') {
        final String id = r['id']! as String;
        if (scoped && !branchScope!.contains(id)) {
          continue;
        }
        branchIds.add(id);
        nodes.add(
          PolicyNode(
            level: PolicyLevel.branch,
            name: (r['name'] as String?) ?? '',
            id: id,
            branchId: id,
            parentKey: scoped ? null : 'institution:',
          ),
        );
      }
    }
    if (!scoped) {
      for (final DbRow r in rows) {
        if (r['t'] == 'p') {
          final String id = r['id']! as String;
          nodes.add(
            PolicyNode(
              level: PolicyLevel.department,
              name: (r['name'] as String?) ?? '',
              id: id,
              departmentId: id,
              parentKey: 'institution:',
            ),
          );
        }
      }
    }
    for (final DbRow r in rows) {
      if (r['t'] != 'd') {
        continue;
      }
      final List<String> own = _ids(r['branch_ids']);
      // Scoped: only doctors who work in the member's branches and nowhere else.
      if (scoped && (own.isEmpty || !own.every(branchScope!.contains))) {
        continue;
      }
      final String? dep = r['department_id'] as String?;
      final String home = own.firstWhere(
        branchIds.contains,
        orElse: () => branchIds.isNotEmpty ? branchIds.first : '',
      );
      nodes.add(
        PolicyNode(
          level: PolicyLevel.doctor,
          name: (r['name'] as String?) ?? '',
          id: r['id']! as String,
          departmentId: dep,
          branchId: home.isEmpty ? null : home,
          branchIds: own,
          parentKey: scoped ? 'branch:$home' : (dep == null ? 'institution:' : 'department:$dep'),
        ),
      );
    }
    if (!scoped) {
      // Institution, the branches, then each department followed by its doctors, then the doctors
      // with no department: the tree reads in the order the levels win (doctor > department).
      final List<PolicyNode> ordered = <PolicyNode>[
        ...nodes.where(
          (PolicyNode n) => n.level != PolicyLevel.doctor && n.level != PolicyLevel.department,
        ),
      ];
      for (final PolicyNode dep in nodes.where(
        (PolicyNode n) => n.level == PolicyLevel.department,
      )) {
        ordered
          ..add(dep)
          ..addAll(nodes.where((PolicyNode n) => n.parentKey == dep.key));
      }
      // Doctors with no department (or one that is gone) come last.
      ordered.addAll(
        nodes.where((PolicyNode n) => n.level == PolicyLevel.doctor && !ordered.contains(n)),
      );
      nodes
        ..clear()
        ..addAll(ordered);
    }
    if (scoped) {
      // Each branch followed by its doctors.
      final List<PolicyNode> grouped = <PolicyNode>[];
      for (final PolicyNode br in nodes.where((PolicyNode n) => n.level == PolicyLevel.branch)) {
        grouped
          ..add(br)
          ..addAll(nodes.where((PolicyNode n) => n.parentKey == br.key));
      }
      nodes
        ..clear()
        ..addAll(grouped);
    }
    PolicyNode? sel = state.selected;
    if (sel == null || !nodes.contains(sel)) {
      sel = nodes.isEmpty ? null : nodes.first;
    }
    emit(state.copyWith(loading: false, nodes: nodes, selected: sel, scoped: scoped));
  }

  /// A doctor's `branch_ids` (a JSON array string, or null).
  static List<String> _ids(Object? raw) {
    if (raw is! String || raw.isEmpty) {
      return const <String>[];
    }
    try {
      final Object? v = jsonDecode(raw);
      return v is List ? v.whereType<String>().toList() : const <String>[];
    } on FormatException {
      return const <String>[];
    }
  }

  void select(PolicyNode n) => emit(state.copyWith(selected: n, clearFailure: true));

  Future<void> setValue(
    PolicyKey key,
    Object? value, {
    ApplyDown applyDown = ApplyDown.none,
    List<String>? applyIds,
  }) async {
    final PolicyNode? n = state.selected;
    if (n == null || state.busy) {
      return;
    }
    emit(state.copyWith(busy: true, clearFailure: true));
    final result = await repo.set(
      level: n.level,
      branchId: n.level == PolicyLevel.branch ? n.id : null,
      departmentId: n.level == PolicyLevel.department ? n.id : null,
      doctorId: n.level == PolicyLevel.doctor ? n.id : null,
      key: key,
      value: value,
      applyDown: applyDown,
      applyIds: applyIds,
    );
    if (isClosed) {
      return;
    }
    result.fold(
      (Failure f) => emit(state.copyWith(busy: false, failure: f)),
      (int _) => emit(state.copyWith(busy: false, saved: state.saved + 1, lastSpread: 0)),
    );
  }

  /// "Apply to other branches": sets [key] to [value] in each of [branchIds] at once.
  Future<void> setForBranches(List<String> branchIds, PolicyKey key, Object? value) async {
    if (branchIds.isEmpty || state.busy) {
      return;
    }
    emit(state.copyWith(busy: true, clearFailure: true));
    final List<String> ids = branchIds.toSet().toList();
    final result = await repo.setForBranches(branchIds: ids, key: key, value: value);
    if (isClosed) {
      return;
    }
    result.fold(
      (Failure f) => emit(state.copyWith(busy: false, failure: f)),
      (int _) => emit(state.copyWith(busy: false, saved: state.saved + 1, lastSpread: ids.length)),
    );
  }

  /// One online-booking preset at the selected node (specs/024 US8).
  Future<void> applyPreset(OnlinePreset preset) async {
    final PolicyNode? n = state.selected;
    final OnlinePresetRemote? remote = presets;
    if (n == null || remote == null || state.busy) {
      return;
    }
    emit(state.copyWith(busy: true, clearFailure: true));
    final result = await remote.apply(
      level: n.level,
      branchId: n.level == PolicyLevel.branch ? n.id : null,
      departmentId: n.level == PolicyLevel.department ? n.id : null,
      doctorId: n.level == PolicyLevel.doctor ? n.id : null,
      preset: preset,
    );
    if (isClosed) {
      return;
    }
    result.fold(
      (Failure f) => emit(state.copyWith(busy: false, failure: f)),
      (int _) => emit(state.copyWith(busy: false, saved: state.saved + 1, lastSpread: 0)),
    );
  }

  /// "Go back to following": removes this node's own value for [key].
  Future<void> follow(PolicyKey key) => setValue(key, null);

  @override
  Future<void> close() async {
    await _rowsSub?.cancel();
    await _treeSub?.cancel();
    return super.close();
  }
}
