import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/utils/deterministic_id.dart';

/// The rules of tags the server checks too (`tags`, `_tag`, `tag_contact`), in pure Dart.
abstract final class TagRules {
  /// A person holds at most this many active tags (FR-036).
  static const int maxPerPerson = 100;
  static const int nameMax = 60;
  static const int descriptionMax = 300;
  static const int subSpecialtyMax = 60;
  static const int daysMax = 3650;

  /// The eight tag hues.
  static const int colours = 8;

  /// The id of a person's tag, the same on every PC and on the server:
  /// `_uuid_v5(org || 'contact_tag|' || contact || '|' || tag)`.
  static String contactTagId(String orgId, String contactId, String tagId) =>
      DeterministicId.global('${orgId}contact_tag|$contactId|$tagId');

  /// The stable key of a new tag (`^[a-z0-9_]{2,60}$`, unique in the clinic): the English name in
  /// lower case with a short part of the id, so two tags of the same name never clash.
  static String keyFor(String nameEn, String id) {
    final String slug = nameEn
        .toLowerCase()
        .replaceAll(RegExp('[^a-z0-9]+'), '_')
        .replaceAll(RegExp('^_+|_+\$'), '');
    final String tail = id.replaceAll('-', '').substring(0, 6).toLowerCase();
    final String head = slug.isEmpty ? 'tag' : (slug.length > 50 ? slug.substring(0, 50) : slug);
    return '${head}_$tail';
  }

  /// Puts tags on people and takes them off: `tags.manage` or `patients.edit` (`tag_contact`).
  static bool canTagPeople(CurrentMember? m) =>
      m != null && (m.can(Permission.tagsManage) || m.can(Permission.patientsEdit));

  /// Changes the catalogue (Settings › Tags).
  static bool canManage(CurrentMember? m) => m != null && m.can(Permission.tagsManage);
}
