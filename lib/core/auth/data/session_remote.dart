import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import 'package:synapse/core/auth/data/auth_constants.dart';
import 'package:synapse/core/auth/data/member_model.dart';
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/failure/failure.dart';

/// The server calls the sign-in flow needs. Every method throws.
abstract class SessionRemote {
  /// Signs in with the sign-in name's internal address, keeps the session under the member's
  /// id and returns the member with the role's permissions.
  Future<MemberModel> signIn({required String signInName, required String password});

  /// Enrols the member on a registered PC.
  Future<void> enroll({required String memberId, required String deviceId});

  /// Forgets the saved session of [memberId].
  Future<void> forget({required String memberId});
}

class SupabaseSessionRemote implements SessionRemote {
  const SupabaseSessionRemote({required this.pool});

  static const Duration timeout = Duration(seconds: 10);

  final MemberSessionPool pool;

  @override
  Future<MemberModel> signIn({required String signInName, required String password}) async {
    final String name = signInName.trim().toLowerCase();
    MemberModel? found;
    await pool
        .signInAs(AuthConstants.emailForSignInName(name), password, (SupabaseClient client) async {
          final Map<String, dynamic>? member = await client
              .from('members')
              .select(
                'id, role_id, display_name, sign_in_name, pin_hash, must_change_password, is_active',
              )
              .eq('sign_in_name', name)
              .maybeSingle();
          // Row security hides a disabled member's own row: no row means a disabled account.
          if (member == null || member['is_active'] == false) {
            throw const AccountDisabledException();
          }
          final Map<String, dynamic> role = await client
              .from('roles')
              .select('key, permissions')
              .eq('id', member['role_id'] as String)
              .single();
          found = MemberModel.fromJson(member, role);
          return member['id'] as String;
        })
        .timeout(timeout);
    return found!;
  }

  @override
  Future<void> enroll({required String memberId, required String deviceId}) async {
    final SupabaseClient? client = pool.clientFor(memberId);
    if (client == null) {
      throw const NoActiveMemberException();
    }
    await client
        .rpc('enroll_member_device', params: <String, dynamic>{'p_device_id': deviceId})
        .timeout(timeout);
  }

  @override
  Future<void> forget({required String memberId}) => pool.remove(memberId);
}
