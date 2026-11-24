import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException, SupabaseClient;
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/features/automation/domain/entities/preset.dart';
import 'package:synapse/features/automation/domain/failures/automation_failures.dart';
import 'package:synapse/features/automation/domain/params/preset_params.dart';

/// The presets library through the Edge Function `platform-admin` (specs/017 server contract), made with the
/// working member's own session: only a clinic's hidden Synapse team member is let through, for that clinic.
/// Every method throws; no connection or a 30-second wait reads as [NeedsInternetException].
abstract class PresetsRemote {
  Future<List<Preset>> list({required String memberId, required String orgId});

  Future<PresetPreview> preview({
    required String memberId,
    required String orgId,
    required String presetId,
  });

  Future<PresetApplied> apply({
    required String memberId,
    required String orgId,
    required String presetId,
  });

  Future<int> saveFromFlow({
    required String memberId,
    required String orgId,
    required SavePresetParams params,
  });
}

class SupabasePresetsRemote implements PresetsRemote {
  const SupabasePresetsRemote({required this.pool});

  static const Duration timeout = Duration(seconds: 30);
  static const String function = 'platform-admin';

  final MemberSessionPool pool;

  /// The server's refusal codes in plain words.
  static String keyOf(String code) => switch (code) {
    'invalid_value' || 'invalid_input' => AutomationStrings.presetsErrInvalid,
    'not_found' => AutomationStrings.presetsErrNotFound,
    'key_taken' => AutomationStrings.presetsErrKeyTaken,
    _ => AutomationStrings.msgErrServer,
  };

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
      final String c = code is String ? code : 'server_error';
      throw AutomationRemoteFailure(code: c, messageKey: keyOf(c));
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

  Future<Map<String, dynamic>> _invoke(String memberId, Map<String, Object?> body) async {
    final SupabaseClient? c = pool.clientFor(memberId);
    if (c == null) {
      throw const NoActiveMemberException();
    }
    try {
      final dynamic data = (await c.functions.invoke(function, body: body).timeout(timeout)).data;
      return data is Map<String, dynamic> ? data : <String, dynamic>{};
    } on Object catch (e) {
      _rethrow(e);
    }
  }

  @override
  Future<List<Preset>> list({required String memberId, required String orgId}) async {
    final Map<String, dynamic> r = await _invoke(memberId, <String, Object?>{
      'action': 'preset_list',
      'org_id': orgId,
    });
    return ((r['presets'] as List<dynamic>?) ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .map(Preset.fromJson)
        .toList();
  }

  @override
  Future<PresetPreview> preview({
    required String memberId,
    required String orgId,
    required String presetId,
  }) async {
    final Map<String, dynamic> r = await _invoke(memberId, <String, Object?>{
      'action': 'preset_get',
      'org_id': orgId,
      'preset_id': presetId,
    });
    return PresetPreview.fromJson((r['preset'] as Map<String, dynamic>?) ?? <String, dynamic>{});
  }

  @override
  Future<PresetApplied> apply({
    required String memberId,
    required String orgId,
    required String presetId,
  }) async {
    final Map<String, dynamic> r = await _invoke(memberId, <String, Object?>{
      'action': 'preset_apply',
      'org_id': orgId,
      'preset_id': presetId,
    });
    return PresetApplied.fromJson((r['applied'] as Map<String, dynamic>?) ?? <String, dynamic>{});
  }

  @override
  Future<int> saveFromFlow({
    required String memberId,
    required String orgId,
    required SavePresetParams params,
  }) async {
    final Map<String, dynamic> r = await _invoke(memberId, <String, Object?>{
      'action': 'preset_save',
      'org_id': orgId,
      'flow_id': params.flowId,
      'key': params.key.trim(),
      if (params.nameEn.trim().isNotEmpty) 'name_en': params.nameEn.trim(),
      if (params.nameAr.trim().isNotEmpty) 'name_ar': params.nameAr.trim(),
    });
    final Object? p = r['preset'];
    return p is Map && p['version'] is num ? (p['version'] as num).toInt() : 1;
  }
}
