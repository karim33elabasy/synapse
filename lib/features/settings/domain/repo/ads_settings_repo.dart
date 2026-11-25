import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/settings/domain/entities/ads_settings.dart';

/// Settings › Ads (specs/018 T016): the connection's state and names on this PC, and the owner's "Send outcomes to
/// Meta" switch. Connecting, reconnecting and test mode belong to the Synapse team's console.
abstract class AdsSettingsRepo {
  /// The clinic's ad settings; null until the row has reached this PC.
  Stream<Either<Failure, AdsSettings?>> watch();

  /// Writes the switch offline; it uploads through `merge_row` (reports.money_ads).
  Future<Either<Failure, Unit>> setSendOutcomes({required String id, required bool on});
}
