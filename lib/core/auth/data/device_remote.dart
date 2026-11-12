import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import 'package:synapse/core/auth/data/branch_model.dart';
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/failure/failure.dart';

/// What `register_device` returned.
class RegisteredDevice {
  const RegisteredDevice({
    required this.deviceId,
    required this.code,
    required this.orgId,
    required this.branchCode,
    this.orgName = '',
    this.branchName = '',
  });

  final String orgName;
  final String branchName;
  final String deviceId;
  final String code;
  final String orgId;
  final String branchCode;
}

/// The server calls the device flow needs, made with the member's own session.
/// Every method throws; the repo turns exceptions into failures.
abstract class DeviceRemote {
  Future<List<BranchModel>> fetchBranches({required String memberId});

  Future<RegisteredDevice> registerDevice({
    required String memberId,
    required String branchId,
    required String name,
    required String appVersion,
  });

  Future<void> enrollMember({required String memberId, required String deviceId});
}

class SupabaseDeviceRemote implements DeviceRemote {
  const SupabaseDeviceRemote({required this.pool});

  static const Duration timeout = Duration(seconds: 10);

  final MemberSessionPool pool;

  SupabaseClient _client(String memberId) {
    final SupabaseClient? c = pool.clientFor(memberId);
    if (c == null) {
      throw const NoActiveMemberException();
    }
    return c;
  }

  @override
  Future<List<BranchModel>> fetchBranches({required String memberId}) async {
    final List<Map<String, dynamic>> rows = await _client(memberId)
        .from('branches')
        .select('id, name, code')
        .eq('is_active', true)
        .order('name')
        .timeout(timeout);
    return rows.map(BranchModel.fromJson).toList();
  }

  @override
  Future<RegisteredDevice> registerDevice({
    required String memberId,
    required String branchId,
    required String name,
    required String appVersion,
  }) async {
    final dynamic result = await _client(memberId)
        .rpc(
          'register_device',
          params: <String, dynamic>{
            'p_branch_id': branchId,
            'p_name': name,
            'p_app_version': appVersion,
          },
        )
        .timeout(timeout);
    final Map<String, dynamic> row =
        (result is List ? result.first : result) as Map<String, dynamic>;
    final String orgId = row['org_id'] as String;
    final String branchCode = row['branch_code'] as String;
    // Names for the top bar before the first sync. Best effort: registration already happened.
    String orgName = '';
    String branchName = '';
    try {
      final SupabaseClient client = _client(memberId);
      final Map<String, dynamic> org = await client
          .from('organizations')
          .select('name')
          .eq('id', orgId)
          .single()
          .timeout(timeout);
      orgName = org['name'] as String;
      final Map<String, dynamic> branch = await client
          .from('branches')
          .select('name')
          .eq('id', branchId)
          .single()
          .timeout(timeout);
      branchName = branch['name'] as String;
    } on Object {
      // The names are filled in from the synced tables later.
    }
    return RegisteredDevice(
      deviceId: row['device_id'] as String,
      code: row['code'] as String,
      orgId: orgId,
      branchCode: branchCode,
      orgName: orgName,
      branchName: branchName,
    );
  }

  @override
  Future<void> enrollMember({required String memberId, required String deviceId}) async {
    await _client(memberId)
        .rpc('enroll_member_device', params: <String, dynamic>{'p_device_id': deviceId})
        .timeout(timeout);
  }
}
