import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/failure/failure.dart';

/// The online Growth calls (specs/019 research R6, "heavy reports"), made with the working member's session.
/// Every method throws; the 10-second limit becomes "needs the internet". The server checks the permissions again
/// (`growth_earned`: reports.money_ads; `growth_report`: reports.growth, money keys only for reports.money_ads).
abstract class GrowthRemote {
  Future<Map<String, dynamic>> earned({
    required String memberId,
    required String orgId,
    required DateTime from,
    required DateTime to,
    String? branchId,
    bool withPeople = false,
  });

  Future<Map<String, dynamic>> report({
    required String memberId,
    required String orgId,
    required DateTime from,
    required DateTime to,
    required List<String> sections,
    String? branchId,
  });
}

class SupabaseGrowthRemote implements GrowthRemote {
  const SupabaseGrowthRemote({required this.pool});

  static const Duration timeout = Duration(seconds: 10);

  final MemberSessionPool pool;

  SupabaseClient _client(String memberId) {
    final SupabaseClient? client = pool.clientFor(memberId);
    if (client == null) {
      throw const NoActiveMemberException();
    }
    return client;
  }

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static Map<String, dynamic> _map(Object? data) =>
      data is Map<String, dynamic> ? data : <String, dynamic>{};

  @override
  Future<Map<String, dynamic>> earned({
    required String memberId,
    required String orgId,
    required DateTime from,
    required DateTime to,
    String? branchId,
    bool withPeople = false,
  }) async {
    final Object? data = await _client(memberId)
        .rpc(
          'growth_earned',
          params: <String, dynamic>{
            'p_org': orgId,
            'p_from': _day(from),
            'p_to': _day(to),
            'p_branch': branchId,
            'p_people': withPeople,
          },
        )
        .timeout(timeout);
    return _map(data);
  }

  @override
  Future<Map<String, dynamic>> report({
    required String memberId,
    required String orgId,
    required DateTime from,
    required DateTime to,
    required List<String> sections,
    String? branchId,
  }) async {
    final Object? data = await _client(memberId)
        .rpc(
          'growth_report',
          params: <String, dynamic>{
            'p_org': orgId,
            'p_from': _day(from),
            'p_to': _day(to),
            'p_branch': branchId,
            'p_sections': sections,
          },
        )
        .timeout(timeout);
    return _map(data);
  }
}
