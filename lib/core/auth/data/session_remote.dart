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

  /// `set_my_pin` with the member's own session.
  Future<void> setPin({required String memberId, required String pinHash});

  /// `my_pin_hash` with the member's own session: their PIN hash and its `pin_set_at` (both null
  /// when they have none). The only way a PIN hash leaves the server (review D item 9).
  Future<({String? hash, String? setAt})> myPinHash({required String memberId, Duration? timeout});

  /// The member's own new password, then `clear_must_change_password`.
  Future<void> changePassword({required String memberId, required String newPassword});

  /// `revoke_member_device`: this member's enrolment on the PC is closed on the server.
  Future<void> revokeDevice({required String memberId, required String deviceId});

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
                'id, org_id, role_id, display_name, sign_in_name, pin_set_at, must_change_password, '
                'is_active, gender, locale, doctor_id, assists_doctor_id, is_system, permission_overrides',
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
          final ({String? hash, String? setAt}) pin = await _myPin(client);
          found = MemberModel.fromJson(<String, dynamic>{
            ...member,
            'pin_hash': pin.hash,
            'pin_set_at': pin.setAt ?? member['pin_set_at'],
          }, role);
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

  SupabaseClient _client(String memberId) {
    final SupabaseClient? client = pool.clientFor(memberId);
    if (client == null) {
      throw const NoActiveMemberException();
    }
    return client;
  }

  @override
  Future<void> setPin({required String memberId, required String pinHash}) async {
    await _client(memberId)
        .rpc('set_my_pin', params: <String, dynamic>{'p_pin_hash': pinHash})
        .timeout(timeout);
  }

  @override
  Future<({String? hash, String? setAt})> myPinHash({
    required String memberId,
    Duration? timeout,
  }) => _myPin(_client(memberId)).timeout(timeout ?? SupabaseSessionRemote.timeout);

  static Future<({String? hash, String? setAt})> _myPin(SupabaseClient client) async {
    final Object? rows = await client.rpc('my_pin_hash');
    final Object? row = rows is List && rows.isNotEmpty ? rows.first : null;
    if (row is! Map) {
      return (hash: null, setAt: null);
    }
    return (hash: row['pin_hash'] as String?, setAt: row['pin_set_at'] as String?);
  }

  @override
  Future<void> changePassword({required String memberId, required String newPassword}) async {
    final SupabaseClient client = _client(memberId);
    // Through `staff-sign-in` (review D item 9): it stores the password the way sign-in checks it.
    await client.functions
        .invoke(
          'staff-sign-in',
          body: <String, dynamic>{'action': 'change_password', 'new_password': newPassword},
        )
        .timeout(timeout);
    await client.rpc('clear_must_change_password').timeout(timeout);
  }

  @override
  Future<void> revokeDevice({required String memberId, required String deviceId}) async {
    await _client(memberId)
        .rpc('revoke_member_device', params: <String, dynamic>{'p_device_id': deviceId})
        .timeout(timeout);
  }

  @override
  Future<void> forget({required String memberId}) => pool.remove(memberId);
}
