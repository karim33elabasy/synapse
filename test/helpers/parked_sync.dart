import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/sync/domain/entities/sync_issue_entity.dart';
import 'package:synapse/core/sync/domain/repo/sync_repo.dart';
import 'package:synapse/core/sync/domain/usecases/sync_usecases.dart';
import 'package:synapse/core/utils/services_locator.dart';

class _Repo implements SyncRepo {
  _Repo(this.items);

  final List<SyncIssueEntity> items;

  @override
  Stream<Either<Failure, List<SyncIssueEntity>>> watchIssues({bool openOnly = true}) =>
      Stream<Either<Failure, List<SyncIssueEntity>>>.value(
        Right<Failure, List<SyncIssueEntity>>(items),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class _Identity implements CurrentIdentity {
  @override
  dynamic noSuchMethod(Invocation invocation) => 'sara';
}

/// Registers the sync services with one change the server refused (parked) on each of [recordIds], so the
/// "Not saved" banner (`RecordNotSaved`) of a screen showing one of them appears. Call `getIt.reset` in tearDown.
void registerParkedChange(Set<String> recordIds) {
  final _Repo repo = _Repo(<SyncIssueEntity>[
    SyncIssueEntity(
      id: 'i1',
      kind: 'other',
      reasonCode: 'refused_by_server',
      serverCode: '42501',
      madeAt: null,
      attempts: 0,
      changes: <SyncIssueChange>[
        for (final String id in recordIds) SyncIssueChange(table: 't', op: 'PUT', recordId: id),
      ],
    ),
  ]);
  getIt.registerSingleton<WatchSyncIssuesUsecase>(WatchSyncIssuesUsecase(repo: repo));
  getIt.registerSingleton<RetrySyncIssueUsecase>(RetrySyncIssueUsecase(repo: repo));
  getIt.registerSingleton<DiscardSyncIssueUsecase>(DiscardSyncIssueUsecase(repo: repo));
  getIt.registerSingleton<DismissSyncIssuesUsecase>(DismissSyncIssuesUsecase(repo: repo));
  getIt.registerSingleton<CurrentIdentity>(_Identity());
}
