import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/tag_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/tags/domain/entities/tag.dart';
import 'package:synapse/features/tags/domain/params/tag_params.dart';
import 'package:synapse/features/tags/domain/repo/tags_repo.dart';
import 'package:synapse/features/tags/domain/rules/tag_rules.dart';

class WatchTagCatalogueUsecase extends StreamUsecase<List<TagEntity>, bool> {
  const WatchTagCatalogueUsecase({required this.repo});

  final TagsRepo repo;

  /// [params]: include archived tags.
  @override
  Stream<Either<Failure, List<TagEntity>>> call({required bool params}) =>
      repo.watchCatalogue(includeArchived: params);
}

class WatchPersonTagsUsecase extends StreamUsecase<List<PersonTagEntity>, String> {
  const WatchPersonTagsUsecase({required this.repo});

  final TagsRepo repo;

  @override
  Stream<Either<Failure, List<PersonTagEntity>>> call({required String params}) =>
      repo.watchPersonTags(contactId: params);
}

/// Puts a tag on a person (offline). Needs `tags.manage` or `patients.edit`; the server checks the
/// tag rules (archived, computed, at most 100) again on upload.
class TagPersonUsecase extends MainUsecase<Unit, PersonTagParams> {
  const TagPersonUsecase({required this.repo, required this.member});

  final TagsRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required PersonTagParams params}) async {
    if (!TagRules.canTagPeople(member())) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    final int? days = params.days;
    if (days != null && (days < 1 || days > TagRules.daysMax)) {
      return const Left<Failure, Unit>(
        ValidationFailure(field: TagFields.days, messageKey: TagStrings.formDaysInvalid),
      );
    }
    return repo.tagPerson(params: params);
  }
}

class UntagPersonUsecase extends MainUsecase<Unit, PersonTagParams> {
  const UntagPersonUsecase({required this.repo, required this.member});

  final TagsRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required PersonTagParams params}) async {
    if (!TagRules.canTagPeople(member())) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.untagPerson(params: params);
  }
}

/// Adds or changes a catalogue tag (`tags.manage`). The English name is required; a temporary
/// tag needs its days.
class SaveTagUsecase extends MainUsecase<String, SaveTagParams> {
  const SaveTagUsecase({required this.repo, required this.member});

  final TagsRepo repo;
  final CurrentMember? Function() member;

  /// The first broken rule of [p]; null when it can be saved.
  static ValidationFailure? validate(SaveTagParams p) {
    final String name = p.nameEn.trim();
    if (name.isEmpty || name.length > TagRules.nameMax) {
      return const ValidationFailure(
        field: TagFields.nameEn,
        messageKey: TagStrings.formNameMissing,
      );
    }
    if (p.kind == TagKind.temporary) {
      final int? d = p.days;
      if (d == null || d < 1 || d > TagRules.daysMax) {
        return const ValidationFailure(
          field: TagFields.days,
          messageKey: TagStrings.formDaysInvalid,
        );
      }
    }
    return null;
  }

  @override
  Future<Either<Failure, String>> call({required SaveTagParams params}) async {
    if (!TagRules.canManage(member())) {
      return const Left<Failure, String>(NotAllowedFailure());
    }
    if (params.kind == TagKind.system || params.kind == TagKind.computed) {
      return const Left<Failure, String>(NotAllowedFailure());
    }
    final ValidationFailure? invalid = validate(params);
    if (invalid != null) {
      return Left<Failure, String>(invalid);
    }
    return repo.saveTag(params: params);
  }
}

class SetTagArchivedUsecase extends MainUsecase<Unit, ArchiveTagParams> {
  const SetTagArchivedUsecase({required this.repo, required this.member});

  final TagsRepo repo;
  final CurrentMember? Function() member;

  @override
  Future<Either<Failure, Unit>> call({required ArchiveTagParams params}) async {
    if (!TagRules.canManage(member())) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.setArchived(params: params);
  }
}

class LoadTagSpecialtiesUsecase extends MainUsecase<List<TagSpecialty>, NoParams> {
  const LoadTagSpecialtiesUsecase({required this.repo});

  final TagsRepo repo;

  @override
  Future<Either<Failure, List<TagSpecialty>>> call({required NoParams params}) =>
      repo.specialties();
}
