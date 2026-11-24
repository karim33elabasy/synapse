import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/settings/domain/entities/messaging_rules.dart';

/// Settings › Messaging rules (specs/017 T031): the clinic's synced `messaging_settings` row on this PC. Saving
/// writes the row, which uploads through `merge_row` (`automation.manage`); the server refuses the cap and the
/// spend lines from a PC and writes the audit row of the emergency stop itself.
abstract class MessagingRulesRepo {
  /// The clinic's rules; null until its row has reached this PC.
  Stream<Either<Failure, MessagingRules?>> watch();

  /// Writes the quiet hours, the weekly limits and the test numbers.
  Future<Either<Failure, Unit>> save({required MessagingRules rules});

  /// **Stop all automatic messages** (with its reason) or back on.
  Future<Either<Failure, Unit>> setPaused({
    required String id,
    required bool paused,
    String? reason,
  });
}
