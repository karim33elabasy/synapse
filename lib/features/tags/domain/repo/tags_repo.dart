import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/tags/domain/entities/tag.dart';
import 'package:synapse/features/tags/domain/params/tag_params.dart';

/// The clinic's tags, the tags on people, and the catalogue's changes. Works offline: tags of
/// people upload through `tag_contact` / `untag_contact_row`, the catalogue through `merge_row`.
abstract class TagsRepo {
  /// Stored tags (clinic, Synapse, system; archived ones with [includeArchived]) followed by the
  /// shipped computed tags.
  Stream<Either<Failure, List<TagEntity>>> watchCatalogue({bool includeArchived = false});

  /// What [contactId] carries now: stored tags (clinic's first), then computed ones that apply.
  Stream<Either<Failure, List<PersonTagEntity>>> watchPersonTags({required String contactId});

  Future<Either<Failure, Unit>> tagPerson({required PersonTagParams params});

  Future<Either<Failure, Unit>> untagPerson({required PersonTagParams params});

  /// Returns the tag's id.
  Future<Either<Failure, String>> saveTag({required SaveTagParams params});

  Future<Either<Failure, Unit>> setArchived({required ArchiveTagParams params});

  /// The clinic's departments, for a tag's specialty.
  Future<Either<Failure, List<TagSpecialty>>> specialties();
}
