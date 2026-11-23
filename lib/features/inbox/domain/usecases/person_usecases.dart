import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_extras.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_person.dart';
import 'package:synapse/features/inbox/domain/params/inbox_params.dart';
import 'package:synapse/features/inbox/domain/repo/inbox_repo.dart';
import 'package:synapse/features/inbox/domain/rules/inbox_rules.dart';

class WatchInboxPersonUsecase extends StreamUsecase<InboxPerson?, String> {
  const WatchInboxPersonUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Stream<Either<Failure, InboxPerson?>> call({required String params}) =>
      repo.watchPerson(contactId: params);
}

class WatchTagChoicesUsecase extends StreamUsecase<List<TagChoice>, NoParams> {
  const WatchTagChoicesUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Stream<Either<Failure, List<TagChoice>>> call({required NoParams params}) =>
      repo.watchTagChoices();
}

/// Any member with `inbox.view` tags the people they talk to; the server checks the tag rules
/// (archived, computed, at most 100) again on upload.
class AddPersonTagUsecase extends MainUsecase<Unit, TagParams> {
  const AddPersonTagUsecase({required this.repo, required this.member});

  final InboxRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required TagParams params}) async {
    final CurrentMember? m = member();
    if (m == null || !(m.can(Permission.inboxView) || m.can(Permission.tagsManage))) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.addTag(params: params);
  }
}

class RemovePersonTagUsecase extends MainUsecase<Unit, TagParams> {
  const RemovePersonTagUsecase({required this.repo, required this.member});

  final InboxRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required TagParams params}) async {
    final CurrentMember? m = member();
    if (m == null || !(m.can(Permission.inboxView) || m.can(Permission.tagsManage))) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.removeTag(params: params);
  }
}

/// Online; needs `patients.edit`.
class SetDoNotMessageUsecase extends MainUsecase<Unit, DoNotMessageParams> {
  const SetDoNotMessageUsecase({required this.repo, required this.member});

  final InboxRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required DoNotMessageParams params}) async {
    if (!(member()?.can(Permission.patientsEdit) ?? false)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.setDoNotMessage(params: params);
  }
}

class AnswerPendingPhoneUsecase extends MainUsecase<Unit, PendingPhoneParams> {
  const AnswerPendingPhoneUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required PendingPhoneParams params}) =>
      repo.answerPendingPhone(params: params);
}

class AttachConversationUsecase extends MainUsecase<Unit, AttachParams> {
  const AttachConversationUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required AttachParams params}) =>
      repo.attachConversation(params: params);
}

class SharedPeopleUsecase extends MainUsecase<List<SharedPerson>, String> {
  const SharedPeopleUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Future<Either<Failure, List<SharedPerson>>> call({required String params}) =>
      repo.sharedPeople(conversationId: params);
}

class WatchManualLeftUsecase extends StreamUsecase<int, NoParams> {
  const WatchManualLeftUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Stream<Either<Failure, int>> call({required NoParams params}) => repo.watchManualLeftToday();
}

/// Writes a manual message (works offline) and gives the WhatsApp links. Needs `inbox.reply`.
class StartManualMessageUsecase extends MainUsecase<ManualDraft, ManualParams> {
  const StartManualMessageUsecase({required this.repo, required this.member});

  final InboxRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, ManualDraft>> call({required ManualParams params}) async {
    if (!(member()?.can(Permission.inboxReply) ?? false)) {
      return const Left<Failure, ManualDraft>(NotAllowedFailure());
    }
    if (!InboxRules.canSend(params.text)) {
      return const Left<Failure, ManualDraft>(
        ValidationFailure(field: 'text', messageKey: InboxStrings.composerTooLong),
      );
    }
    return repo.startManual(params: params);
  }
}

class OpenWhatsappUsecase extends MainUsecase<Unit, List<Uri>> {
  const OpenWhatsappUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required List<Uri> params}) =>
      repo.openWhatsapp(links: params);
}

class FinishManualMessageUsecase extends MainUsecase<Unit, FinishManualParams> {
  const FinishManualMessageUsecase({required this.repo});

  final InboxRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required FinishManualParams params}) =>
      repo.finishManual(params: params);
}
