import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart'
    show FunctionException, PostgrestException, SupabaseClient;
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/automation/domain/failures/automation_failures.dart';

/// The online part of flows and rules, with the working member's own session: `wa-templates test_flow` and the
/// database functions the server contract gives members (`engine_enter`, `engine_enter_many`, `engine_stop_run`,
/// `engine_stop_test`, `migrate_runs`, `flow_preview`, `rule_preview_conditions`, `backfill_count`). Every method throws; no connection or a 20-second wait reads as [NeedsInternetException].
abstract class FlowsRemote {
  Future<String> testFlow({
    required String memberId,
    required String flowId,
    required String versionId,
    required String contactId,
  });

  Future<void> stopTest({required String memberId, required String runId});

  /// Returns `entered`, `waiting` (the flow's daily limit; the person enters tomorrow) or the skip reason.
  Future<String> enterFlow({
    required String memberId,
    required String flowId,
    required String contactId,
  });

  Future<void> stopRun({required String memberId, required String runId, required String reason});

  Future<int> migrateRuns({
    required String memberId,
    required String flowId,
    required String fromVersionId,
    required String toVersionId,
    required Map<String, String> map,
  });

  /// `engine_enter_many`: `{entered, waiting, skipped, reasons}`.
  Future<Map<String, Object?>> enterMany({
    required String memberId,
    required String flowId,
    required List<String> contactIds,
    required String reason,
  });

  /// `flow_preview`: `{inside_now, last_30, whatsapp}`.
  Future<Map<String, Object?>> flowPreview({required String memberId, required String flowId});

  /// `rule_preview_conditions`: `{now, last_30, whatsapp}`.
  Future<Map<String, Object?>> rulePreview({
    required String memberId,
    required String orgId,
    required Map<String, Object?> conditions,
    String? ruleId,
  });

  /// `backfill_count`: patients who had the saved rule's service or diagnosis in the last [days] days.
  Future<int> backfillCount({required String memberId, required String ruleId, required int days});
}

class SupabaseFlowsRemote implements FlowsRemote {
  const SupabaseFlowsRemote({required this.pool});

  static const Duration timeout = Duration(seconds: 20);

  final MemberSessionPool pool;

  SupabaseClient _client(String memberId) {
    final SupabaseClient? c = pool.clientFor(memberId);
    if (c == null) {
      throw const NoActiveMemberException();
    }
    return c;
  }

  static Never _rethrow(Object e) {
    if (e is FunctionException) {
      if (e.status == 0) {
        throw const NeedsInternetException();
      }
      final Object? d = e.details;
      final Object? code = d is Map ? d['code'] : null;
      if (code == 'not_allowed' || e.status == 401 || e.status == 403) {
        throw const NotAllowedFailure();
      }
      throw AutomationRemoteFailure.of(code is String ? code : 'server_error');
    }
    if (e is PostgrestException) {
      final String code =
          RegExp('^[a-z_]+').firstMatch(e.message.trim())?.group(0) ?? 'server_error';
      if (code == 'not_allowed') {
        throw const NotAllowedFailure();
      }
      throw AutomationRemoteFailure.of(code);
    }
    final String type = e.runtimeType.toString();
    if (e is SocketException ||
        e is HttpException ||
        e is TimeoutException ||
        type == 'ClientException' ||
        type == 'HandshakeException' ||
        type == 'AuthRetryableFetchException') {
      throw const NeedsInternetException();
    }
    throw e;
  }

  Future<Object?> _rpc(String memberId, String fn, Map<String, Object?> params) async {
    try {
      return await _client(memberId).rpc<Object?>(fn, params: params).timeout(timeout);
    } on Object catch (e) {
      _rethrow(e);
    }
  }

  @override
  Future<String> testFlow({
    required String memberId,
    required String flowId,
    required String versionId,
    required String contactId,
  }) async {
    try {
      final dynamic data =
          (await _client(memberId).functions
                  .invoke(
                    'wa-templates',
                    body: <String, Object?>{
                      'action': 'test_flow',
                      'flow_id': flowId,
                      'version_id': versionId,
                      'contact_id': contactId,
                    },
                  )
                  .timeout(const Duration(seconds: 40)))
              .data;
      final Object? id = data is Map ? data['run_id'] : null;
      if (id is! String || id.isEmpty) {
        throw AutomationRemoteFailure.of('server_error');
      }
      return id;
    } on AutomationRemoteFailure {
      rethrow;
    } on Object catch (e) {
      _rethrow(e);
    }
  }

  @override
  Future<void> stopTest({required String memberId, required String runId}) =>
      _rpc(memberId, 'engine_stop_test', <String, Object?>{'p_run': runId});

  @override
  Future<String> enterFlow({
    required String memberId,
    required String flowId,
    required String contactId,
  }) async {
    final Object? r = await _rpc(memberId, 'engine_enter', <String, Object?>{
      'p_flow': flowId,
      'p_contact': contactId,
      'p_by': 'member',
      'p_ref': null,
      'p_subject': <String, Object?>{},
      'p_is_test': false,
    });
    if (r is Map && r['result'] == 'skipped') {
      return (r['reason'] as String?) ?? 'skipped';
    }
    return r is Map ? ((r['result'] as String?) ?? 'entered') : 'entered';
  }

  @override
  Future<void> stopRun({required String memberId, required String runId, required String reason}) =>
      _rpc(memberId, 'engine_stop_run', <String, Object?>{'p_run': runId, 'p_reason': reason});

  @override
  Future<int> migrateRuns({
    required String memberId,
    required String flowId,
    required String fromVersionId,
    required String toVersionId,
    required Map<String, String> map,
  }) async {
    final Object? n = await _rpc(memberId, 'migrate_runs', <String, Object?>{
      'p_flow': flowId,
      'p_from': fromVersionId,
      'p_to': toVersionId,
      'p_map': map,
    });
    return n is num ? n.toInt() : 0;
  }

  static Map<String, Object?> _map(Object? r) => r is Map
      ? <String, Object?>{for (final MapEntry<dynamic, dynamic> e in r.entries) '${e.key}': e.value}
      : <String, Object?>{};

  @override
  Future<Map<String, Object?>> enterMany({
    required String memberId,
    required String flowId,
    required List<String> contactIds,
    required String reason,
  }) async => _map(
    await _rpc(memberId, 'engine_enter_many', <String, Object?>{
      'p_flow': flowId,
      'p_contacts': contactIds,
      'p_reason': reason.trim().isEmpty ? null : reason.trim(),
    }),
  );

  @override
  Future<Map<String, Object?>> flowPreview({
    required String memberId,
    required String flowId,
  }) async => _map(await _rpc(memberId, 'flow_preview', <String, Object?>{'p_flow': flowId}));

  @override
  Future<Map<String, Object?>> rulePreview({
    required String memberId,
    required String orgId,
    required Map<String, Object?> conditions,
    String? ruleId,
  }) async => _map(
    await _rpc(memberId, 'rule_preview_conditions', <String, Object?>{
      'p_org': orgId,
      'p_conditions': conditions,
      'p_rule': ruleId,
    }),
  );

  @override
  Future<int> backfillCount({
    required String memberId,
    required String ruleId,
    required int days,
  }) async {
    final Object? n = await _rpc(memberId, 'backfill_count', <String, Object?>{
      'p_rule': ruleId,
      'p_days': days,
    });
    return n is num ? n.toInt() : int.parse('$n');
  }
}
