import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/features/settings/data/messages_remote.dart';
import 'package:synapse/features/settings/data/messages_settings_datasource.dart';
import 'package:synapse/features/settings/domain/entities/messages_settings.dart';
import 'package:synapse/features/settings/domain/params/messages_params.dart';
import 'package:synapse/features/settings/domain/repo/messages_settings_repo.dart';

class MessagesSettingsRepoImpl with RepoExecutor implements MessagesSettingsRepo {
  const MessagesSettingsRepoImpl({
    required this.local,
    required this.remote,
    required this.identity,
  });

  final LocalMessagesSettingsDatasource local;
  final MessagesRemote remote;
  final CurrentIdentity identity;

  @override
  Stream<Either<Failure, MessagesConnection?>> watchConnection() =>
      executeStream<MessagesConnection?>(local.watchConnection);

  @override
  Stream<Either<Failure, bool>> watchNotices(String memberId) =>
      executeStream<bool>(() => local.watchNotices(memberId));

  /// The first limit outside its range, as a field failure; null when both are fine.
  static ValidationFailure? validate(SaveMessageLimitsParams p) {
    final int? reply = p.replyLimitMinutes;
    if (reply == null || reply < MessagesLimits.replyMin || reply > MessagesLimits.replyMax) {
      return const ValidationFailure(
        field: MessagesFields.replyLimit,
        messageKey: InboxStrings.settingsReplyLimitRange,
      );
    }
    final int? manual = p.manualDailyLimit;
    if (manual == null || manual < MessagesLimits.manualMin || manual > MessagesLimits.manualMax) {
      return const ValidationFailure(
        field: MessagesFields.manualLimit,
        messageKey: InboxStrings.settingsManualLimitRange,
      );
    }
    return null;
  }

  @override
  Future<Either<Failure, Unit>> saveLimits({required SaveMessageLimitsParams params}) {
    return execute<Unit>(() async {
      final ValidationFailure? invalid = validate(params);
      if (invalid != null) {
        throw invalid;
      }
      await local.saveLimits(
        params.connectionId,
        replyLimit: params.replyLimitMinutes!,
        manualLimit: params.manualDailyLimit!,
      );
      return unit;
    });
  }

  @override
  Future<Either<Failure, Unit>> setNotices({required SetMessageNoticesParams params}) {
    return execute<Unit>(() async {
      await local.setNotices(params.memberId, on: params.on);
      return unit;
    });
  }

  @override
  Future<Either<Failure, Unit>> sendTest({required SendTestMessageParams params}) {
    return execute<Unit>(() async {
      await remote.sendTest(
        memberId: identity.memberId,
        connectionId: params.connectionId,
        to: params.to,
      );
      return unit;
    });
  }

  @override
  Future<Either<Failure, Unit>> refreshHealth({required String connectionId}) {
    return execute<Unit>(() async {
      await remote.refreshHealth(memberId: identity.memberId, connectionId: connectionId);
      return unit;
    });
  }

  @override
  Stream<Either<Failure, List<MetaChannel>>> watchMeta() =>
      executeStream<List<MetaChannel>>(local.watchMeta);

  @override
  Future<Either<Failure, Unit>> connectMeta() {
    return execute<Unit>(() async {
      await remote.connectMeta(memberId: identity.memberId, orgId: identity.orgId);
      return unit;
    });
  }
}
