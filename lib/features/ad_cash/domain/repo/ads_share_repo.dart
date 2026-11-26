import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';

/// A patient's "Share with Meta" switch (specs/023 US1): on by default; when the owner turns it off, nothing more is
/// sent to Meta for that person. Read and written on this PC; the change uploads through `merge_contact`'s own route
/// (reports.money_ads, who and when, audit).
abstract class AdsShareRepo {
  /// The switch of [contactId]; again whenever it changes. True until the owner turns it off.
  Stream<Either<Failure, bool>> watch(String contactId);

  /// Writes the switch offline.
  Future<Either<Failure, Unit>> set({required String contactId, required bool on});
}
