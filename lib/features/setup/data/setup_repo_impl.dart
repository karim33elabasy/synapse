import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/core/region/clinic_rules_repo.dart';
import 'package:synapse/features/setup/data/setup_datasource.dart';
import 'package:synapse/features/setup/domain/clinic_identity.dart';
import 'package:synapse/features/setup/domain/clinic_kind.dart';
import 'package:synapse/features/setup/domain/setup_repo.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';

/// The setup guide's progress. Clinic-wide values go to `set_clinic_rules` (`setup` key); when
/// the server cannot be reached they wait on this PC (`setup_pending`) and are sent on the next
/// save or the next time the guide is watched.
class SetupRepoImpl with RepoExecutor implements SetupRepo {
  SetupRepoImpl({required this.datasource, required this.clinicRules, required this.addressLang});

  final LocalSetupDatasource datasource;
  final ClinicRulesRepo clinicRules;

  /// The language the address is typed in (the app's language when saving).
  final String Function() addressLang;

  bool _flushing = false;
  bool _legacyMoved = false;

  @override
  Stream<Either<Failure, SetupStatus>> watch() {
    unawaited(_flush());
    return executeStream(datasource.watch);
  }

  @override
  Stream<Either<Failure, PracticeCounts>> watchPracticeCounts() =>
      executeStream(datasource.watchPracticeCounts);

  @override
  Future<Either<Failure, Unit>> setDismissed(bool dismissed) => execute(() async {
    await datasource.setDismissed(dismissed);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> setPage(SetupPage page) => execute(() async {
    await datasource.setPage(page);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> setKind(ClinicKind kind) =>
      _saveSetup(<String, dynamic>{'kind': kind.wire});

  @override
  Future<Either<Failure, Unit>> accept(SetupPage page) => _saveSetup(<String, dynamic>{
    'accepted': <String>[page.wire],
  });

  @override
  Future<Either<Failure, Unit>> finish() => _saveSetup(<String, dynamic>{'finished': true});

  @override
  Future<Either<Failure, Unit>> saveIdentity(ClinicIdentity identity) =>
      clinicRules.saveClinicRules(patch: identity.toPatch(addressLang: addressLang()));

  /// Saves on the server, or keeps the patch on this PC when the server cannot be reached. Only a
  /// refusal (not allowed, bad value) is returned as a failure.
  Future<Either<Failure, Unit>> _saveSetup(Map<String, dynamic> patch) async {
    final Either<Failure, Unit> r = await clinicRules.saveClinicRules(
      patch: <String, dynamic>{'setup': patch},
    );
    if (r.isRight()) {
      unawaited(_flush());
      return r;
    }
    final Failure? f = r.fold((Failure f) => f, (_) => null);
    if (f is NotAllowedFailure || f is ValidationFailure || f is LicenceReadOnlyFailure) {
      return r;
    }
    return execute(() async {
      await datasource.addPending(patch);
      return unit;
    });
  }

  /// Sends the patch waiting on this PC (and, once, the steps the earlier guide kept on the PC).
  Future<void> _flush() async {
    if (_flushing) {
      return;
    }
    _flushing = true;
    try {
      if (!_legacyMoved) {
        _legacyMoved = true;
        final List<String> legacy = await datasource.takeLegacyConfirmed();
        if (legacy.isNotEmpty) {
          await datasource.addPending(<String, dynamic>{'accepted': legacy});
        }
      }
      final Map<String, dynamic> pending = await datasource.pending();
      if (pending.isEmpty) {
        return;
      }
      final Map<String, dynamic> patch = <String, dynamic>{
        if (pending['kind'] != null) 'kind': pending['kind'],
        if (pending['accepted'] is List && (pending['accepted'] as List<dynamic>).isNotEmpty)
          'accepted': pending['accepted'],
        if (pending['finished'] == true) 'finished': true,
      };
      if (patch.isEmpty) {
        await datasource.clearPending();
        return;
      }
      final Either<Failure, Unit> r = await clinicRules.saveClinicRules(
        patch: <String, dynamic>{'setup': patch},
      );
      final bool refused = r.fold(
        (Failure f) => f is NotAllowedFailure || f is ValidationFailure,
        (_) => false,
      );
      if (r.isRight() || refused) {
        // A refused patch would be refused again: drop it rather than retry forever.
        await datasource.clearPending();
      }
    } on Object {
      // Left waiting; tried again on the next save or watch.
    } finally {
      _flushing = false;
    }
  }
}
