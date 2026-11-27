import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException, SupabaseClient;
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/failure_mapper.dart';
import 'package:synapse/core/strings/setup_branches_strings.dart';
import 'package:synapse/features/setup/domain/branch_entities.dart';
import 'package:synapse/features/setup/domain/rules/branch_rules.dart';

/// `manage_branch` (contracts/server-contract.md), called with the session of the member who is
/// working. Throws: a server refusal becomes a [Failure] with a plain message key; no connection or
/// the 10-second limit becomes "needs the internet".
abstract class BranchRemote {
  Future<String> manage({required String memberId, required ManageBranchParams params});
}

class SupabaseBranchRemote implements BranchRemote {
  const SupabaseBranchRemote({required this.pool});

  static const Duration timeout = Duration(seconds: 10);

  final MemberSessionPool pool;

  @override
  Future<String> manage({required String memberId, required ManageBranchParams params}) async {
    final SupabaseClient? client = pool.clientFor(memberId);
    if (client == null) {
      throw const NoActiveMemberException();
    }
    try {
      final Object? id = await client
          .rpc('manage_branch', params: toParams(params))
          .timeout(timeout);
      final String branchId = id is String ? id : (params.branchId ?? '');
      final String? country = params.country;
      if (country != null && branchId.isNotEmpty) {
        await client
            .rpc(
              'set_branch_country',
              params: <String, dynamic>{
                'p_branch': branchId,
                'p_country': country.isEmpty ? null : country,
              },
            )
            .timeout(timeout);
      }
      return branchId;
    } on PostgrestException catch (e) {
      throw failureOf(e.message.trim(), detail: e.details);
    }
  }

  /// The RPC arguments. Edits send every field: an empty address or phone clears it.
  static Map<String, dynamic> toParams(ManageBranchParams p) => switch (p.action) {
    BranchAction.add || BranchAction.edit => <String, dynamic>{
      'p_action': p.action == BranchAction.add ? 'add' : 'edit',
      'p_branch': p.branchId,
      'p_name': p.name.trim(),
      'p_code': p.code.trim().toUpperCase(),
      'p_address': p.address.trim().isEmpty ? null : p.address.trim(),
      'p_phone': BranchRules.cleanPhone(p.phone.trim()).isEmpty
          ? null
          : BranchRules.cleanPhone(p.phone.trim()),
    },
    BranchAction.setActive => <String, dynamic>{
      'p_action': 'set_active',
      'p_branch': p.branchId,
      'p_active': p.active,
    },
  };

  /// Each `manage_branch` error key, as a failure the page can show.
  static Failure failureOf(String code, {Object? detail}) => switch (code) {
    'not_permitted' => const Failure(
      errorMessage: 'not_permitted',
      messageKey: SetupBranchesStrings.errNotPermitted,
    ),
    'invalid_input' => const Failure(
      errorMessage: 'invalid_input',
      messageKey: SetupBranchesStrings.errGeneric,
    ),
    'branch_code_taken' => const ValidationFailure(
      field: BranchRules.fieldCode,
      messageKey: SetupBranchesStrings.errCodeTaken,
    ),
    'branch_code_locked' => const ValidationFailure(
      field: BranchRules.fieldCode,
      messageKey: SetupBranchesStrings.lockedHint,
    ),
    'branch_limit' => BranchLimitFailure(limit: int.tryParse('${detail ?? ''}'.trim())),
    'last_active_branch' => const Failure(
      errorMessage: 'last_active_branch',
      messageKey: SetupBranchesStrings.errLastActive,
    ),
    _ => FailureMapper.fromServerCode(code),
  };
}
