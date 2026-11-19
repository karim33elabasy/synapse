import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/setup/domain/clinic_identity.dart';
import 'package:synapse/features/setup/domain/clinic_kind.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';

abstract class SetupRepo {
  Stream<Either<Failure, SetupStatus>> watch();

  /// What exists on the practice copy now (patients, bookings, tickets, calls, visits, payments).
  Stream<Either<Failure, PracticeCounts>> watchPracticeCounts();

  /// "Skip for now" on this PC (true), or bringing the bar back (false).
  Future<Either<Failure, Unit>> setDismissed(bool dismissed);

  /// Remembers the page of the guide this person is on (this PC).
  Future<Either<Failure, Unit>> setPage(SetupPage page);

  /// The answer to "What kind of clinic is this?" (clinic-wide; waits on this PC when offline).
  Future<Either<Failure, Unit>> setKind(ClinicKind kind);

  /// The recommended setting of [page] was accepted with Next (clinic-wide; waits when offline).
  Future<Either<Failure, Unit>> accept(SetupPage page);

  /// The guide is finished ("Start for real" or "Finish without practice"). Works offline.
  Future<Either<Failure, Unit>> finish();

  /// Saves the clinic identity page (online: `set_clinic_rules`).
  Future<Either<Failure, Unit>> saveIdentity(ClinicIdentity identity);
}
