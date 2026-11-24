import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';
import 'package:synapse/features/automation/domain/params/template_params.dart';
import 'package:synapse/features/automation/domain/repo/templates_repo.dart';
import 'package:synapse/features/automation/domain/rules/template_rules.dart';

class WatchTemplatesUsecase extends StreamUsecase<List<MessageTemplateEntity>, NoParams> {
  const WatchTemplatesUsecase({required this.repo});

  final TemplatesRepo repo;

  @override
  Stream<Either<Failure, List<MessageTemplateEntity>>> call({required NoParams params}) =>
      repo.watchTemplates();
}

/// The messages the Inbox can send now: approved templates ([TemplateKind.template]) or conversation messages
/// ([TemplateKind.session]).
class WatchSendableTemplatesUsecase
    extends StreamUsecase<List<MessageTemplateEntity>, TemplateKind> {
  const WatchSendableTemplatesUsecase({required this.repo});

  final TemplatesRepo repo;

  @override
  Stream<Either<Failure, List<MessageTemplateEntity>>> call({required TemplateKind params}) =>
      repo.watchTemplates().map(
        (Either<Failure, List<MessageTemplateEntity>> r) => r.map(
          (List<MessageTemplateEntity> all) => <MessageTemplateEntity>[
            for (final MessageTemplateEntity t in all)
              if (t.kind == params && t.sendable) t,
          ],
        ),
      );
}

class WatchTemplatesContextUsecase extends StreamUsecase<TemplatesContext, NoParams> {
  const WatchTemplatesContextUsecase({required this.repo});

  final TemplatesRepo repo;

  @override
  Stream<Either<Failure, TemplatesContext>> call({required NoParams params}) => repo.watchContext();
}

/// Writes a message (`automation.manage`), offline. A template under review cannot change.
class SaveTemplateUsecase extends MainUsecase<String, SaveTemplateParams> {
  const SaveTemplateUsecase({required this.repo, required this.member});

  final TemplatesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, String>> call({required SaveTemplateParams params}) async {
    if (!TemplateRules.canManage(member())) {
      return const Left<Failure, String>(NotAllowedFailure());
    }
    final ValidationFailure? invalid = TemplateRules.validate(params);
    if (invalid != null) {
      return Left<Failure, String>(invalid);
    }
    return repo.save(params: params);
  }
}

class DeleteTemplateUsecase extends MainUsecase<Unit, MessageTemplateEntity> {
  const DeleteTemplateUsecase({required this.repo, required this.member});

  final TemplatesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required MessageTemplateEntity params}) async {
    if (!TemplateRules.canManage(member())) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    if (params.status == TemplateStatus.submitted) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.delete(template: params);
  }
}

/// **Submit to Meta** (online, `automation.manage`).
class SubmitTemplateUsecase extends MainUsecase<String, MessageTemplateEntity> {
  const SubmitTemplateUsecase({required this.repo, required this.member});

  final TemplatesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, String>> call({required MessageTemplateEntity params}) async {
    if (!TemplateRules.canManage(member())) {
      return const Left<Failure, String>(NotAllowedFailure());
    }
    if (!TemplateRules.canSubmit(params)) {
      return const Left<Failure, String>(NotAllowedFailure());
    }
    return repo.submit(templateId: params.id);
  }
}

/// Reads Meta's decisions (online, `automation.view`); null refreshes every template of the clinic.
class RefreshTemplatesUsecase extends MainUsecase<int, String?> {
  const RefreshTemplatesUsecase({required this.repo, required this.member});

  final TemplatesRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, int>> call({required String? params}) async {
    if (!TemplateRules.canView(member())) {
      return const Left<Failure, int>(NotAllowedFailure());
    }
    return repo.refresh(templateId: params);
  }
}

/// The variables' values for a person (null: the clinic's own values only).
class TemplateValuesUsecase extends MainUsecase<Map<String, String>, String?> {
  const TemplateValuesUsecase({required this.repo});

  final TemplatesRepo repo;

  @override
  Future<Either<Failure, Map<String, String>>> call({required String? params}) =>
      repo.valuesFor(contactId: params);
}
