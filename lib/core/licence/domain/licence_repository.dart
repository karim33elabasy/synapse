import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/domain/entities/licence_contact.dart';
import 'package:synapse/core/licence/domain/entities/licence_period.dart';
import 'package:synapse/core/licence/domain/trusted_clock.dart';

/// Reads the licence rows and the renewal contact, and keeps the small device-only notes the
/// licence needs (the trusted clock, the offline marker, who has been reminded).
abstract interface class LicenceRepository {
  /// Every `subscriptions` row of the clinic, live.
  Stream<Either<Failure, List<LicencePeriod>>> watchPeriods();

  /// The renewal contact, live. A missing or unreadable row gives [LicenceContact.builtIn].
  Stream<Either<Failure, LicenceContact>> watchContact();

  /// The clock values kept on this PC.
  LicenceClockStore get clockStore;

  /// The first clinic day (date-only, UTC midnight) on which offline days went past the limit.
  Future<Either<Failure, DateTime?>> readOfflineOverDay();
  Future<Either<Failure, Unit>> writeOfflineOverDay(DateTime? day);

  /// When [memberId] was last reminded that the licence is ending (a clinic day), if ever.
  Future<Either<Failure, DateTime?>> readReminded(String memberId);
  Future<Either<Failure, Unit>> writeReminded(String memberId, DateTime day);
}
