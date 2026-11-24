import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/settings/domain/entities/messaging_rules.dart';
import 'package:synapse/features/settings/domain/repo/messaging_rules_repo.dart';

class WatchMessagingRulesUsecase extends StreamUsecase<MessagingRules?, NoParams> {
  const WatchMessagingRulesUsecase({required this.repo});

  final MessagingRulesRepo repo;

  @override
  Stream<Either<Failure, MessagingRules?>> call({required NoParams params}) => repo.watch();
}

/// Needs `automation.manage` (the server's rule for `messaging_settings`).
class SaveMessagingRulesUsecase extends MainUsecase<Unit, MessagingRules> {
  const SaveMessagingRulesUsecase({required this.repo, required this.member});

  final MessagingRulesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required MessagingRules params}) async {
    if (!(member()?.can(Permission.automationManage) ?? false)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    final bool timesOk = <int>[
      params.quietFrom,
      params.quietTo,
    ].every((int m) => m >= 0 && m < 24 * 60);
    if (!timesOk || !MessagingRules.limitsOk(params.weeklyCap, params.weeklyMarketingCap)) {
      return const Left<Failure, Unit>(
        ValidationFailure(field: 'messaging_settings', messageKey: 'errors.invalid_value'),
      );
    }
    if (MessagingRules.cleanTestNumbers(params.testNumbers) == null) {
      return const Left<Failure, Unit>(
        ValidationFailure(field: 'test_numbers', messageKey: 'errors.invalid_value'),
      );
    }
    return repo.save(rules: params);
  }
}

class PauseMessagesParams {
  const PauseMessagesParams({required this.id, required this.paused, this.reason});

  final String id;
  final bool paused;
  final String? reason;
}

/// **Stop all automatic messages**: `automation.manage`, and a reason of at least three letters to stop (the
/// server keeps it in `audit_log`).
class PauseAutomaticMessagesUsecase extends MainUsecase<Unit, PauseMessagesParams> {
  const PauseAutomaticMessagesUsecase({required this.repo, required this.member});

  final MessagingRulesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required PauseMessagesParams params}) async {
    if (!(member()?.can(Permission.automationManage) ?? false)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    final String reason = (params.reason ?? '').trim();
    if (params.paused && (reason.length < 3 || reason.length > 300)) {
      return const Left<Failure, Unit>(
        ValidationFailure(field: 'engine_paused_reason', messageKey: 'errors.invalid_value'),
      );
    }
    return repo.setPaused(
      id: params.id,
      paused: params.paused,
      reason: params.paused ? reason : null,
    );
  }
}
