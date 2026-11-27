import 'package:synapse/features/tags/domain/entities/tag.dart';

/// Put [tagId] on [contactId] (or take it off). [days] ends a temporary tag after that many days.
class PersonTagParams {
  const PersonTagParams({required this.contactId, required this.tagId, this.days});

  final String contactId;
  final String tagId;
  final int? days;
}

/// A new tag ([id] null) or a change to one, from Settings › Tags. Only normal, temporary and
/// "while a lead" tags are made on a PC; the server refuses system and computed ones.
class SaveTagParams {
  const SaveTagParams({
    required this.nameEn,
    this.id,
    this.nameAr,
    this.descriptionEn,
    this.descriptionAr,
    this.colorIndex = 0,
    this.departmentId,
    this.subSpecialty,
    this.kind = TagKind.normal,
    this.days,
    this.exclusiveGroup,
  });

  final String? id;
  final String nameEn;
  final String? nameAr;
  final String? descriptionEn;
  final String? descriptionAr;
  final int colorIndex;
  final String? departmentId;
  final String? subSpecialty;
  final TagKind kind;

  /// A temporary tag's days.
  final int? days;

  /// Tags with the same group cannot sit on one person together; empty = none.
  final String? exclusiveGroup;
}

class ArchiveTagParams {
  const ArchiveTagParams({required this.id, required this.archived});

  final String id;

  /// True archives; false brings it back.
  final bool archived;
}

/// Field names of tag failures.
abstract final class TagFields {
  static const String nameEn = 'name_en';
  static const String days = 'days';
  static const String tags = 'tags';
}
