import 'package:dartz/dartz.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/guide/data/guide_datasource.dart';
import 'package:synapse/features/guide/data/help_remote.dart';
import 'package:synapse/features/guide/domain/flow_def.dart';
import 'package:synapse/features/guide/domain/guide_facts.dart';
import 'package:synapse/features/guide/domain/guide_repo.dart';
import 'package:synapse/features/guide/domain/guide_settings.dart';
import 'package:synapse/features/guide/domain/help_state.dart';

class GuideRepoImpl with RepoExecutor implements GuideRepo {
  GuideRepoImpl({
    required this.local,
    required this.remote,
    required this.identity,
    required this.clock,
    Future<String> Function()? readFlows,
  }) : _readFlows = readFlows ?? (() => rootBundle.loadString('assets/guide/flows.json'));

  final LocalGuideDatasource local;
  final HelpRemote remote;
  final CurrentIdentity identity;
  final ClockService clock;
  final Future<String> Function() _readFlows;
  FlowDefs? _flows;

  @override
  Future<Either<Failure, FlowDefs>> loadFlows() =>
      execute<FlowDefs>(() async => _flows ??= FlowDefs.parse(await _readFlows()));

  @override
  Stream<Either<Failure, Map<String, GuideMark>>> watchMarks() => executeStream(local.watchMarks);

  @override
  Future<Either<Failure, Unit>> mark(MarkStepParams p) => execute<Unit>(() async {
    if (p.undo) {
      await local.unmark(p.flow, p.step, p.subjectId);
    } else {
      await local.mark(
        flow: p.flow,
        step: p.step,
        subjectKind: p.subjectKind,
        subjectId: p.subjectId,
        skipped: p.skipped,
      );
    }
    return unit;
  });

  @override
  Stream<Either<Failure, GuideSettings>> watchSettings() => executeStream(local.watchSettings);

  @override
  Stream<Either<Failure, Set<String>>> watchOthersPermissions() =>
      executeStream(local.watchOthersPermissions);

  @override
  Stream<Either<Failure, HelpState>> watchHelp() => executeStream(local.watchHelp);

  @override
  Future<Either<Failure, Unit>> setHelp(String? mode) => execute<Unit>(() async {
    // Shown at once on this PC; the server copy follows when it can be reached.
    await local.setPendingHelp(mode);
    await _sendPending();
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> noteHelpDay() => execute<Unit>(() async {
    await _sendPending();
    final DateTime now = clock.now().toLocal();
    final String day =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    if ((await local.sentDays()).contains(day)) {
      return unit;
    }
    try {
      await remote.noteDay(memberId: identity.memberId, day: day);
      await local.addSentDay(day);
    } on Object {
      // Offline: tried again at the next sign-in or the next start.
    }
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> helpNoteShown() => execute<Unit>(() async {
    await local.noteShown();
    return unit;
  });

  Future<void> _sendPending() async {
    final String? pending = await local.pendingHelp();
    if (pending == null) {
      return;
    }
    try {
      await remote.setMode(memberId: identity.memberId, mode: pending == 'auto' ? null : pending);
      await local.clearPendingHelp();
    } on Object {
      // Kept until the server can be reached.
    }
  }
}
