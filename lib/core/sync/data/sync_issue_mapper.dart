import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/sync/data/upload_classifier.dart';
import 'package:synapse/core/sync/domain/entities/sync_issue_entity.dart';

/// Turns a row of the local `sync_issues` table into [SyncIssueEntity]: reads the parked change to say
/// what it was (table, action, the fields), and finds the patient, the amount and the day it is about.
abstract final class SyncIssueMapper {
  /// Columns that every write stamps; not worth showing as "what was being saved".
  static const Set<String> _stamps = <String>{
    'updated_at',
    'updated_by',
    'created_by',
    'device_id',
    'org_id',
    'deleted_at',
    'server_received_at',
  };

  static const List<String> _amountKeys = <String>[
    'amount_minor',
    'total_minor',
    'price_minor',
    'subtotal_minor',
    'paid_minor',
  ];

  static const List<String> _dateKeys = <String>['starts', 'date', 'due_on', 'day', 'at'];

  static const int _valueMax = 200;

  static SyncIssueEntity map(DbRow r) {
    final Map<String, dynamic> summary = _object(r['summary']);
    final List<SyncIssueChange> changes = _changes(r['entries']);
    final Map<String, String> main = changes.isEmpty
        ? const <String, String>{}
        : changes.first.fields;
    // The patient: the one named when the change was parked (patient rows), else the one the
    // change points at (an appointment's patient), read from the local patient list.
    final String? name = _text(summary['name']) ?? _text(r['contact_name']);
    final String? code = _text(summary['code']) ?? _text(r['contact_code']);
    return SyncIssueEntity(
      id: r['id']! as String,
      kind: (r['kind'] as String?) ?? 'other',
      reasonCode: (r['reason_code'] as String?) ?? SyncReasons.couldNotSend,
      serverCode: r['server_code'] as String?,
      madeAt: DateTime.tryParse((r['made_at'] as String?) ?? ''),
      attempts: (r['attempts'] as int?) ?? 0,
      patientCode: code,
      patientName: name,
      memberId: r['member_id'] as String?,
      memberName: r['member_name'] as String?,
      changes: changes,
      amountMinor: _amount(main),
      onDate: _firstOf(main, _dateKeys),
      repeats: (summary['repeats'] as int?) ?? 1,
      lastAt: DateTime.tryParse((summary['last_at'] as String?) ?? ''),
    );
  }

  static Map<String, dynamic> _object(Object? raw) {
    if (raw is! String || raw.isEmpty) {
      return <String, dynamic>{};
    }
    try {
      final Object? v = jsonDecode(raw);
      return v is Map<String, dynamic> ? v : <String, dynamic>{};
    } on Object {
      return <String, dynamic>{};
    }
  }

  static String? _text(Object? v) {
    if (v == null) {
      return null;
    }
    final String t = v.toString().trim();
    return t.isEmpty ? null : t;
  }

  static List<SyncIssueChange> _changes(Object? raw) {
    if (raw is! String || raw.isEmpty) {
      return const <SyncIssueChange>[];
    }
    try {
      final Object? list = jsonDecode(raw);
      if (list is! List) {
        return const <SyncIssueChange>[];
      }
      return <SyncIssueChange>[
        for (final Object? e in list)
          if (e is Map<String, dynamic>)
            SyncIssueChange(
              table: (e['table'] as String?) ?? '',
              op: ((e['op'] as String?) ?? 'PATCH').toUpperCase(),
              recordId: (e['id'] as String?) ?? '',
              fields: _fields(e['data']),
            ),
      ];
    } on Object {
      return const <SyncIssueChange>[];
    }
  }

  static Map<String, String> _fields(Object? data) {
    if (data is! Map) {
      return const <String, String>{};
    }
    final Map<String, String> out = <String, String>{};
    for (final MapEntry<dynamic, dynamic> e in data.entries) {
      final String key = e.key.toString();
      if (_stamps.contains(key) || e.value == null) {
        continue;
      }
      final Object v = e.value as Object;
      String text = v is String ? v : (v is num || v is bool ? '$v' : jsonEncode(v));
      if (text.length > _valueMax) {
        text = '${text.substring(0, _valueMax)}…';
      }
      out[key] = text;
    }
    return out;
  }

  static int? _amount(Map<String, String> f) {
    for (final String k in _amountKeys) {
      final num? n = num.tryParse(f[k] ?? '');
      if (n != null) {
        return n.round();
      }
    }
    return null;
  }

  static String? _firstOf(Map<String, String> f, List<String> keys) {
    for (final String k in keys) {
      final String? v = f[k];
      if (v != null && v.isNotEmpty) {
        return v;
      }
    }
    return null;
  }
}
