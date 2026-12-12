import 'package:supabase_flutter/supabase_flutter.dart'
    show FunctionException, FunctionResponse, SupabaseClient;
import 'package:synapse/core/auth/data/member_model.dart';
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/role_limits.dart';
import 'package:synapse/core/auth/domain/entities/team_clinic.dart';
import 'package:synapse/core/auth/domain/failures/team_failures.dart';
import 'package:synapse/core/failure/failure.dart';

/// The `team-enter` Edge Function (specs/016 US7). It needs no session: it is called with the app's
/// public key, like the other calls made before anyone is signed in. Every method throws.
abstract class TeamEnterRemote {
  Future<List<TeamClinic>> listClinics(TeamCredentials credentials);

  /// Enters [orgId]: the returned session is held by the pool in memory only, then the member and
  /// its role are read with it.
  Future<CurrentMember> enter(TeamCredentials credentials, String orgId);
}

class SupabaseTeamEnterRemote implements TeamEnterRemote {
  const SupabaseTeamEnterRemote({required this.pool});

  static const Duration timeout = Duration(seconds: 15);
  static const String function = 'team-enter';

  final MemberSessionPool pool;

  Future<Map<String, dynamic>> _call(Map<String, Object?> body) async {
    final FunctionResponse res;
    try {
      res = await pool.anonymousClient.functions.invoke(function, body: body).timeout(timeout);
    } on FunctionException catch (e) {
      throw failureOf(e.status, e.details);
    }
    final Object? data = res.data;
    if (data is! Map) {
      throw const ServerCodeException('server_error');
    }
    return Map<String, dynamic>.from(data);
  }

  /// The plain-words failure for a refusal of `team-enter` (`{code, left?, until?}`).
  static Failure failureOf(int status, Object? details) {
    final Map<dynamic, dynamic> body = details is Map ? details : const <dynamic, dynamic>{};
    switch (body['code']) {
      case 'wrong_passcode':
        final Object? left = body['left'];
        return TeamWrongPasscodeFailure(left: left is num ? left.toInt() : null);
      case 'locked':
        final Object? until = body['until'];
        return TeamLockedFailure(
          until: until is String ? DateTime.tryParse(until)?.toLocal() : null,
        );
      case 'not_found':
        return const NotFoundFailure();
    }
    return const Failure(errorMessage: 'team_enter', messageKey: 'errors.generic');
  }

  static Map<String, Object?> _body(String action, TeamCredentials c) => <String, Object?>{
    'action': action,
    'email': c.email.trim().toLowerCase(),
    'passcode': c.passcode,
  };

  @override
  Future<List<TeamClinic>> listClinics(TeamCredentials credentials) async {
    final Map<String, dynamic> data = await _call(_body('list_clinics', credentials));
    final Object? list = data['clinics'];
    return <TeamClinic>[
      if (list is List)
        for (final Object? c in list)
          if (c is Map && c['id'] is String)
            TeamClinic(id: c['id'] as String, name: (c['name'] as String?) ?? ''),
    ];
  }

  @override
  Future<CurrentMember> enter(TeamCredentials credentials, String orgId) async {
    final Map<String, dynamic> data = await _call(<String, Object?>{
      ..._body('enter_clinic', credentials),
      'org_id': orgId,
    });
    final String? memberId = data['member_id'] as String?;
    final String? access = data['access_token'] as String?;
    final String? refresh = data['refresh_token'] as String?;
    if (memberId == null || access == null || refresh == null) {
      throw const ServerCodeException('server_error');
    }
    final SupabaseClient client = await pool
        .adoptInMemory(memberId, accessToken: access, refreshToken: refresh)
        .timeout(timeout);
    try {
      final Map<String, dynamic> member = await client
          .from('members')
          .select(
            'id, org_id, role_id, display_name, sign_in_name, must_change_password, '
            'is_active, gender, locale, doctor_id, assists_doctor_id, is_system, permission_overrides',
          )
          .eq('id', memberId)
          .single()
          .timeout(timeout);
      final Map<String, dynamic> role = await client
          .from('roles')
          .select('key, permissions, limits')
          .eq('id', member['role_id'] as String)
          .single()
          .timeout(timeout);
      // The server made this member the hidden one; read it as such whatever the row says.
      final MemberModel model = MemberModel.fromJson(<String, dynamic>{
        ...member,
        'is_system': true,
      }, role);
      final Object? limits = role['limits'];
      return CurrentMember(
        memberId: model.id,
        displayName: model.displayName,
        roleKey: model.roleKey,
        permissions: model.permissions,
        limits: limits is Map
            ? RoleLimits.fromJson(Map<String, dynamic>.from(limits))
            : const RoleLimits(),
        doctorId: model.doctorId,
        assistsDoctorId: model.assistsDoctorId,
        isSystem: true,
      );
    } catch (_) {
      await pool.remove(memberId);
      rethrow;
    }
  }
}
