import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/failure_mapper.dart';
import 'package:synapse/features/ad_cash/data/ads_manager_remote.dart';
import 'package:synapse/features/ad_cash/domain/entities/ads_manager.dart';
import 'package:synapse/features/ad_cash/domain/repo/ads_manager_repo.dart';

/// Maps the `meta-ads` clinic entry's answers to entities and its refusals to [AdsActionFailure] (specs/029).
class AdsManagerRepoImpl implements AdsManagerRepo {
  const AdsManagerRepoImpl({required this.remote, required this.identity});

  final AdsManagerRemote remote;
  final CurrentIdentity identity;

  static const Duration _long = Duration(seconds: 100);

  Future<Either<Failure, T>> _run<T>(
    String action,
    T Function(Map<String, dynamic> r) read, {
    Map<String, Object?> args = const <String, Object?>{},
    Duration? timeout,
  }) async {
    try {
      final Map<String, dynamic> r = await remote.call(
        memberId: identity.memberId,
        orgId: identity.orgId,
        action: action,
        args: args,
        timeout: timeout,
      );
      return Right<Failure, T>(read(r));
    } on NeedsInternetException {
      return Left<Failure, T>(const NeedsInternetFailure());
    } on ServerCodeException catch (e) {
      return Left<Failure, T>(
        e.code == 'not_allowed' ? const NotAllowedFailure() : AdsActionFailure(e.code),
      );
    } on Object catch (e, trace) {
      return Left<Failure, T>(FailureMapper.map(e, trace));
    }
  }

  static String _s(Object? v) => v is String ? v : (v == null ? '' : '$v');

  static int? _i(Object? v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('${v ?? ''}'));

  static List<Map<String, dynamic>> _list(Object? v) => <Map<String, dynamic>>[
    if (v is List)
      for (final Object? e in v)
        if (e is Map) e.cast<String, dynamic>(),
  ];

  static AvailableAdAccount account(Map<String, dynamic> a) => AvailableAdAccount(
    metaAccountId: _s(a['meta_account_id']),
    name: _s(a['name']),
    currency: _s(a['currency']),
    timezoneName: _s(a['timezone_name']),
    connected: a['connected'] == true,
    problem: a['problem'] is String ? a['problem'] as String : null,
  );

  static AdStructure structureOf(Map<String, dynamic> r) => AdStructure(
    sample: r['sample'] == true,
    canManage: r['can_manage'] != false,
    nodes: <AdNode>[
      for (final Map<String, dynamic> a in _list(r['accounts']))
        for (final Map<String, dynamic> n in _list(a['nodes']))
          AdNode(
            level: _s(n['level']),
            metaId: _s(n['meta_id']),
            parentMetaId: n['parent_meta_id'] is String ? n['parent_meta_id'] as String : null,
            name: _s(n['name']),
            status: _s(n['status']),
            effectiveStatus: _s(n['effective_status']),
            metaAccountId: _s(a['meta_account_id']),
            currency: _s(a['currency']),
            dailyBudgetMinor: _i(n['daily_budget_minor']),
            hasLifetimeBudget: n['has_lifetime_budget'] == true,
          ),
    ],
  );

  static AdsOverview overviewOf(Map<String, dynamic> r) {
    final Map<String, dynamic> c = r['connection'] is Map
        ? (r['connection'] as Map<Object?, Object?>).cast<String, dynamic>()
        : <String, dynamic>{};
    final Map<String, dynamic> s = r['lead_speed'] is Map
        ? (r['lead_speed'] as Map<Object?, Object?>).cast<String, dynamic>()
        : <String, dynamic>{};
    final String scopes = _s(c['token_scopes']);
    return AdsOverview(
      hasToken: c['has_token'] == true,
      mode: _s(c['mode']).isEmpty ? 'off' : _s(c['mode']),
      canManage: scopes.isEmpty || scopes.split(',').contains('ads_management'),
      hasPage: _s(c['page_id']).isNotEmpty,
      actionsLeft: _i(r['actions_left']) ?? 0,
      leadSpeed: AdLeadSpeed(
        leads: _i(s['leads']) ?? 0,
        waiting: _i(s['waiting']) ?? 0,
        answered: _i(s['answered']) ?? 0,
        medianMinutes: _i(s['median_minutes']),
        oldestWaitingAt: DateTime.tryParse(_s(s['oldest_waiting_at']))?.toUtc(),
      ),
      actions: <AdActionEntry>[
        for (final Map<String, dynamic> a in _list(r['actions']))
          AdActionEntry(
            action: _s(a['action']),
            level: _s(a['level']),
            name: _s(a['name']),
            state: _s(a['state']),
            at: DateTime.tryParse(_s(a['created_at']))?.toUtc() ?? DateTime.utc(2000),
            fromValue: a['from_value'] is String ? a['from_value'] as String : null,
            toValue: a['to_value'] is String ? a['to_value'] as String : null,
            memberName: a['member_name'] is String ? a['member_name'] as String : null,
            code: a['meta_code'] is String ? a['meta_code'] as String : null,
          ),
      ],
    );
  }

  @override
  Future<Either<Failure, AdsOverview>> overview() => _run('my_overview', overviewOf);

  @override
  Future<Either<Failure, AdAccountChoices>> accounts() => _run(
    'my_accounts',
    (Map<String, dynamic> r) => AdAccountChoices(
      accounts: _list(r['accounts']).map(account).toList(),
      canManage: r['can_manage'] == true,
      canEvents: r['can_events'] == true,
      canLeads: r['can_leads'] == true,
    ),
  );

  @override
  Future<Either<Failure, Unit>> connect(List<String> metaAccountIds) => _run(
    'my_connect',
    (_) => unit,
    args: <String, Object?>{'ad_account_ids': metaAccountIds},
    timeout: const Duration(seconds: 45),
  );

  @override
  Future<Either<Failure, Unit>> disconnect(String metaAccountId) =>
      _run('my_disconnect', (_) => unit, args: <String, Object?>{'ad_account_id': metaAccountId});

  @override
  Future<Either<Failure, AdStructure>> structure() =>
      _run('my_structure', structureOf, timeout: const Duration(seconds: 45));

  @override
  Future<Either<Failure, AdChangeResult>> setStatus({
    required String level,
    required String metaId,
    required bool on,
  }) => _run(
    'my_set_status',
    (Map<String, dynamic> r) => AdChangeResult(sample: r['sample'] == true),
    args: <String, Object?>{'level': level, 'meta_id': metaId, 'on': on},
  );

  @override
  Future<Either<Failure, AdChangeResult>> setDailyBudget({
    required String level,
    required String metaId,
    required int dailyBudgetMinor,
  }) => _run(
    'my_set_budget',
    (Map<String, dynamic> r) => AdChangeResult(sample: r['sample'] == true),
    args: <String, Object?>{
      'level': level,
      'meta_id': metaId,
      'daily_budget_minor': dailyBudgetMinor,
    },
  );

  @override
  Future<Either<Failure, Unit>> syncNow() => _run('my_sync', (_) => unit, timeout: _long);

  @override
  Future<Either<Failure, int>> syncLeads() => _run('my_leads_sync', (Map<String, dynamic> r) {
    if (r['code'] is String) {
      throw ServerCodeException(r['code'] as String);
    }
    return _i(r['made']) ?? 0;
  }, timeout: const Duration(seconds: 60));
}
