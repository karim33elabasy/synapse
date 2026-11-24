import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/tags/data/local_tags_datasource.dart';
import 'package:synapse/features/tags/domain/entities/tag.dart';
import 'package:synapse/features/tags/domain/params/tag_params.dart';
import 'package:synapse/features/tags/domain/repo/tags_repo.dart';

class TagsRepoImpl with RepoExecutor implements TagsRepo {
  const TagsRepoImpl({required this.local});

  final LocalTagsDatasource local;

  @override
  Stream<Either<Failure, List<TagEntity>>> watchCatalogue({bool includeArchived = false}) =>
      executeStream<List<TagEntity>>(() => local.watchCatalogue(includeArchived: includeArchived));

  @override
  Stream<Either<Failure, List<PersonTagEntity>>> watchPersonTags({required String contactId}) =>
      executeStream<List<PersonTagEntity>>(() => local.watchPersonTags(contactId));

  @override
  Future<Either<Failure, Unit>> tagPerson({required PersonTagParams params}) =>
      execute<Unit>(() async {
        await local.tagPerson(params);
        return unit;
      });

  @override
  Future<Either<Failure, Unit>> untagPerson({required PersonTagParams params}) =>
      execute<Unit>(() async {
        await local.untagPerson(params);
        return unit;
      });

  @override
  Future<Either<Failure, String>> saveTag({required SaveTagParams params}) =>
      execute<String>(() => local.saveTag(params));

  @override
  Future<Either<Failure, Unit>> setArchived({required ArchiveTagParams params}) =>
      execute<Unit>(() async {
        await local.setArchived(params);
        return unit;
      });

  @override
  Future<Either<Failure, List<TagSpecialty>>> specialties() =>
      execute<List<TagSpecialty>>(local.specialties);
}
