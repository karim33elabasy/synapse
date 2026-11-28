import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/settings/domain/entities/messages_settings.dart';
import 'package:synapse/features/settings/domain/failures/messages_failures.dart';
import 'package:synapse/features/settings/domain/params/messages_params.dart';

/// Settings › Messages (specs/016 T019).
abstract class MessagesSettingsRepo {
  /// The clinic's WhatsApp connection; null when there is none on this PC yet.
  Stream<Either<Failure, MessagesConnection?>> watchConnection();

  /// The member's own "Tell me about new messages" switch (this PC). On when never chosen.
  Stream<Either<Failure, bool>> watchNotices(String memberId);

  /// Saves both limits on this PC; they reach the clinic with the next upload (`merge_row`,
  /// `settings.clinic`). Refuses a value outside its range.
  Future<Either<Failure, Unit>> saveLimits({required SaveMessageLimitsParams params});

  Future<Either<Failure, Unit>> setNotices({required SetMessageNoticesParams params});

  /// `wa-send` `test` and `refresh_health` with the working member's session (online). Until the
  /// server has them, they answer [NotAvailableYetFailure].
  Future<Either<Failure, Unit>> sendTest({required SendTestMessageParams params});

  Future<Either<Failure, Unit>> refreshHealth({required String connectionId});

  /// The clinic's Messenger and Instagram connections (synced).
  Stream<Either<Failure, List<MetaChannel>>> watchMeta();

  /// "Connect Facebook & Instagram" (online, `settings.clinic`): [MetaRefusedFailure] names the
  /// missing permission; [MetaNeedsAdsFailure] when no Meta key is stored yet.
  Future<Either<Failure, Unit>> connectMeta();
}
