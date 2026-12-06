import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart' show FunctionResponse, SupabaseClient;
import 'package:synapse/core/app_gate/domain/install_source.dart';

/// Asks the Edge Function `app-lease` for a signed lease, with the session of a member signed in on this PC.
class AppGateRemote {
  const AppGateRemote({required this.client});

  /// A client holding a member's session, or null when nobody on this PC has one.
  final Future<SupabaseClient?> Function() client;

  /// The lease as received (its signature is checked by the caller). Throws when offline or refused.
  Future<String> fetchLease({
    required String deviceId,
    required String version,
    required String platform,
    InstallEvidence install = InstallEvidence.unknown,
  }) async {
    final SupabaseClient? c = await client();
    if (c == null) {
      throw StateError('no_session');
    }
    final FunctionResponse res = await c.functions.invoke(
      'app-lease',
      body: <String, String>{
        'device_id': deviceId,
        'version': version,
        'platform': platform,
        ...install.toBody(),
      },
    );
    final Object? data = res.data is String ? jsonDecode(res.data as String) : res.data;
    if (data is! Map || data['lease'] is! Map) {
      throw const FormatException('no_lease');
    }
    return jsonEncode(data['lease']);
  }
}
