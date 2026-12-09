import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/files/clinic_storage.dart';

/// The online-only server calls of the money screens, made with the session of the member who is
/// working. Every method throws; the 10-second limit becomes "needs the internet".
abstract class BillingRemote {
  /// `set_role_money` (specs/005 research R15).
  Future<void> setRoleMoney({
    required String memberId,
    required String roleId,
    required Map<String, Object?> patch,
  });

  /// `decide_review_flag`: the owner's decision on a "To review" item.
  Future<void> decideReviewFlag({
    required String memberId,
    required String flagId,
    required String decision,
    String? reason,
    String? reversingEntity,
    String? reversingId,
  });

  /// Uploads the clinic logo to `clinic-brand/<org>/logo.<ext>` (replacing the old one); returns its path.
  Future<String> uploadLogo({
    required String memberId,
    required String orgId,
    required Uint8List bytes,
    required String ext,
  });

  /// The logo file at [path] in `clinic-brand`.
  Future<Uint8List> downloadLogo({required String memberId, required String path});
}

class SupabaseBillingRemote implements BillingRemote {
  const SupabaseBillingRemote({required this.pool});

  static const Duration timeout = Duration(seconds: 10);

  final MemberSessionPool pool;

  static final http.Client _http = http.Client();

  SupabaseClient _client(String memberId) {
    final SupabaseClient? c = pool.clientFor(memberId);
    if (c == null) {
      throw const NoActiveMemberException();
    }
    return c;
  }

  @override
  Future<void> setRoleMoney({
    required String memberId,
    required String roleId,
    required Map<String, Object?> patch,
  }) async {
    await _client(memberId)
        .rpc('set_role_money', params: <String, dynamic>{'p_role': roleId, 'p_patch': patch})
        .timeout(timeout);
  }

  @override
  Future<void> decideReviewFlag({
    required String memberId,
    required String flagId,
    required String decision,
    String? reason,
    String? reversingEntity,
    String? reversingId,
  }) async {
    await _client(memberId)
        .rpc(
          'decide_review_flag',
          params: <String, dynamic>{
            'p_id': flagId,
            'p_decision': decision,
            'p_reason': reason,
            'p_reversing_entity': reversingEntity,
            'p_reversing_id': reversingId,
          },
        )
        .timeout(timeout);
  }

  @override
  Future<String> uploadLogo({
    required String memberId,
    required String orgId,
    required Uint8List bytes,
    required String ext,
  }) async {
    // The clinic's files are on R2 (owner rule); the logo is replaced in place and counts towards the quota.
    final String path = '$orgId/logo.${ext == 'png' ? 'png' : 'jpg'}';
    await _storage(memberId).put(path, bytes);
    return path;
  }

  @override
  Future<Uint8List> downloadLogo({required String memberId, required String path}) async {
    final Uint8List? onR2 = await _storage(memberId).get(path);
    if (onR2 != null) {
      return onR2;
    }
    // A logo saved before the move to R2: still read from the old bucket (read-only there now).
    return _client(memberId).storage.from('clinic-brand').download(path).timeout(timeout);
  }

  ClinicStorage _storage(String memberId) {
    final SupabaseClient c = _client(memberId);
    return R2ClinicStorage(
      client: _http,
      token: () => c.auth.currentSession?.accessToken,
      timeout: timeout * 3,
    );
  }
}
