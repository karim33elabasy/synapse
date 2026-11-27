import 'package:dartz/dartz.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/auth/domain/validators/auth_validators.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/devices/domain/clinic_device.dart';
import 'package:synapse/features/devices/domain/devices_repo.dart';

/// `list_devices`, `rename_device`, `revoke_device` with the session of the member at work.
class DevicesRepoImpl with RepoExecutor implements DevicesRepo {
  const DevicesRepoImpl({required this.pool, required this.identity});

  static const Duration timeout = Duration(seconds: 10);

  final MemberSessionPool pool;
  final CurrentIdentity identity;

  SupabaseClient _client() {
    final SupabaseClient? c = pool.clientFor(identity.memberId);
    if (c == null) {
      throw const NoActiveMemberException();
    }
    return c;
  }

  @override
  Future<Either<Failure, List<ClinicDevice>>> list() => execute(() async {
    final Object? rows = await _client()
        .rpc<Object?>('list_devices', params: <String, dynamic>{'p_org': identity.orgId})
        .timeout(timeout);
    return <ClinicDevice>[
      if (rows is List)
        for (final Object? r in rows)
          if (r is Map<String, dynamic>) ClinicDevice.fromJson(r),
    ];
  });

  @override
  Future<Either<Failure, Unit>> rename({required String deviceId, required String name}) =>
      execute(() async {
        final ValidationFailure? invalid = AuthValidators.pcName(name);
        if (invalid != null) {
          throw invalid;
        }
        await _client()
            .rpc<Object?>(
              'rename_device',
              params: <String, dynamic>{'p_device': deviceId, 'p_name': name.trim()},
            )
            .timeout(timeout);
        return unit;
      });

  @override
  Future<Either<Failure, Unit>> remove({
    required String deviceId,
    required String reason,
    required RevokeMode mode,
  }) => execute(() async {
    if (reason.trim().length < 3) {
      throw const ValidationFailure(
        field: AuthFields.reason,
        messageKey: 'common.validation.reason_required',
      );
    }
    await _client()
        .rpc<Object?>(
          'revoke_device',
          params: <String, dynamic>{
            'p_device': deviceId,
            'p_reason': reason.trim(),
            'p_mode': mode.value,
          },
        )
        .timeout(timeout);
    return unit;
  });
}
